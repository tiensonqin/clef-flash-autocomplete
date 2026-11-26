import Foundation

nonisolated struct Trial: Codable {
    let id: String
    let group: String
    let input: String
    let expected: String?
    let candidates: [String]
    let choice: String?
    let suggestion: String?
    let intent: Kind?
    let intentProbability: Double?
    let usedShortlist: Bool?
    let probability: Double?
    let margin: Double?
    let milliseconds: Double?
    let error: String?
}

nonisolated struct Score: Codable {
    let correct: Int
    let evaluated: Int
    let correctPositive: Int
    let positive: Int
    let correctAbstentions: Int
    let negative: Int
    let correctOffers: Int
    let offered: Int
}

nonisolated struct Report: Codable {
    let catalog: [Entry]
    let count: Int
    let failures: Int
    let minimumProbability: Double
    let minimumMargin: Double
    let minimumIntentProbability: Double
    let minimumShortlistProbability: Double
    let raw: Score
    let gated: Score
    let firstMilliseconds: Double?
    let subsequentP50Milliseconds: Double?
    let subsequentP95Milliseconds: Double?
    let shortlistCount: Int
    let shortlistP50Milliseconds: Double?
    let trials: [Trial]
}

struct Benchmark {
    static func run(examples: [Example] = Fixtures.examples) async throws -> Report {
        try check()
        let catalog = Fixtures.catalog
        var trials: [Trial] = []
        for example in examples {
            try Task.checkCancellation()
            guard let input = CompletionInput.atEnd(of: example.text) else { throw LabError("案例 \(example.id) 无法分析。") }
            let result: Decision?
            let failure: String?
            do {
                result = try await Clef.decide(input, catalog: catalog)
                failure = nil
            } catch {
                try Task.checkCancellation()
                result = nil
                failure = error.localizedDescription
            }
            let candidates = result?.intent.map(catalog.candidates(for:)) ?? []
            let usableSuggestion = candidates.first { $0.id == result?.suggestion }.flatMap { entry in
                input.inserting(entry, into: example.text).map { _ in entry.id }
            }
            trials.append(Trial(id: example.id, group: example.group, input: example.text,
                                expected: example.expected, candidates: candidates.map(\.id),
                                choice: result?.id, suggestion: usableSuggestion, intent: result?.intent,
                                intentProbability: result?.intentProbability, usedShortlist: result?.usedShortlist,
                                probability: result?.probability,
                                margin: result?.margin, milliseconds: result?.milliseconds, error: failure))
        }
        let valid = trials.filter { $0.error == nil }
        let times = valid.compactMap(\.milliseconds)
        let subsequent = Array(times.dropFirst())
        let shortlistTimes = valid.dropFirst().filter { $0.usedShortlist == true }.compactMap(\.milliseconds)
        return Report(catalog: catalog.entries, count: trials.count, failures: trials.count - valid.count,
                      minimumProbability: Decision.minimumProbability, minimumMargin: Decision.minimumMargin,
                      minimumIntentProbability: Decision.minimumIntentProbability,
                      minimumShortlistProbability: Decision.minimumShortlistProbability,
                      raw: score(valid, prediction: \.choice), gated: score(valid, prediction: \.suggestion),
                      firstMilliseconds: times.first, subsequentP50Milliseconds: percentile(subsequent, 0.50),
                      subsequentP95Milliseconds: percentile(subsequent, 0.95),
                      shortlistCount: valid.filter { $0.usedShortlist == true }.count,
                      shortlistP50Milliseconds: percentile(shortlistTimes, 0.50), trials: trials)
    }

