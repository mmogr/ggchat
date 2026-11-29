import GGChatCore
import SwiftData
import XCTest

@testable import GGChatUI

/// Whether a run's thinking can be wrapped up is what its `PUT` was answered
/// with (`RunInfo.canWrapUp`), and is kept where the run's id is kept, since
/// a reading that picks the run up again is rebuilt from what was kept: on
/// the message for a chat kept here, in an optional column beside the run's
/// frames, and on the held run for one of the Mac's chats. It is never asked
/// for again, and goes with the run's id once the run ends.
@MainActor
final class WrapUpKeptTests: XCTestCase {
    private typealias Runs = AppModelRunTests
    private static let frames: [[ChatEvent]] = [[.reasoning("Let me")], [.reasoning(" check.")], [.delta("Done.")]]
    private static let stamp = Date(timeIntervalSince1970: 1_700_000_000)

    /// A chat kept here whose reading drops reads on knowing what the `PUT`
    /// said, without a second `PUT`: the message kept it beside the run's
    /// id. Once the run ends the message holds none.
    func testAKeptRunsAnswerOutlivesAReadOnWithoutAskingAgainAndGoesWithTheRun() async throws {
        for says in [true, false] {
            let hub = FakeRunHub(frames: Self.frames)
            hub.with { state in
                state.canWrapUp = says
                state.dropAt = 1
                state.holdAt = 2
            }
            let (model, _) = try await Runs.makeModel(behind: hub)
            let first = try XCTUnwrap(model.send("why?"))
            XCTAssertEqual(model.liveReply?.canWrapUp, false, "known before the PUT was answered")
            await first.value
            XCTAssertEqual(try Runs.last(model).runCanWrapUp, says, "the message did not keep what the PUT said")
            try await Runs.until("the read-on") { model.liveReply?.cursor == 2 }
            XCTAssertEqual(model.liveReply?.canWrapUp, says, "the read-on lost what the PUT said")
            XCTAssertEqual(hub.with(\.starts).count, 1, "the run was asked for again")
            XCTAssertEqual(hub.with { $0.reads.map(\.after) }, [0, 1])

            hub.release()
            try await Runs.until("the end") { Runs.settled(model) }
            XCTAssertEqual(try Runs.last(model).content, "Done.")
            XCTAssertFalse(try Runs.last(model).runCanWrapUp, "an ended run's answer was kept")
        }
    }

    private func conversation(canWrapUp: Bool) -> Conversation {
        Conversation(
            title: "why", providerID: UUID(), model: "m",
            messages: [
                Message(role: .user, content: "why?", createdAt: Self.stamp),
                Message(
                    role: .assistant, content: "Let", isPartial: true, createdAt: Self.stamp, runID: "run-1",
                    runCursor: 2, runCanWrapUp: canWrapUp),
            ], createdAt: Self.stamp, updatedAt: Self.stamp)
    }

    private func rows(_ store: SwiftDataStore) throws -> [Bool?] {
        try store.context.fetch(FetchDescriptor<MessageRecord>()).sorted { $0.order < $1.order }.map(\.runCanWrapUp)
    }

    /// The store keeps it across a relaunch, written true or not at all,
    /// whether the row is new or already there, and drops it with the run.
    func testTheStoreKeepsItBesideTheRunAndDropsItWithTheRun() throws {
        let container = SwiftDataStore.inMemoryContainer()
        let store = SwiftDataStore(container: container)
        var kept = conversation(canWrapUp: false)
        try store.save(conversation: kept)
        XCTAssertEqual(try rows(store), [nil, nil])
        kept.messages[1].runCanWrapUp = true
        try store.save(conversation: kept)
        XCTAssertEqual(try rows(store), [nil, true])
        let read = try XCTUnwrap(try SwiftDataStore(container: container).loadConversations().first)
        XCTAssertEqual(read.messages.map(\.runCanWrapUp), [false, true])
        XCTAssertEqual(read.messages, kept.messages)

        let fresh = SwiftDataStore(container: SwiftDataStore.inMemoryContainer())
        try fresh.save(conversation: conversation(canWrapUp: true))
        XCTAssertEqual(try rows(fresh), [nil, true], "a new row did not keep it")

        kept.messages[1].runID = nil
        kept.messages[1].runCursor = nil
        kept.messages[1].runCanWrapUp = false
        try store.save(conversation: kept)
        XCTAssertEqual(try rows(store), [nil, nil])
    }

