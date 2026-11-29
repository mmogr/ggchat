import Foundation
import GGChatCore
import SwiftData
import XCTest

@testable import GGChatUI

/// A Mac's chat carried on from this phone: a send puts the new text alone,
/// the reply is read from the Mac's run into memory, Stop cancels it, and
/// the Mac's rows are read in its place once it ends. Nothing is written to
/// the phone's store.
@MainActor
final class HubChatContinueTests: XCTestCase {
    private let question = "And how do I fix it?"

    private func until(_ what: String, _ condition: () -> Bool) async throws {
        try await AppModelRunTests.until(what, condition)
    }

    /// A model behind `hub` with chat 12 open, its rows read, and the Mac's
    /// models listed, which opening a chat asks for: a test that then sets
    /// the list by hand is not overtaken by the one on its way.
    static func opened(
        _ hub: FakeChatsHub, store: any Store = InMemoryStore(), sleeper: any Sleeper = ReadOnSleeper(immediate: false),
        log: any LogSink = NoopLogSink()
    ) async throws -> (AppModel, ProviderConfig) {
        let (model, config) = try await AppModelRunTests.makeModel(
            behind: hub, store: store, log: log, sleeper: sleeper)
        try await AppModelRunTests.until("the list") { model.hubChats[config.id] != nil && model.hubListing.isEmpty }
        // Named, so the chat kept here stays when the Mac's opens, as the
        // tests that watch it need (`AppModel+Untouched`).
        if let kept = model.selectedConversation { model.renameConversation(kept.id, to: "Kept here") }
        model.selection = .hub(providerID: config.id, chatID: 12)
        try await AppModelRunTests.until("the rows") { model.openedHubChat?.state.showsRows == true }
        try await AppModelRunTests.until("the models") { model.models(for: config.id) == hub.with(\.models) }
        return (model, config)
    }

    private func counts(_ store: SwiftDataStore) throws -> [Int] {
        [
            try store.context.fetchCount(FetchDescriptor<ConversationRecord>()),
            try store.context.fetchCount(FetchDescriptor<MessageRecord>()),
        ]
    }

    static func shown(_ model: AppModel) -> [String] {
        guard case .read(let rows)? = model.openedHubChat?.state else { return [] }
        return rows.map(\.content)
    }

    func testASendPutsOnlyTheNewTextAndTheReplyIsReadThenReplacedByTheMacsRows() async throws {
        let store = SwiftDataStore(container: SwiftDataStore.inMemoryContainer())
        let hub = FakeChatsHub()
        hub.runs.with { $0.holdAt = UInt32(FakeChatsHub.reply.count) }
        let (model, _) = try await Self.opened(hub, store: store)
        let before = try counts(store)

        model.sendToHubChat("  \(question)\n")
        try await until("the reply") { model.openHubReply?.content == "Pin the version." }
        let reply = try XCTUnwrap(model.openHubReply)
        XCTAssertEqual(reply.reasoning, "It moved.")
        XCTAssertEqual(reply.tools, ["Read File: Cargo.lock"])
        XCTAssertEqual(reply.question, question)
        XCTAssertTrue(model.openHubChatIsWriting)
        XCTAssertNotNil(UUID(uuidString: reply.runID), "the run id was not minted here")
        let turns = hub.with(\.turns)
        XCTAssertEqual(turns.map(\.turn), [HubTurn(conversationID: 12, content: question)])
        XCTAssertEqual(turns.map(\.runID), [reply.runID])
        XCTAssertEqual(hub.runs.with { $0.reads.map(\.after) }, [0])
        XCTAssertEqual(try counts(store), before, "the send wrote to the store")

        hub.with { $0.chats[12] = FakeChatsHub.saved(question, "Pin the version.") }
        hub.runs.release()
        try await until("the Mac's rows") { model.hubReplies.isEmpty }
        XCTAssertEqual(Self.shown(model).suffix(2), [question, "Pin the version."])
        XCTAssertEqual(hub.with(\.opens), [12, 12])
        XCTAssertFalse(model.openHubChatIsWriting)
        XCTAssertNil(model.openedHubChat?.notice)
        XCTAssertEqual(try counts(store), before, "the end wrote to the store")
        XCTAssertEqual(model.conversations.count, 1)
        XCTAssertEqual(hub.runs.with(\.cancels), [])
    }

