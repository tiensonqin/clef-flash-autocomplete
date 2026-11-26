import SwiftUI

struct AutocompleteApp: App {
    var body: some Scene {
        Window("补全实验 · Clef-Flash", id: "completion") {
            EditorView()
        }
        .defaultSize(width: 850, height: 540)
    }
}

private struct EditorView: View {
    private let catalog = Fixtures.catalog
    @State private var text = ""
    @State private var analysis = CompletionAnalysis(catalog: Fixtures.catalog)
    @State private var selection: TextSelection?
    @State private var suppressedText: String?
    @State private var ignoredText: String?
    @FocusState private var editorFocused: Bool

    private var draft: Draft {
        guard let selection else { return Draft(text: text, caret: text.count) }
        guard case .selection(let range) = selection.indices, range.isEmpty,
              let index = range.lowerBound.samePosition(in: text) else { return Draft(text: text, caret: nil) }
        return Draft(text: text, caret: text.distance(from: text.startIndex, to: index))
    }
    private var input: CompletionInput? { draft.input }
    private var anchoredDraft: Draft? {
        guard suppressedText != text else { return nil }
        return analysis.answer?.source.anchored(in: draft)
    }
    private var result: Decision? {
        anchoredDraft == nil ? nil : analysis.answer?.decision
    }
    private var suggestion: Entry? {
        guard let result, let kind = result.intent, let id = result.suggestion,
              let entry = catalog.candidates(for: kind).first(where: { $0.id == id }),
              anchoredDraft?.applying(entry) != nil else { return nil }
        return entry
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            HSplitView {
                editor.frame(minWidth: 380, maxWidth: .infinity, maxHeight: .infinity)
                panel.frame(minWidth: 270, idealWidth: 290, maxWidth: 320, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 665, minHeight: 380)
        .onChange(of: draft, initial: true) { _, updated in
            if suppressedText != updated.text { analysis.enqueue(updated) }
        }
        .onDisappear { analysis.stop() }
    }

    private var header: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                Text("编辑器补全").font(.title2.weight(.semibold))
                Text("Clef-Flash 本地分析 · \(catalog.entries.count) 条模拟数据")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Menu("试一个示例") {
                ForEach(Fixtures.groups, id: \.self) { group in
                    Menu(group) {
                        ForEach(Fixtures.examples.filter { $0.group == group }) { example in
                            Button(example.text) { write(example.text, caret: example.text.count); editorFocused = true }
                        }
                    }
                }
            }
            .fixedSize()
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 17)
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 15) {
            TextEditor(text: $text, selection: $selection)
                .font(.system(size: 19))
                .focused($editorFocused)
                .accessibilityLabel("编辑文本")
                .onKeyPress(.tab) {
                    guard let suggestion else { return .ignored }
                    insert(suggestion)
                    return .handled
                }
                .onKeyPress(.escape) {
                    guard suggestion != nil else { return .ignored }
                    ignore()
                    return .handled
                }
            Text("直接写正文。Clef 在后台分析，应用后才会修改原文。")
                .font(.callout).foregroundStyle(.secondary)
        }
        .padding(24)
        .background(Color(nsColor: .textBackgroundColor))
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("补全建议").font(.headline)
            if let suggestion {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(suggestion.kind.rawValue).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        Text(suggestion.name).font(.headline)
                        Text(suggestion.insertion).font(.system(.callout, design: .monospaced))
                            .foregroundStyle(.secondary)
                        if anchoredDraft != draft {
                            Text("基于前文").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    HStack(spacing: 8) {
                        Button("应用") { insert(suggestion) }.buttonStyle(.borderedProminent)
                        Button("忽略") { ignore() }.buttonStyle(.bordered)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
            } else if ignoredText == text {
                Text("已忽略这条建议。")
                    .foregroundStyle(.secondary)
            } else if let result {
                Text(result.id == nil ? "暂无补全建议。" : "当前候选未达到显示条件。")
                    .foregroundStyle(.secondary)
            } else if analysis.isChecking && suppressedText != text {
                HStack { ProgressView().controlSize(.small); Text("Clef 正在判断") }
                    .foregroundStyle(.secondary)
            } else if let detail = analysis.failure {
                Label(detail, systemImage: "exclamationmark.circle")
                    .font(.callout).foregroundStyle(.secondary)
            } else if input == nil {
                Text("输入正文，Clef 会判断是否有可补全的页面、标签或对象。")
                    .foregroundStyle(.secondary)
            }
            if let result {
                VStack(alignment: .leading, spacing: 6) {
                    Text("模型得分 \(result.probability, format: .percent.precision(.fractionLength(1)))")
                    Text("本地推理 \(result.milliseconds / 1000, format: .number.precision(.fractionLength(2))) 秒")
                }
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private func insert(_ entry: Entry) {
        guard suggestion?.id == entry.id, let anchor = anchoredDraft, let replacement = anchor.applying(entry) else { return }
        let movedSinceAnalysis = anchor.caret != draft.caret
        suppressedText = replacement.text
        analysis.clear()
        write(replacement.text, caret: movedSinceAnalysis ? replacement.text.count : replacement.caret)
        editorFocused = true
    }

    private func write(_ value: String, caret: Int) {
        text = value
        let index = value.index(value.startIndex, offsetBy: caret)
        selection = TextSelection(range: index..<index)
    }

    private func ignore() {
        suppressedText = text
        ignoredText = text
        analysis.clear()
        editorFocused = true
    }
}