    /// A message stored by a build from before the press has no value, and
    /// reads as a run that cannot be wrapped up.
    func testAMessageStoredBeforeThePressReadsFalse() throws {
        let scratch = StoreScratch()
        defer { scratch.remove() }
        try FileManager.default.createDirectory(at: scratch.support, withIntermediateDirectories: true)
        let url = scratch.support.appending(path: "older.store")
        func container(_ schema: Schema) throws -> ModelContainer {
            let configuration = ModelConfiguration("ggchat", schema: schema, url: url, cloudKitDatabase: .none)
            return try ModelContainer(for: schema, configurations: [configuration])
        }
        do {
            let written = try container(BeforeDrawing.schema)
            let record = BeforeDrawing.ConversationRecord(id: UUID(), title: "before", createdAt: Self.stamp)
            written.mainContext.insert(record)
            let message = BeforeDrawing.MessageRecord(
                id: UUID(), role: "assistant", content: "Let", createdAt: Self.stamp, order: 0)
            message.runID = "run-1"
            message.runCursor = 2
            message.conversation = record
            written.mainContext.insert(message)
            try written.mainContext.save()
        }
        let opened = SwiftDataStore(container: try container(SwiftDataStore.schema))
        let read = try XCTUnwrap(try opened.loadConversations().first?.messages.first)
        XCTAssertEqual(read.runID, "run-1")
        XCTAssertFalse(read.runCanWrapUp)
    }

    /// One of the Mac's chats keeps it on the held run, and a launch gives
    /// it back to the reply it rebuilds, without asking again.
    func testAMacsTurnKeepsItOnTheHeldRunAndALaunchGivesItBack() async throws {
        let store = InMemoryStore()
        let hub = FakeChatsHub()
        hub.with { $0.turnCanWrapUp = true }
        hub.runs.with { $0.holdAt = 2 }
        let (model, config) = try await HubChatContinueTests.opened(hub, store: store)
        model.sendToHubChat("why?")
        try await Runs.until("two frames") { model.openHubReply?.cursor == 2 }
        let reply = try XCTUnwrap(model.openHubReply)
        XCTAssertTrue(reply.canWrapUp)
        XCTAssertEqual(
            try store.loadHubRuns(forProvider: config.id), [HeldHubRun(runID: reply.runID, chatID: 12, canWrapUp: true)]
        )

        for held in [true, false] {
            let launched = AppModel(
                store: store, secrets: InMemorySecrets(), log: NoopLogSink(),
                registry: LoopbackProviderRegistry())
            try store.save(hubRuns: [HeldHubRun(runID: "run-9", chatID: 12, canWrapUp: held)], forProvider: config.id)
            launched.providers = [config]
            launched.loadHeldHubRuns()
            XCTAssertEqual(launched.hubReplies.map(\.canWrapUp), [held])
        }
        XCTAssertEqual(hub.with(\.turns).count, 1, "the turn was asked for again")
    }

    /// The held runs go to the store as JSON. One a build from before the
    /// press kept has no word on it and reads as one that cannot be wrapped
    /// up, not as no held run at all.
    func testAHeldRunKeptBeforeThePressReadsFalseAndIsStillHeld() throws {
        let store = SwiftDataStore(container: SwiftDataStore.inMemoryContainer())
        let id = UUID()
        try store.save(provider: ProviderConfig(id: id, name: "home", kind: .pipe(ticketDigest: "abc")))
        let runs = [HeldHubRun(runID: "run-1", chatID: 12, canWrapUp: true), HeldHubRun(runID: "run-2", chatID: 9)]
        try store.save(hubRuns: runs, forProvider: id)
        XCTAssertEqual(try store.loadHubRuns(forProvider: id), runs)

        let row = try XCTUnwrap(try store.context.fetch(FetchDescriptor<ProviderRecord>()).first)
        row.hubLiveRunsData = Data(#"[{"runID":"run-1","chatID":12}]"#.utf8)
        try store.context.save()
        XCTAssertEqual(try store.loadHubRuns(forProvider: id), [HeldHubRun(runID: "run-1", chatID: 12)])
        XCTAssertFalse(try XCTUnwrap(try store.loadHubRuns(forProvider: id).first).canWrapUp)
    }
}
