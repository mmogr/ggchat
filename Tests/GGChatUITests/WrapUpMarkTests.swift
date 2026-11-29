import SwiftData
import XCTest

@testable import GGChatCore
@testable import GGChatUI

/// A reply kept on this phone whose run said it took a press of "Wrap up
/// thinking" says so: its message is marked, in an optional column, kept
/// across a relaunch, a read-on and a Continue, copied on a branch, and
/// never sent to any server.
@MainActor
final class WrapUpMarkTests: XCTestCase {
    private typealias Runs = AppModelRunTests
    private static let stamp = Date(timeIntervalSince1970: 1_700_000_000)
    private static let marked: [[ChatEvent]] = [[.reasoning("Let me")], [.thinkingWrappedUp], [.delta("Done.")]]

    /// A reply whose stream held the mark is stored marked, and one whose
    /// stream did not is not.
    func testAReplyIsMarkedWhenItsStreamHeldTheMarkAndOnlyThen() async throws {
        for (frames, marks) in [(Self.marked, true), (WrapUpPressTests.frames, false)] {
            let store = SwiftDataStore(container: SwiftDataStore.inMemoryContainer())
            let (model, _) = try await Runs.makeModel(behind: FakeRunHub(frames: frames), store: store)
            await model.send("why?")?.value
            XCTAssertEqual(try Runs.last(model).content, "Done.")
            XCTAssertEqual(try Runs.last(model).thinkingWrappedUp, marks)
            let read = try XCTUnwrap(try store.loadConversations().first?.messages.last)
            XCTAssertEqual(read.thinkingWrappedUp, marks)
        }
    }

    private func conversation(marked: Bool) -> Conversation {
        Conversation(
            title: "why", providerID: UUID(), model: "m",
            messages: [
                Message(role: .user, content: "why?", createdAt: Self.stamp),
                Message(
                    role: .assistant, content: "Done.", reasoning: "Let me", createdAt: Self.stamp,
                    thinkingWrappedUp: marked),
            ], createdAt: Self.stamp, updatedAt: Self.stamp)
    }

    private func rows(_ store: SwiftDataStore) throws -> [Bool?] {
        try store.context.fetch(FetchDescriptor<MessageRecord>()).sorted { $0.order < $1.order }
            .map(\.thinkingWrappedUp)
    }

    /// The store keeps the mark, written true or not at all, whether the
    /// row is new or already there.
    func testTheStoreKeepsTheMarkWhetherTheRowIsNewOrThere() throws {
        let fresh = SwiftDataStore(container: SwiftDataStore.inMemoryContainer())
        try fresh.save(conversation: conversation(marked: true))
        XCTAssertEqual(try rows(fresh), [nil, true])
        XCTAssertEqual(try fresh.loadConversations().first?.messages.map(\.thinkingWrappedUp), [false, true])

        let container = SwiftDataStore.inMemoryContainer()
        let store = SwiftDataStore(container: container)
        var kept = conversation(marked: false)
        try store.save(conversation: kept)
        XCTAssertEqual(try rows(store), [nil, nil])
        kept.messages[1].thinkingWrappedUp = true
        try store.save(conversation: kept)
        XCTAssertEqual(try rows(store), [nil, true])
        let read = try XCTUnwrap(try SwiftDataStore(container: container).loadConversations().first)
        XCTAssertEqual(read.messages, kept.messages)
    }

    /// A message stored by a build from before the mark reads unmarked.
    func testAMessageStoredBeforeTheMarkReadsUnmarked() throws {
        let scratch = StoreScratch()
        defer { scratch.remove() }
        try FileManager.default.createDirectory(at: scratch.support, withIntermediateDirectories: true)
        let url = scratch.support.appending(path: "older.store")
        func container(_ schema: Schema) throws -> ModelContainer {
            try ModelContainer(
                for: schema,
                configurations: [ModelConfiguration("ggchat", schema: schema, url: url, cloudKitDatabase: .none)])
        }
        do {
            let written = try container(BeforeDrawing.schema)
            let record = BeforeDrawing.ConversationRecord(id: UUID(), title: "before", createdAt: Self.stamp)
            written.mainContext.insert(record)
            let message = BeforeDrawing.MessageRecord(
                id: UUID(), role: "assistant", content: "Done.", createdAt: Self.stamp, order: 0)
            message.reasoning = "Let me"
            message.conversation = record
            written.mainContext.insert(message)
            try written.mainContext.save()
        }
        let opened = SwiftDataStore(container: try container(SwiftDataStore.schema))
        let read = try XCTUnwrap(try opened.loadConversations().first?.messages.first)
        XCTAssertEqual(read.reasoning, "Let me")
        XCTAssertFalse(read.thinkingWrappedUp)
    }

