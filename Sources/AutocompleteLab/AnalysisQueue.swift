import Foundation
import Observation

nonisolated struct DraftQueue {
    static let idle = Duration.milliseconds(300)
    static let maximumWait = Duration.seconds(1)

    private var firstEdit: ContinuousClock.Instant?
    private var pending: Draft?
    private(set) var deadline: ContinuousClock.Instant?

    mutating func update(_ draft: Draft, at now: ContinuousClock.Instant) {
        let first = firstEdit ?? now
        firstEdit = first
        pending = draft
        deadline = min(first + Self.maximumWait, now + Self.idle)
    }

    mutating func take(at now: ContinuousClock.Instant) -> Draft? {
        guard let deadline, deadline <= now else { return nil }
        let draft = pending
        self = DraftQueue()
        return draft
    }
}

@Observable
final class CompletionAnalysis {
    struct Answer {
        let source: Draft
        let decision: Decision
    }

    private(set) var answer: Answer?
    private(set) var failure: String?
    private(set) var isChecking = false

    @ObservationIgnored private let catalog: Catalog
    @ObservationIgnored private let clock = ContinuousClock()
    @ObservationIgnored private var latest: Draft?
    @ObservationIgnored private var queue = DraftQueue()
    @ObservationIgnored private var worker: Task<Void, Never>?
    @ObservationIgnored private var revision = 0

    init(catalog: Catalog) {
        self.catalog = catalog
    }

    func enqueue(_ draft: Draft) {
        guard draft != latest else { return }
        guard draft.input != nil else { clear(); return }
        latest = draft
        queue.update(draft, at: clock.now)
        failure = nil
        launchIfNeeded()
    }

    func clear() {
        revision += 1
        latest = nil
        queue = DraftQueue()
        answer = nil
        failure = nil
    }

    func stop() {
        clear()
        worker?.cancel()
    }

    private func launchIfNeeded() {
        guard worker == nil, queue.deadline != nil else { return }
        worker = Task { [weak self] in await self?.process() }
    }

    private func process() async {
        defer {
            worker = nil
            isChecking = false
            launchIfNeeded()
        }
        while let deadline = queue.deadline, !Task.isCancelled {
            do { try await clock.sleep(until: deadline) }
            catch { return }
            guard let source = queue.take(at: clock.now), let input = source.input else { continue }
            let startedAtRevision = revision
            isChecking = true
            do {
                let decision = try await Clef.decide(input, catalog: catalog)
                guard !Task.isCancelled else { return }
                if startedAtRevision == revision, let latest,
                   source == latest || (decision.suggestion != nil && source.anchored(in: latest) != nil) {
                    answer = Answer(source: source, decision: decision)
                }
            } catch {
                guard !Task.isCancelled else { return }
                if startedAtRevision == revision, latest == source { failure = error.localizedDescription }
            }
            isChecking = false
        }
    }
}
