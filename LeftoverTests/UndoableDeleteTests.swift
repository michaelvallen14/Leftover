import Foundation
import Testing
@testable import Leftover

@MainActor
struct UndoableDeleteTests {
    private final class Log { var deleted: [UUID] = [] }

    @Test("Deletes once the undo window ends, not before")
    func deletesAfterWindow() async throws {
        let log = Log()
        let deleter = UndoableDelete(window: .milliseconds(50)) { log.deleted.append($0) }
        let id = UUID()
        deleter.delete(id: id, name: "Taco Shed")
        #expect(deleter.pending?.name == "Taco Shed")
        #expect(log.deleted.isEmpty)
        try await Task.sleep(for: .milliseconds(300))
        #expect(log.deleted == [id])
        #expect(deleter.pending == nil)
    }

    @Test("Undo keeps it: nothing is ever deleted")
    func undoKeeps() async throws {
        let log = Log()
        let deleter = UndoableDelete(window: .milliseconds(50)) { log.deleted.append($0) }
        deleter.delete(id: UUID(), name: "Taco Shed")
        deleter.undo()
        try await Task.sleep(for: .milliseconds(300))
        #expect(log.deleted.isEmpty && deleter.pending == nil)
    }

    @Test("Deleting another, or leaving, finishes the waiting one straight away")
    func finishesEarly() {
        let log = Log()
        let deleter = UndoableDelete(window: .seconds(60)) { log.deleted.append($0) }
        let first = UUID(), second = UUID()
        deleter.delete(id: first, name: "One")
        deleter.delete(id: second, name: "Two")
        #expect(log.deleted == [first])
        #expect(deleter.pending?.id == second)
        deleter.finish()
        #expect(log.deleted == [first, second])
        deleter.finish() // nothing left: no double delete
        #expect(log.deleted == [first, second])
    }
}
