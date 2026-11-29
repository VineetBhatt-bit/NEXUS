// Copyright (c) 2026 Vineet Bhatt
import SwiftUI
import NexusCapture

struct Insignia: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let r = CGRect(origin: .zero, size: size)
            ctx.fill(Path(roundedRect: r, cornerRadius: w * 0.25), with: .color(Color(red: 0.068, green: 0.15, blue: 0.14)))
            var p = Path()
            for (a,b,c,d) in [(0.22,0.71,0.39,0.29),(0.39,0.29,0.60,0.71),(0.60,0.71,0.78,0.29)] {
                p.move(to: CGPoint(x: w*a, y: h*b)); p.addLine(to: CGPoint(x: w*c, y: h*d))
            }
            ctx.stroke(p, with: .color(Color(red: 0.7, green: 0.94, blue: 0.65)), style: StrokeStyle(lineWidth: w*0.075, lineCap: .round))
        }.accessibilityHidden(true)
    }
}

struct SignalField: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            for row in 0..<43 {
                var line = Path()
                let z = Double(row) / 42
                for step in 0...144 {
                    let x = Double(step) / 144
                    let wave = sin(x*8.4 + z*3.8) * exp(-pow((x-0.58)*2.0, 2)) * 0.18
                    let crest = cos(x*12.2-z*1.8)*0.045
                    let y = (0.12 + z*0.77 + wave + crest) * h
                    let point = CGPoint(x: x*w, y: y)
                    if step == 0 { line.move(to: point) } else { line.addLine(to: point) }
                }
                ctx.stroke(line, with: .color(Color(red: 0.63+z*0.15, green: 0.90, blue: 0.66).opacity(0.4+0.35*z)), lineWidth: 0.95)
            }
        }.accessibilityHidden(true)
    }
}
struct Card<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    init(_ title: String, @ViewBuilder content: () -> Content) { self.title = title; self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            if !title.isEmpty { Text(title).font(.headline).accessibilityAddTraits(.isHeader) }
            content
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.secondary.opacity(0.18)))
    }
}
struct Dashboard: View {
    @EnvironmentObject var studio: Workspace
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .firstTextBaseline) {
                Text("Session overview").font(.system(size: 32, weight: .semibold))
                Spacer()
                Text(Date.now, format: .dateTime.weekday(.wide).month(.abbreviated).day()).foregroundStyle(.secondary)
            }
            ZStack(alignment: .leading) {
                GeometryReader { proxy in
                    SignalField().frame(width: proxy.size.width*0.56, height: proxy.size.height*1.13)
                        .offset(x: proxy.size.width*0.49, y: -10)
                        .mask(LinearGradient(stops: [.init(color:.clear,location:0.42),.init(color:.black,location:0.60)],startPoint:.leading,endPoint:.trailing))
                }
                VStack(alignment: .leading, spacing: 10) {
                    Label("INTERVIEW WORKSPACE", systemImage: "waveform").font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(1.8).foregroundStyle(Color(red:0.71,green:0.91,blue:0.72))
                    Text("Interview studio").font(.system(size: 41, weight: .medium, design: .serif))
                    Text("Work through a question with live transcription,\nselected screen context, and a local model.").foregroundStyle(.white.opacity(0.78)).font(.system(size: 14)).fixedSize(horizontal: false, vertical: true)
                    Button { studio.page = .live } label: { Label("Open live session", systemImage: "waveform").padding(.vertical, 3) }.buttonStyle(.borderedProminent).tint(Color(red:0.76,green:0.94,blue:0.68)).foregroundStyle(Color(red:0.08,green:0.15,blue:0.13)).padding(.top, 7)
                }.padding(26)
            }.frame(minHeight: 206).foregroundStyle(.white)
            .background(LinearGradient(colors:[Color(red:0.064,green:0.13,blue:0.13),Color(red:0.10,green:0.23,blue:0.21)], startPoint:.topLeading,endPoint:.bottomTrailing))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            HStack(spacing: 15) {
                shortcut(.coding, "Design a solution and run it against test cases.")
                shortcut(.mock, "Rehearse an answer and review the feedback.")
            }
            Text("Workspace status").font(.title3.bold())
            Card("") {
                HStack { Label("Inference", systemImage: "cpu"); Spacer(); Text(studio.models.first?.name ?? studio.modelStatus).foregroundStyle(.secondary) }
                Divider()
                HStack { Label("Session history", systemImage: "lock"); Spacer(); Text(studio.consentToSave ? "Encrypted local storage" : "In memory only").foregroundStyle(.secondary) }
                Divider()
                HStack { Label("Cloud processing", systemImage: "network"); Spacer(); Text(studio.config.cloudConsent ? "Enabled for this session" : "Off").foregroundStyle(.secondary) }
            }
        }
    }
    func shortcut(_ page: Page, _ detail: String) -> some View {
        Button { studio.page = page } label: {
            Card("") {
                HStack { Image(systemName: page.symbol).font(.title3); Spacer(); Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary) }
                Text(page.rawValue).font(.headline)
                Text(detail).font(.callout).foregroundStyle(.secondary).lineLimit(2)
            }
        }.buttonStyle(.plain).accessibilityLabel(page.rawValue)
    }
}
struct CaptureIndicator: View {
    @ObservedObject var capture: CaptureController
    var body: some View {
        let active = capture.isMicrophoneActive || capture.isScreenActive || capture.isSystemAudioActive
        Label(active ? "Capturing" : "Capture off", systemImage: active ? "record.circle.fill" : "circle")
            .foregroundStyle(active ? Color.red : .secondary).font(.callout)
    }
}