    /// Stop cancels the run on the Mac, reads on from where the reply was to
    /// the run's end, and then reads the rows the Mac saved.
    func testStopCancelsTheRunAndTheRowsAreReadOnceItEnds() async throws {
        let hub = FakeChatsHub()
        hub.runs.with { $0.holdAt = 2 }
        let (model, _) = try await Self.opened(hub)
        model.sendToHubChat(question)
        try await until("two frames") { model.openHubReply?.cursor == 2 }
        XCTAssertEqual(model.openHubReply?.reasoning, "It ")
        let runID = try XCTUnwrap(model.openHubReply?.runID)

        model.stopHubReply()
        try await until("the rows") { model.hubReplies.isEmpty }
        XCTAssertEqual(hub.runs.with(\.cancels), [runID])
        XCTAssertEqual(hub.runs.with { $0.reads.map(\.after) }, [0, 2])
        XCTAssertEqual(hub.with(\.opens), [12, 12])
    }

    /// Each way the Mac refuses a turn is said in the view, in its own words,
    /// and nothing is read or kept.
    func testEachRefusalIsSaidInTheViewAndKeepsNothing() async throws {
        let hub = FakeChatsHub()
        let (model, _) = try await Self.opened(hub)
        let busy = ProviderError.server(status: 429, code: "agent_busy", message: "all agent loop slots are in use")
        let cases: [(HubTurnFailure, String)] = [
            (.noModel, "This chat has no model and nothing is running on home. Start a model there."),
            (.replyInProgress, "A reply is already being written on home."),
            (.chatGone, "home no longer has this chat."),
            (.refused(busy), "home did not take this message. all agent loop slots are in use"),
        ]
        for (failure, line) in cases {
            hub.with { $0.turnFailure = failure }
            await model.sendToHubChat(question)?.value
            XCTAssertEqual(model.openedHubChat?.notice, line, "\(failure)")
            XCTAssertEqual(model.hubReplies.count, 0, "\(failure)")
            XCTAssertEqual(model.takeUnsentHubDraft()?.text, question, "the text was not given back: \(failure)")
            XCTAssertNil(model.openedHubChat?.unsent)
        }
        XCTAssertEqual(hub.runs.with(\.reads).count, 0)
        XCTAssertEqual(hub.with(\.turns).count, cases.count)
    }

    /// A turn that waited in line for one of the Mac's agent slots and gave
    /// up, which gglib 0.36.0 ends failed with `agent_busy` and no row
    /// saved, is said as the 429 it used to be: the Mac did not take the
    /// message, with the line that says to try again. The text is given
    /// back, no run is kept, the rows are not read again, and the next send
    /// starts another run.
    func testATurnThatGaveUpWaitingForAnAgentSlotGivesItsTextBack() async throws {
        let busy = "all agent loop slots are in use; try again later"
        let waits = (1...3).map { (second: UInt64) in
            let said = "Waiting for a free agent slot, 1 in line\u{2026} \(second) s"
            return [ChatEvent.waiting(RunWait(reason: .other, position: 1, elapsedMS: second * 1_000, said: said))]
        }
        let store = InMemoryStore()
        let hub = FakeChatsHub(reply: waits)
        hub.runs.with {
            $0.ending = .failed
            $0.error = RunError(code: "agent_busy", message: busy)
        }
        let (model, config) = try await Self.opened(hub, store: store)
        model.sendToHubChat(question)
        try await until("the refusal") { model.openedHubChat?.unsent != nil }
        XCTAssertEqual(
            model.openedHubChat?.notice,
            "home did not take this message. \(busy). "
                + "The serving machine is busy or still starting; try again in a moment.")
        XCTAssertEqual(model.hubReplies.count, 0)
        XCTAssertFalse(model.openHubChatIsWriting)
        XCTAssertEqual(try store.loadHubRuns(forProvider: config.id), [], "the run was kept to read on")
        XCTAssertEqual(hub.with(\.opens), [12], "rows were read for a turn that saved none")
        XCTAssertEqual(model.takeUnsentHubDraft()?.text, question, "the text was not given back")

        hub.runs.with {
            $0.frames = FakeChatsHub.reply
            $0.ending = .completed
            $0.error = nil
        }
        let asked = question
        hub.with { $0.chats[12] = FakeChatsHub.saved(asked, "Pin the version.") }
        model.sendToHubChat(question)
        try await until("the reply's end") {
            model.hubReplies.isEmpty && Self.shown(model).last == "Pin the version."
        }
        XCTAssertNil(model.openedHubChat?.notice)
        XCTAssertNil(model.openedHubChat?.unsent)
        XCTAssertEqual(Set(hub.with { $0.turns.map(\.runID) }).count, 2, "the next send started no run of its own")
    }

