import Foundation
import Observation

/// Delete now, undo for a few seconds.
///
/// Nothing is deleted straight away: the item is set aside (the list hides
/// it) and deleted for real when the undo window ends, when another item is
/// deleted, or when `finish()` is called (leaving the screen or the app).
/// Undo simply forgets it, so nothing has to be rebuilt.
@MainActor
@Observable
final class UndoableDelete {
    struct Pending: Equatable {
        let id: UUID
        let name: String
    }

    private(set) var pending: Pending?

    private let window: Duration
    private let commit: (UUID) -> Void
    @ObservationIgnored private var timer: Task<Void, Never>?

    init(window: Duration = .seconds(5), commit: @escaping (UUID) -> Void) {
        self.window = window
        self.commit = commit
    }

    func delete(id: UUID, name: String) {
        finish() // one at a time: the previous one goes for good
        pending = Pending(id: id, name: name)
        timer = Task { [weak self, window] in
            try? await Task.sleep(for: window)
            guard !Task.isCancelled else { return }
            self?.finish()
        }
    }

    func undo() {
        timer?.cancel()
        pending = nil
    }

    /// Deletes whatever is waiting, now.
    func finish() {
        timer?.cancel()
        guard let pending else { return }
        self.pending = nil
        commit(pending.id)
    }
}
