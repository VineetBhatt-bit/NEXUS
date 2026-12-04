// Copyright (c) 2026 Vineet Bhatt
import Darwin
import Foundation

private actor Samples {
    let start = DispatchTime.now().uptimeNanoseconds
    var first: UInt64?
    var answer = ""
    var route = ""
    func log(_ event: InferenceEvent) {
        switch event {
        case .route(let chosen): route = chosen.label
        case .token(let value):
            if first == nil && !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                first = DispatchTime.now().uptimeNanoseconds
            }
            answer += value
        }
    }
    func result() -> (Double, Double, String, String) {
        (first.map { Double($0 - start) / 1e6 } ?? -1,
         Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6, route, answer)
    }
}

@main
enum InferenceBenchmark {
    static func main() async throws {
        let argument = CommandLine.arguments.dropFirst().first ?? "20"
        guard let count = Int(argument), (1...100).contains(count) else {
            throw InferenceFailure.invalid("Use a sample count from 1 to 100.")
        }
        var firsts: [Double] = [], durations: [Double] = []
        var failures = 0, wrong = 0
        let engine = InferenceEngine()
        var config = InferenceConfiguration()
        config.cacheEnabled = false
        print("Installed local models:", try await engine.localModels().map(\.name))
        for i in 1...count {
            let sample = Samples()
            do {
                let question = "Return only the integer result of \(i) + 1. No punctuation or explanation."
                try await engine.answer(.init(question: question), configuration: config) { event in await sample.log(event) }
                let (first, total, route, answer) = await sample.result()
                let correct = answer.trimmingCharacters(in: .whitespacesAndNewlines) == String(i + 1)
                if !correct {
                    wrong += 1
                    print("Expected \(i + 1), received:", String(answer.prefix(300)).debugDescription)
                }
                print("trial=\(i) route=\(route) first_text_ms=\(Int(first)) complete_ms=\(Int(total)) exact=\(correct)")
                firsts.append(first); durations.append(total)
            } catch {
                failures += 1
                print("trial=\(i) error=\(error.localizedDescription)")
            }
        }
        func percentile(_ values: [Double], _ fraction: Double) -> String {
            guard !values.isEmpty else { return "unavailable" }
            let index = Int(ceil(Double(values.count) * fraction)) - 1
            return String(format: "%.1f", values.sorted()[index])
        }
        for (label, values) in [("first_text_ms", firsts), ("complete_ms", durations)] {
            print("\(label) p50=\(percentile(values, 0.50)) p95=\(percentile(values, 0.95)) p99=\(percentile(values, 0.99))")
        }
        var usage = rusage()
        if getrusage(RUSAGE_SELF, &usage) == 0 {
            let sec = Double(usage.ru_utime.tv_sec + usage.ru_stime.tv_sec)
            let micro = Double(usage.ru_utime.tv_usec + usage.ru_stime.tv_usec)
            print(String(format: "client_cpu_seconds=%.3f client_peak_rss_mib=%.1f", sec + micro / 1e6,
                         Double(usage.ru_maxrss) / 1_048_576))
        }
        print("trials=\(count) transport_failures=\(failures) exact_answer_misses=\(wrong)")
        if failures > 0 || wrong > 0 { exit(1) }
    }
}
