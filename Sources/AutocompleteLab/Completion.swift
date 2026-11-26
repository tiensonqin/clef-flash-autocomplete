import Foundation

nonisolated enum Kind: String, Codable, CaseIterable {
    case page = "页面"
    case tag = "标签"
    case object = "对象"

    var modelName: String {
        switch self {
        case .page: "page"
        case .tag: "tag"
        case .object: "object"
        }
    }
}

nonisolated struct Entry: Identifiable, Codable {
    let id: String
    let kind: Kind
    let name: String
    let description: String
    let aliases: [String]

    var insertion: String {
        switch kind {
        case .page: "[[\(name)]]"
        case .tag: name.contains(where: \.isWhitespace) ? "#[[\(name)]]" : "#\(name)"
        case .object: "@[[\(name)]]"
        }
    }
}

nonisolated struct Edit: Equatable, Sendable {
    let kind: Kind
    let before: String
    let query: String

    static func atEnd(of text: String) -> Edit? {
        let patterns: [(Kind, Regex<(Substring, Substring)>)] = [
            (.tag, /#\[\[([^\[\]\n]*)$/),
            (.object, /@\[\[([^\[\]\n]*)$/),
            (.page, /\[\[([^\[\]\n]*)$/),
            (.tag, /#([\p{L}\p{M}\p{N}_\-]*)$/),
            (.object, /@([^@\[\]#\n,.!?，。！？:]*)$/),
        ]
        let hits = patterns.compactMap { kind, pattern -> (Edit, String.Index)? in
            guard let match = text.firstMatch(of: pattern), match.range.upperBound == text.endIndex else { return nil }
            let before = text[..<match.range.lowerBound]
            if let previous = before.last {
                if kind == .page && (previous == "#" || previous == "@") { return nil }
                if kind != .page && previous.isASCII && (previous.isLetter || previous.isNumber || previous == "_") { return nil }
            }
            return (Edit(kind: kind, before: String(before),
                         query: String(match.output.1)), match.range.lowerBound)
        }
        return hits.max { $0.1 < $1.1 }?.0
    }

    func inserting(_ entry: Entry) -> String? {
        guard entry.kind == kind else { return nil }
        return before + entry.insertion + " "
    }
}

nonisolated struct Catalog {
    let entries: [Entry]
    private let names: [[String]]

    init(_ entries: [Entry]) {
        precondition(Set(entries.map(\.id)).count == entries.count)
        self.entries = entries
        names = entries.map { entry in
            ([entry.name] + entry.aliases).flatMap { name -> [String] in
                let folded = name.lowercased()
                guard folded.allSatisfy(\.isASCII), folded.contains(" "),
                      let first = folded.split(separator: " ").first, first.count >= 4 else { return [folded] }
                return [folded, String(first)]
            }
        }
    }

    func candidates(for kind: Kind) -> [Entry] {
        entries.filter { $0.kind == kind }
    }

    func namedCandidates(in text: String) -> [Entry] {
        let draft = text.lowercased()
        return zip(entries, names).compactMap { entry, names in
            names.contains { Self.containsName($0, in: draft) } ? entry : nil
        }
    }

    private static func containsName(_ name: String, in draft: String) -> Bool {
        guard name.allSatisfy(\.isASCII) else { return draft.contains(name) }
        guard name.count >= 3 else { return false }
        func isWord(_ char: Character) -> Bool {
            char.isASCII && (char.isLetter || char.isNumber || char == "_")
        }
        var start = draft.startIndex
        while let match = draft.range(of: name, options: .literal, range: start..<draft.endIndex) {
            let before = match.lowerBound == draft.startIndex || !isWord(draft[draft.index(before: match.lowerBound)])
            let after = match.upperBound == draft.endIndex || !isWord(draft[match.upperBound])
            if before && after { return true }
            start = match.upperBound
        }
        return false
    }
}

nonisolated enum CompletionInput {
    case explicit(Edit)
    case automatic(String)

    static func atEnd(of text: String) -> Self? {
        if let edit = Edit.atEnd(of: text) { return .explicit(edit) }
        let start = text.lastIndex(of: "\n").map { text.index(after: $0) } ?? text.startIndex
        let line = text[start...]
        guard line.lazy.filter({ $0.isLetter || $0.isNumber }).prefix(4).count == 4 else { return nil }
        return .automatic(String(line.suffix(400)))
    }

    func inserting(_ entry: Entry, into text: String) -> String? {
        switch self {
        case .explicit(let edit): return edit.inserting(entry)
        case .automatic(let draft):
            guard !draft.contains(entry.insertion) else { return nil }
            if entry.kind != .tag, let suffix = Self.matchingSuffix(in: draft, entry: entry) {
                return text.dropLast(suffix.count) + entry.insertion + " "
            }
            let separator = text.last?.isWhitespace == true ? "" : " "
            return text + separator + entry.insertion + " "
        }
    }

    private static func matchingSuffix(in draft: String, entry: Entry) -> Substring? {
        let names = ([entry.name] + entry.aliases).map { $0.lowercased() }
        let limit = min(draft.count, names.map(\.count).max() ?? 0)
        guard limit >= 2 else { return nil }
        for size in (2...limit).reversed() {
            let suffix = draft.suffix(size)
            guard let first = suffix.first, let last = suffix.last, first.isLetter, last.isLetter || last.isNumber else { continue }
            if first.isASCII {
                guard size >= 3 else { continue }
                if let preceding = draft.dropLast(size).last,
                   preceding.isASCII && (preceding.isLetter || preceding.isNumber || preceding == "_") { continue }
            }
            if names.contains(where: { $0.hasPrefix(suffix.lowercased()) }) { return suffix }
        }
        return nil
    }
}

nonisolated struct Draft: Equatable {
    let text: String
    let caret: Int?

    private var boundary: String.Index? {
        guard let caret, caret >= 0 else { return nil }
        return text.index(text.startIndex, offsetBy: caret, limitedBy: text.endIndex)
    }

    var input: CompletionInput? {
        guard let boundary else { return nil }
        let before = text[..<boundary]
        if let previous = before.last, let next = text[boundary...].first,
           previous.isASCII, next.isASCII, previous.isLetter, next.isLetter { return nil }
        return CompletionInput.atEnd(of: String(before))
    }

    func applying(_ entry: Entry) -> (text: String, caret: Int)? {
        guard let boundary, let replacement = input?.inserting(entry, into: String(text[..<boundary])) else { return nil }
        let after = text[boundary...]
        let needsSeparator = after.first.map { !$0.isWhitespace && !$0.isPunctuation } ?? true
        let inserted = needsSeparator ? replacement : String(replacement.dropLast())
        return (inserted + after, inserted.count)
    }

    func anchored(in current: Draft) -> Draft? {
        if self == current { return self }
        guard let caret, caret == text.count, current.caret == current.text.count,
              current.text.count > caret, current.text.hasPrefix(text),
              let next = current.text.dropFirst(caret).first else { return nil }
        let boundary = next.isWhitespace || next.isPunctuation || text.last.map { $0.isWhitespace || $0.isPunctuation } == true
        guard boundary else { return nil }
        let anchored = Draft(text: current.text, caret: caret)
        return anchored.input == nil ? nil : anchored
    }
}
