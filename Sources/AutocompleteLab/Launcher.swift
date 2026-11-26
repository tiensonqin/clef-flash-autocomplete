import Foundation
import SwiftUI

@main
struct Launcher {
    static func main() async {
        do {
            if CommandLine.arguments.contains("--benchmark") || CommandLine.arguments.contains("--validation") {
                let report = try await Benchmark.run(examples: CommandLine.arguments.contains("--validation") ? Fixtures.validation : Fixtures.examples)
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
                try FileHandle.standardOutput.write(contentsOf: encoder.encode(report))
                try FileHandle.standardOutput.write(contentsOf: Data([10]))
                if report.failures > 0 { exit(EXIT_FAILURE) }
            } else if CommandLine.arguments.contains("--check") {
                try Benchmark.check()
                try FileHandle.standardOutput.write(contentsOf: Data("验证通过\n".utf8))
            } else {
                AutocompleteApp.main()
            }
        } catch {
            try? FileHandle.standardError.write(contentsOf: Data("\(error.localizedDescription)\n".utf8))
            exit(EXIT_FAILURE)
        }
    }
}
