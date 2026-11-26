import Foundation
import SwiftUI

@main
struct PeopleDemo: App {
    var body: some Scene {
        Window("用户补全 · 500 人测试", id: "people-demo") {
            PeopleDemoView()
        }
        .defaultSize(width: 850, height: 510)
    }
}

private nonisolated struct Person: Decodable, Identifiable {
    let id: String
    let name: String
    let aliases: [String]
    var reference: String { "@[[\(name)]]" }
}

private nonisolated struct SearchResult: Decodable {
    let retrieval: String
    let sameGivenName: Int
    let candidates: [Person]
    let modelScore: Double?
    let selected: String?
    let lookupMs: Double
    let inferenceMs: Double?
    var person: Person? { candidates.first { $0.id == selected } }
}

private struct PeopleDemoView: View {
    private struct Example {
        let title: String
        let input: String
    }

    private let scenarios = [
        Example(title: "全名检索", input: "请联系 Alice Wang 核对这笔款项"),
        Example(title: "用职责区分同名用户", input: "找 Alice 审批差旅报销"),
        Example(title: "员工别名", input: "请给 staff-1072 分配任务"),
        Example(title: "只给名字", input: "联系一下 Alice"),
        Example(title: "按项目编号检索", input: "请把这事交给 PRJ-1036 的负责人"),
    ]

    @State private var text = ""
    @State private var result: SearchResult?
    @State private var caption = "用普通正文触发用户补全"
    @State private var sceneTitle = "500 条模拟用户记录"
    @State private var actionLabel: String?
    @State private var isLoading = false
    @State private var eligibleText: String?
    @State private var dismissedText: String?
    @State private var backendError: String?
    @FocusState private var editorFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("500 人用户补全").font(.title2.weight(.semibold))
                    Text("模拟通讯录 · Clef-Flash 本地推理").foregroundStyle(.secondary)
                }
                Spacer()
                Menu("试一个示例") {
                    ForEach(scenarios, id: \.title) { example in
                        Button(example.input) {
                            sceneTitle = example.title
                            text = example.input
                            editorFocused = true
                        }
                    }
                }
                Text(sceneTitle).font(.headline).padding(.horizontal, 12).padding(.vertical, 7)
                    .background(.tint.opacity(0.11), in: RoundedRectangle(cornerRadius: 7))
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 17)
            Divider()
            HSplitView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("编辑器").font(.headline)
                    TextEditor(text: $text)
                        .font(.system(size: 20))
                        .focused($editorFocused)
                        .accessibilityLabel("编辑正文")
                    Text(caption).font(.system(size: 16, weight: .medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(24)
                .frame(minWidth: 420, maxHeight: .infinity)
                .background(Color(nsColor: .textBackgroundColor))
                panel
                    .frame(minWidth: 290, idealWidth: 310, maxWidth: 320, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 740, minHeight: 460)
        .task(id: text) { await analyze(text) }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("补全建议").font(.headline)
            if isLoading {
                HStack { ProgressView().controlSize(.small); Text("检索候选并分析") }
                    .foregroundStyle(.secondary)
            } else if let backendError {
                Text(backendError).foregroundStyle(.secondary)
            } else if let actionLabel {
                Text(actionLabel).foregroundStyle(.secondary)
            } else if let result {
                Text(retrievalLabel(result)).font(.callout).foregroundStyle(.secondary)
                if let person = result.person, eligibleText == text {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(person.name).font(.title3.weight(.semibold))
                        Text(person.reference).font(.system(.callout, design: .monospaced)).foregroundStyle(.secondary)
                        HStack {
                            Button("应用") { apply(person) }.buttonStyle(.borderedProminent)
                            Button("忽略") { ignore() }.buttonStyle(.bordered)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
                } else if result.candidates.isEmpty {
                    Text("信息不足，暂不推荐").font(.headline)
                } else {
                    Text("候选未达到展示门槛").font(.headline)
                }
                if let score = result.modelScore, let latency = result.inferenceMs {
                    if result.person == nil, let candidate = result.candidates.first {
                        Text("检索结果 · \(candidate.name)").font(.callout).foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Clef 得分 \(score, format: .percent.precision(.fractionLength(1)))")
                        Text("本地推理 \(latency/1000, format: .number.precision(.fractionLength(2))) 秒")
                    }
                    .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                }
            } else {
                Text("先从通讯录检索，再由 Clef 判断是否提示。")
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private func retrievalLabel(_ result: SearchResult) -> String {
        switch result.retrieval {
        case "full_name_or_alias": "全名或别名匹配 · \(result.candidates.count) 个候选"
        case "name_and_context": "\(result.sameGivenName) 个同名用户 → \(result.candidates.count) 个候选"
        case "context_only": "按职责或项目检索 · \(result.candidates.count) 个候选"
        case "too_many_equal_matches": "\(result.sameGivenName) 个用户共享这个名字"
        default: "\(result.candidates.count) 个候选"
        }
    }

    private func apply(_ person: Person) {
        guard eligibleText == text else { return }
        let first = person.name.split(separator: " ").first.map(String.init) ?? person.name
        if let range = text.range(of: person.name) ?? text.range(of: first) {
            text.replaceSubrange(range, with: person.reference)
        } else {
            text += " " + person.reference
        }
        dismissedText = text
        eligibleText = nil
        actionLabel = "已应用 · \(person.name)"
    }

    private func ignore() {
        dismissedText = text
        eligibleText = nil
        actionLabel = "已忽略 · 原文保持原样"
    }

    private func ask(_ input: String) async throws -> SearchResult {
        var request = URLRequest(url: URL(string: "http://127.0.0.1:11437/suggest")!, timeoutInterval: 35)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["draft": input])
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw DemoError("请求失败。") }
        return try JSONDecoder().decode(SearchResult.self, from: data)
    }

    private func analyze(_ input: String) async {
        guard dismissedText != input else { isLoading = false; return }
        result = nil
        backendError = nil
        actionLabel = nil
        eligibleText = nil
        guard input.trimmingCharacters(in: .whitespacesAndNewlines).count >= 3 else {
            isLoading = false
            caption = "用普通正文触发用户补全"
            return
        }
        isLoading = true
        do {
            try await Task.sleep(for: .milliseconds(300))
            let selection = try await ask(input)
            try Task.checkCancellation()
            guard text == input else { return }
            result = selection
            eligibleText = input
            caption = selection.person == nil ? "继续输入可补充线索" : "点应用才写入引用"
        } catch {
            guard !Task.isCancelled, text == input else { return }
            backendError = "本地检索服务不可用。"
        }
        isLoading = false
    }

}

private nonisolated struct DemoError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}