    /// A reply read on into a message already marked stays marked though
    /// the later reading meets no mark, and one that meets the mark only in
    /// the later reading becomes marked.
    func testAReadOnKeepsAMarkAndMarksAReplyThatMeetsItLater() async throws {
        let frames: [[ChatEvent]] = [[.reasoning("Let me")], [.thinkingWrappedUp], [.delta("Done.")]]
        for dropAt: UInt32 in [2, 1] {
            let hub = FakeRunHub(frames: frames)
            hub.with { state in
                state.dropAt = dropAt
                state.holdAt = dropAt
            }
            let (model, _) = try await Runs.makeModel(behind: hub)
            await model.send("why?")?.value
            try await Runs.until("the read-on, held") { hub.with(\.held).count == 1 }
            XCTAssertEqual(try Runs.last(model).thinkingWrappedUp, dropAt == 2, "before the read-on, \(dropAt)")
            hub.release()
            try await Runs.until("the read-on's end") { Runs.settled(model) }
            XCTAssertEqual(hub.with { $0.reads.map(\.after) }, [0, dropAt])
            XCTAssertEqual(try Runs.last(model).content, "Done.")
            XCTAssertTrue(try Runs.last(model).thinkingWrappedUp, "after the read-on, \(dropAt)")
        }
    }

    /// A Continue into a marked partial keeps the mark, though the run it
    /// continues with meets none.
    func testAContinueKeepsTheMark() async throws {
        let hub = FakeRunHub(frames: Self.marked)
        hub.with { $0.ending = .cancelled }
        let (model, _) = try await Runs.makeModel(behind: hub)
        await model.send("why?")?.value
        let partial = try Runs.last(model)
        XCTAssertTrue(partial.isPartial)
        XCTAssertTrue(partial.thinkingWrappedUp)
        hub.with { state in
            state.frames = [[.delta(" More.")]]
            state.ending = .completed
        }
        await model.continueReply()?.value
        let continued = try Runs.last(model)
        XCTAssertEqual(continued.id, partial.id)
        XCTAssertEqual(continued.content, "Done. More.")
        XCTAssertTrue(continued.thinkingWrappedUp)
    }

    /// A branch that copies the reply copies its mark, and no run.
    func testABranchCopiesTheMark() async throws {
        let (model, _) = try await Runs.makeModel(behind: FakeRunHub(frames: Self.marked))
        await model.send("why?")?.value
        let reply = try Runs.last(model)
        let from = try XCTUnwrap(model.selectedConversationID)
        model.branch(from: reply.id, in: from)
        let branch = try XCTUnwrap(model.conversations.first { $0.branchOf == from })
        let copy = try XCTUnwrap(branch.messages.last)
        XCTAssertEqual(copy.originID, reply.id)
        XCTAssertTrue(copy.thinkingWrappedUp)
        XCTAssertFalse(copy.runCanWrapUp)
    }

    /// A request built from a marked reply is byte for byte the one built
    /// from the same reply unmarked: the mark is never sent.
    func testTheMarkIsNeverSent() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let bodies = try [true, false].map { marked in
            let request = ChatRequest(model: "m", messages: conversation(marked: marked).requestMessages)
            return try encoder.encode(ChatCompletionRequest(request))
        }
        XCTAssertEqual(bodies[0], bodies[1])
        XCTAssertFalse(String(decoding: bodies[0], as: UTF8.self).contains("wrap"))
    }
}