    static func check() throws {
        let catalog = Fixtures.catalog
        let examples = Fixtures.examples + Fixtures.validation
        try require(examples.count == Set(examples.map(\.id)).count, "duplicate fixture IDs")
        for kind in Kind.allCases {
            try require((1...25).contains(catalog.candidates(for: kind).count), "candidate limit for \(kind)")
        }
        for example in examples {
            guard case .automatic = CompletionInput.atEnd(of: example.text) else { throw LabError("expected a plain draft in \(example.id)") }
            if let expected = example.expected {
                try require(catalog.entries.contains { $0.id == expected }, "target outside candidates in \(example.id)")
            }
        }
        try require(catalog.namedCandidates(in: "问一下 Alice").map(\.id) == ["o-alice-chen", "o-alice-wang"], "shortlist discarded a same-name candidate")
        try require(catalog.namedCandidates(in: "Review a malice report").allSatisfy { !$0.id.hasPrefix("o-alice") }, "shortlist matched a partial English word")
        try require(catalog.namedCandidates(in: "把 atlasctl 打开").contains { $0.id == "o-cli" }, "shortlist missed an alias")
        try require(Edit.atEnd(of: "写信给 editor@example.com") == nil, "email incorrectly matched")
        try require(Edit.atEnd(of: "看 [[Atlas]]") == nil, "closed page incorrectly matched")
        try require(Edit.atEnd(of: "上个区块\n看 [[团队周")?.before == "上个区块\n看 ", "multiline prefix lost")
        try require(Edit.atEnd(of: "已经完成 [[Atlas\n") == nil, "prior line incorrectly matched")
        try require(Edit.atEnd(of: "看 [[Atlas ")?.query == "Atlas ", "trailing space lost")
        try require(Edit.atEnd(of: "写一条 #[[release no")?.kind == .tag, "multiword tag incorrectly parsed")
        try require(Edit.atEnd(of: "问@Alice")?.kind == .object, "object after CJK text incorrectly parsed")
        try require(Edit.atEnd(of: "问@[[Alice Wang]] ") == nil, "completed object incorrectly matched")
        try require(replacement("写一条 #[[release no", id: "t-release-notes") == "写一条 #[[release notes]] ", "incorrect tag insertion")
        try require(replacement("前文 [[团队周", id: "p-zh-team") == "前文 [[团队周会]] ", "incorrect page insertion")
        try require(replacement("请找 @Alice", id: "o-alice-wang") == "请找 @[[Alice Wang]] ", "incorrect object insertion")
        try require(replacement("请找 @Alice", id: "p-atlas-index") == nil, "accepted an entry of the wrong type")
        try require(replacement("前文 [[团队周", id: "invented") == nil, "accepted an unknown entry")
        try require(replacement("发票和预算找 Alice", id: "o-alice-wang") == "发票和预算找 @[[Alice Wang]] ", "did not replace a plain name prefix")
        try require(replacement("摘录内容归档到读书笔记", id: "t-zh-reading") == "摘录内容归档到读书笔记 #读书笔记 ", "did not append tag while preserving text")
        try require(replacement("上一个段落\n去看团队周", id: "p-zh-team") == "上一个段落\n去看[[团队周会]] ", "did not preserve previous paragraphs")
        try require(replacement("前面已有 [[团队周会]] ", id: "p-zh-team") == nil, "duplicated an existing reference")
        if let alice = catalog.entries.first(where: { $0.id == "o-alice-wang" }) {
            let head = "发票找 Alice"
            let draft = Draft(text: head + "，周五前处理", caret: head.count)
            try require(draft.applying(alice)?.text == "发票找 @[[Alice Wang]]，周五前处理", "did not preserve text after the caret")
            try require(Draft(text: head, caret: nil).input == nil, "analyzed a text selection")
            let source = Draft(text: head, caret: head.count)
            let continued = head + "，周五前处理"
            try require(source.anchored(in: Draft(text: continued, caret: continued.count))?.applying(alice)?.text == "发票找 @[[Alice Wang]]，周五前处理", "continuous typing lost new text")
            let newWord = head + "Chen"
            try require(source.anchored(in: Draft(text: newWord, caret: newWord.count)) == nil, "suggested a completion inside a continuing name")
            let changed = "机票找 Alice，周五前处理"
            try require(source.anchored(in: Draft(text: changed, caret: changed.count)) == nil, "kept a suggestion after its source changed")
        }
        let start = ContinuousClock.now
        var queue = DraftQueue()
        let firstDraft = Draft(text: "找财务同事", caret: 5)
        queue.update(firstDraft, at: start)
        try require(queue.take(at: start + .milliseconds(299)) == nil, "ran before the idle interval")
        try require(queue.take(at: start + .milliseconds(300)) == firstDraft, "idle draft was not scheduled")
        var lastDraft = firstDraft
        for index in 0...6 {
            let typing = "预算审批" + String(repeating: "中", count: index)
            lastDraft = Draft(text: typing, caret: typing.count)
            queue.update(lastDraft, at: start + .seconds(1) + .milliseconds(index * 150))
        }
        try require(queue.take(at: start + .milliseconds(1999)) == nil, "ran before the maximum wait")
        try require(queue.take(at: start + .seconds(2)) == lastDraft, "continuous typing prevented analysis")
        try require(queue.deadline == nil, "did not clear the consumed draft")
        try require(Decision(id: "test", probability: 0.89, margin: 0.78, milliseconds: 0).suggestion == nil, "accepted a low score")
        try require(Decision(id: "test", probability: 0.91, margin: 0.19, milliseconds: 0).suggestion == nil, "accepted a low margin")
        try require(Decision(id: nil, probability: 0.99, margin: 0.98, milliseconds: 0).suggestion == nil, "turned NONE into a suggestion")
    }

    private static func replacement(_ text: String, id: String) -> String? {
        guard let input = CompletionInput.atEnd(of: text), let entry = Fixtures.catalog.entries.first(where: { $0.id == id }) else { return nil }
        return input.inserting(entry, into: text)
    }

    private static func require(_ condition: Bool, _ message: String) throws {
        guard condition else { throw LabError(message) }
    }

    private static func percentile(_ values: [Double], _ fraction: Double) -> Double? {
        let ordered = values.sorted()
        guard !ordered.isEmpty else { return nil }
        return ordered[max(0, Int(ceil(Double(ordered.count) * fraction)) - 1)]
    }

    private static func score(_ trials: [Trial], prediction: KeyPath<Trial, String?>) -> Score {
        let positive = trials.filter { $0.expected != nil }
        let negative = trials.filter { $0.expected == nil }
        let offered = trials.filter { $0[keyPath: prediction] != nil }
        return Score(correct: trials.count { $0[keyPath: prediction] == $0.expected }, evaluated: trials.count,
                     correctPositive: positive.count { $0[keyPath: prediction] == $0.expected }, positive: positive.count,
                     correctAbstentions: negative.count { $0[keyPath: prediction] == nil }, negative: negative.count,
                     correctOffers: offered.count { $0[keyPath: prediction] == $0.expected }, offered: offered.count)
    }
}