    /// While the Mac writes a reply the phone sent for, a second send is
    /// refused here, in the words the Mac would use.
    func testASecondSendWhileTheMacWritesIsRefusedHere() async throws {
        let hub = FakeChatsHub()
        hub.runs.with { $0.holdAt = 1 }
        let (model, _) = try await Self.opened(hub)
        model.sendToHubChat(question)
        try await until("the first frame") { model.openHubReply?.tools.isEmpty == false }
        XCTAssertNil(model.sendToHubChat("And again?"))
        XCTAssertEqual(model.openedHubChat?.notice, "A reply is already being written on home.")
        XCTAssertEqual(model.openedHubChat?.unsent?.text, "And again?", "the text was not given back")
        XCTAssertEqual(hub.with(\.turns).count, 1)
        hub.runs.release()
    }

    /// A run that fails says so, with the Mac's sentence, and the rows the
    /// Mac saved are read in its place.
    func testAFailedRunSaysSoAndTheRowsAreReadAgain() async throws {
        let hub = FakeChatsHub()
        hub.runs.with { state in
            state.ending = .failed
            state.error = RunError(code: "upstream_error", message: "the model stopped answering")
        }
        let (model, _) = try await Self.opened(hub)
        model.sendToHubChat(question)
        try await until("the rows") { model.hubReplies.isEmpty }
        XCTAssertEqual(model.openedHubChat?.notice, "The reply stopped on home: the model stopped answering")
        XCTAssertEqual(hub.with(\.opens), [12, 12])
    }

    /// A run that ends while the model writes a call, here cut off and with
    /// the Mac's rows not read in its place, leaves the reply on screen with
    /// the lines of the calls it made and none for the call never written.
    func testARunThatEndsWhileACallIsWrittenLeavesNoWritingLine() async throws {
        let hub = FakeChatsHub(reply: [
            [.tool("Read File: Cargo.lock")], [.tool("Writing Generate Image\u{2026} 512 tokens", writing: true)],
            [.error(.stream(code: nil, message: "cut"))],
        ])
        hub.runs.with { state in
            state.ending = .failed
            state.error = RunError(code: "turn_too_long", message: "cut")
        }
        let (model, _) = try await Self.opened(hub)
        hub.with { $0.openFailure = .refused(.transport("gone")) }
        model.sendToHubChat("draw a fox")
        try await until("the end") {
            model.openHubReply?.ended == true && hub.with(\.opens).count >= 2 && model.hubReading == nil
        }
        let reply = try XCTUnwrap(model.openHubReply, "the ended reply was dropped")
        XCTAssertEqual(reply.tools, ["Read File: Cargo.lock"])
    }

    /// A gglib that does not know turns takes one as a chat run, which would
    /// fail on its way to the model: the run is stopped, the Mac is said to
    /// be one without turns, and the text is given back.
    func testAMacThatStartsAChatRunForATurnIsOneWithoutTurns() async throws {
        let store = InMemoryStore()
        let hub = FakeChatsHub()
        hub.with { $0.turnKind = .chat }
        let (model, config) = try await Self.opened(hub, store: store)
        await model.sendToHubChat(question)?.value
        XCTAssertEqual(model.openedHubChat?.notice, "home cannot carry its chats on from this phone yet.")
        XCTAssertEqual(model.openedHubChat?.unsent?.text, question)
        XCTAssertEqual(model.hubReplies.count, 0)
        let runID = try XCTUnwrap(hub.with(\.turns).first?.runID)
        try await until("the cancel") { hub.runs.with(\.cancels) == [runID] }
        XCTAssertEqual(hub.runs.with(\.reads).count, 0)
        XCTAssertEqual(try store.loadHubRuns(forProvider: config.id), [])
    }

    /// A send to a Mac out of reach goes nowhere: the view says so, and the
    /// text comes back.
    func testASendToAMacOutOfReachGivesTheTextBack() async throws {
        let hub = FakeChatsHub()
        let (model, config) = try await Self.opened(hub)
        await model.disconnectPipe(for: config.id, leaving: .closed)
        XCTAssertNil(model.sendToHubChat(question))
        XCTAssertEqual(model.openedHubChat?.notice, "home is unreachable.")
        XCTAssertEqual(model.openedHubChat?.unsent?.text, question)
        XCTAssertEqual(hub.with(\.turns).count, 0)
    }

    /// Text a refusal gave back is not given back again once a send goes.
    func testAnAcceptedSendClearsTheTextGivenBack() async throws {
        let hub = FakeChatsHub()
        let (model, _) = try await Self.opened(hub)
        hub.with { $0.turnFailure = .noModel }
        await model.sendToHubChat(question)?.value
        XCTAssertEqual(model.openedHubChat?.unsent?.text, question)
        hub.with { $0.turnFailure = nil }
        model.sendToHubChat(question)
        XCTAssertNil(model.openedHubChat?.unsent)
        XCTAssertNil(model.openedHubChat?.notice)
    }
}
