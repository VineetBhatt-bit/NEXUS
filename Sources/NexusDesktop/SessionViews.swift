// Copyright (c) 2026 Vineet Bhatt
import SwiftUI
import NexusCapture
import NexusIntelligence
import NexusVerification

struct PromptEditor: View {
    let label: String
    @Binding var text: String
    var mono = false
    var height: CGFloat = 88
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.subheadline.weight(.medium))
            TextEditor(text: $text).font(mono ? .system(.body, design: .monospaced) : .body)
                .scrollContentBackground(.hidden).padding(6).frame(height: height)
                .background(.background, in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.secondary.opacity(0.24))).accessibilityLabel(label)
        }
    }
}
struct ResponsePanel: View {
    @EnvironmentObject var studio: Workspace
    let origin: Page
    var body: some View {
        if studio.runKind == origin && (studio.busy || !studio.answer.isEmpty) {
            Card("Response") {
                HStack { Text(studio.route).font(.caption.monospaced()).foregroundStyle(.secondary); Spacer()
                    if studio.busy { ProgressView().controlSize(.small); Button("Cancel") { studio.cancelAnswer() } }
                }
                if !studio.answer.isEmpty { FormattedAnswer(text: studio.answer) }
            }
        }
    }
}
struct FormattedAnswer: View {
    let text: String
    var body: some View {
        let blocks = text.components(separatedBy: "\u{60}\u{60}\u{60}")
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { index, part in
                if index % 2 == 0 { Text(LocalizedStringKey(part)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true) }
                else {
                    let code = part.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false).last.map(String.init) ?? part
                    ScrollView(.horizontal) { Text(Self.highlight(code)).font(.system(.callout, design: .monospaced)).textSelection(.enabled).padding(10) }
                        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 7))
                }
            }
        }
    }
    static func highlight(_ code: String) -> AttributedString {
        var result = AttributedString(code)
        guard code.utf8.count < 50_000 else { return result }
        for match in code.matches(of: #/\b(func|def|fn|let|var|class|struct|SELECT|FROM|WHERE|if|else|return|for|while|import|int|public|static|const|function|try|case|switch|enum|package)\b/#) {
            if let range = Range(match.range, in: result) { result[range].foregroundColor = .teal }
        }
        return result
    }
}
struct LivePanel: View {
    @EnvironmentObject var studio: Workspace
    @ObservedObject var capture: CaptureController
    @State private var locale = CaptureLanguage.automatic
    @State private var systemAudio = false
    @State private var region = 0
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Card("Capture controls") {
                Toggle("I have consent to capture this session and use live assistance.", isOn: $studio.authorized)
                    .onChange(of: studio.authorized) { _, allowed in if !allowed { capture.stopAll() } }
                HStack {
                    Picker("Speech", selection: $locale) {
                        Text("Automatic").tag(CaptureLanguage.automatic); Text("English").tag(CaptureLanguage.english); Text("Hindi").tag(CaptureLanguage.hindi)
                    }.frame(maxWidth: 215)
                    Toggle("Include system audio", isOn: $systemAudio).disabled(capture.isScreenActive)
                }
                HStack {
                    Button(capture.isMicrophoneActive ? "Stop microphone" : "Start microphone") {
                        if capture.isMicrophoneActive { capture.stopMicrophone() } else { Task { await capture.startMicrophone(locale: locale) } }
                    }
                    Button(capture.isScreenActive ? "Stop sharing" : "Choose window or display…") {
                        if capture.isScreenActive { capture.stopScreen() } else { Task { await capture.chooseScreen(includeSystemAudio: systemAudio, locale: locale) } }
                    }
                    Meter(level: capture.audioLevel)
                }.disabled(!studio.authorized)
                Text(capture.status).foregroundStyle(.secondary).font(.callout)
                if !capture.transcript.isEmpty {
                    Text(capture.transcript).textSelection(.enabled)
                    Button("Use transcript as question") { studio.question = capture.transcript }
                }
                if capture.isScreenActive {
                    Picker("Analysis region", selection: $region) { Text("Full").tag(0); Text("Left half").tag(1); Text("Right half").tag(2); Text("Center").tag(3) }
                        .pickerStyle(.segmented).onChange(of: region) { _, value in
                            let regions = [CGRect(x:0,y:0,width:1,height:1),CGRect(x:0,y:0,width:0.5,height:1),CGRect(x:0.5,y:0,width:0.5,height:1),CGRect(x:0.15,y:0.15,width:0.7,height:0.7)]
                            capture.setRegion(regions[value]); studio.useImage = false
                        }
                    Text(capture.screenSummary).font(.callout)
                    ScrollView { Text(capture.screenText).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }.frame(maxHeight: 140)
                    Toggle("Attach this OCR text", isOn: $studio.useOCR)
                    Button("Freeze image for review") { studio.useImage = false; capture.freezeImage() }
                    if let jpeg = capture.frozenJPEG, let img = NSImage(data: jpeg) {
                        Image(nsImage: img).resizable().scaledToFit().frame(maxHeight: 170)
                        Toggle("Attach reviewed image", isOn: $studio.useImage)
                        Button("Discard image") { studio.useImage = false; capture.discardImage() }
                    }
                }
            }
            Card("Question") {
                Picker("Interview mode", selection: $studio.mode) { ForEach(InterviewMode.allCases) { Text($0.rawValue).tag($0) } }
                PromptEditor(label: "What would you like to work through?", text: $studio.question)
                Toggle("Include confirmed profile", isOn: $studio.useProfile).disabled(studio.sessionProfile.isEmpty)
                HStack { Button("Generate answer") { studio.ask(studio.question, as: studio.mode, page: .live, image: capture.frozenJPEG) }
                        .buttonStyle(.borderedProminent).keyboardShortcut(.return, modifiers: .command)
                        .disabled(studio.busy || studio.question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    Text(studio.config.mode.rawValue + " inference").font(.caption).foregroundStyle(.secondary)
                }
            }
            ResponsePanel(origin: .live)
        }
    }
}
struct Meter: View {
    let level: Double
    @State private var samples = Array(repeating: 0.0, count: 26)
    var body: some View {
        HStack(spacing: 2) {
            ForEach(samples.indices, id: \.self) { i in Capsule().fill(.tint).frame(width: 2, height: 2 + 22*samples[i]) }
        }.frame(height: 25).onChange(of: level) { _, value in samples.removeFirst(); samples.append(max(0,min(1,value))) }
            .accessibilityLabel("Audio level").accessibilityValue("\(Int(level*100)) percent")
    }
}
struct MockPanel: View {
    @EnvironmentObject var studio: Workspace
    var body: some View {
        Card("Practice round") {
            Picker("Interview track", selection: $studio.mockTopic) {
                ForEach(InterviewMode.allCases.filter { $0 != .mock && $0 != .live }) { Text($0.rawValue).tag($0) }
            }.disabled(studio.busy)
            Text(studio.mockQuestion).font(.title2)
            PromptEditor(label: "Your response", text: $studio.candidate, height: 116)
            HStack {
                Button("Review my response") {
                    let prompt = "Give feedback on my answer, suggest a clearer speaking point and ask a follow-up.\nInterviewer: \(studio.mockQuestion)\nMy response: \(studio.candidate)"
                    studio.ask(prompt, as: .mock, page: .mock)
                }.buttonStyle(.borderedProminent).disabled(studio.busy || studio.candidate.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                Button("Next question") { studio.mockIndex += 1; studio.candidate = "" }.disabled(studio.busy)
            }
        }
        ResponsePanel(origin: .mock)
        if !studio.mockReviews.isEmpty {
            Card("Practice report") {
                ForEach(studio.mockReviews) { review in
                    DisclosureGroup(review.question) {
                        VStack(alignment: .leading, spacing: 8) { Text(review.response).italic(); Text(review.feedback) }.textSelection(.enabled)
                    }
                }
            }
        }
    }
}
struct CodingPanel: View {
    @EnvironmentObject var studio: Workspace
    @State private var problem = ""
    @State private var seed = 1
    var body: some View {
        Card("Problem") {
            HStack {
                Picker("Language", selection: $studio.language) { ForEach(CodingLanguage.allCases) { Text($0.displayName).tag($0) } }
                Menu("Load practice exercise") { ForEach(PracticeExercise.allCases) { exercise in
                    Button(exercise.rawValue) {
                        problem = exercise.problem; seed += 1
                        studio.caseRows = exercise.cases(seed: UInt64(seed)).map { CaseRow(input: $0.input, expected: $0.expectedOutput) }
                        studio.report = nil
                    }
                } }
            }
            PromptEditor(label: "Problem statement and constraints", text: $problem)
            Button("Generate solution") { studio.ask(problem, as: .algorithms, page: .coding) }.buttonStyle(.borderedProminent).disabled(studio.busy || problem.isEmpty)
        }
        ResponsePanel(origin: .coding)
        Card("Isolated verification") {
            if studio.runKind == .coding {
                let sections = studio.answer.components(separatedBy: "\u{60}\u{60}\u{60}")
                if sections.count >= 3, let code = sections[1].split(separator: "\n", maxSplits: 1).last {
                    Button("Copy generated code to editor") { studio.draftCode = String(code); studio.report = nil }
                }
            }
            PromptEditor(label: "Source code", text: $studio.draftCode, mono: true, height: 155)
            ForEach($studio.caseRows) { $row in
                HStack { PromptEditor(label: "Standard input", text: $row.input, mono: true, height: 40)
                    PromptEditor(label: "Expected output", text: $row.expected, mono: true, height: 40)
                    if studio.caseRows.count > 1 { Button { studio.caseRows.removeAll { $0.id == row.id } } label: { Image(systemName: "minus.circle") }.accessibilityLabel("Remove test case") }
                }
            }
            HStack {
                Button("Add test case") { studio.caseRows.append(CaseRow()) }.disabled(studio.caseRows.count >= 8)
                if studio.checking { ProgressView().controlSize(.small); Button("Cancel tests") { studio.cancelCheck() } }
                else { Button("Run isolated tests") { studio.verify() }.disabled(studio.draftCode.isEmpty) }
            }
            if let report = studio.report { Text(report.summary).bold(); Text(report.details).font(.system(.callout, design:.monospaced)).textSelection(.enabled) }
        }.onChange(of: studio.draftCode) { _, _ in studio.cancelCheck(); studio.report = nil }
         .onChange(of: studio.language) { _, _ in studio.cancelCheck(); studio.report = nil }
         .onChange(of: studio.caseRows.map { [$0.input, $0.expected] }) { _, _ in studio.cancelCheck(); studio.report = nil }
    }
}
