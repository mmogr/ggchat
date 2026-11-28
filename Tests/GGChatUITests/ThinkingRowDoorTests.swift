import XCTest

@testable import GGChatCore
@testable import GGChatUI

/// The thinking row on both doors, a chat kept here and one of the Mac's
/// own chats: each run's reader hands gglib's line to the reply's one live
/// list, and the reply's end, however it ends, leaves no row still
/// counting. Where no line comes, on the chat route or from a gglib that
/// sends none, the row says the plain word and the time.
@MainActor
final class ThinkingRowDoorTests: XCTestCase {
    private typealias Runs = AppModelRunTests
    private static let line = "Let me check the cache key."
    private static let frames: [[ChatEvent]] = [[.reasoning("Let me")], [.reasoning(" check.")], [.delta("Done.")]]
    private static let live = "0 thinking \(line) | running | -"
    private static let plain = "0 thinking Thinking | running | -"
    private static let settled = "0 thinking Thought | done | 0s"
    /// The clock of the model `AppModelRunTests.makeModel` makes.
    private static let now = Date(timeIntervalSince1970: 1_700_000_000)

    private func shown(_ rows: [LiveRow]?) -> [String] {
        ThinkingRowTests.shown(rows ?? [])
    }

    /// A chat kept here: its run's line is shown on its row, timed by the
    /// model's clock, the cursor stays at the frame before it, and the
    /// run's end settles the row with its line gone.
    func testAKeptRunsLineIsShownOnItsRowAndMovesNoCursor() async throws {
        let hub = FakeRunHub(frames: Self.frames)
        hub.with {
            $0.holdAt = 2
            $0.lines = [2: Self.line]
        }
        let (model, _) = try await Runs.makeModel(behind: hub)
        let task = try XCTUnwrap(model.send("why?"))
        let live = try XCTUnwrap(model.liveReply)
        try await Runs.until("the line") { self.shown(live.rows) == [Self.live] }
        XCTAssertEqual(live.cursor, 2, "the line moved the cursor")
        XCTAssertEqual(live.rows.first?.began, Self.now)
        hub.release()
        await task.value
        XCTAssertEqual(shown(live.rows), [Self.settled])
        XCTAssertNil(model.liveReply)
    }

    /// One of the Mac's chats: the same, through its own reader.
    func testAMacsReplyShowsTheLineOnItsRowAndMovesNoCursor() async throws {
        let hub = FakeChatsHub(reply: Self.frames)
        hub.runs.with {
            $0.holdAt = 2
            $0.lines = [2: Self.line]
        }
        let (model, _) = try await HubChatContinueTests.opened(hub)
        model.sendToHubChat("why?")
        try await Runs.until("the line") { self.shown(model.openHubReply?.rows) == [Self.live] }
        let reply = try XCTUnwrap(model.openHubReply)
        XCTAssertEqual(reply.cursor, 2, "the line moved the cursor")
        XCTAssertEqual(reply.rows.first?.began, Self.now)
        hub.runs.release()
        try await Runs.until("the end") { reply.ended }
        XCTAssertEqual(shown(reply.rows), [Self.settled])
    }

    /// A gglib that never sends the line: the row says the plain word while
    /// it runs, on both doors, and settles on the answer text.
    func testARunThatSendsNoLineShowsThePlainWordOnBothDoors() async throws {
        let kept = FakeRunHub(frames: Self.frames)
        kept.with { $0.holdAt = 2 }
        let (model, _) = try await Runs.makeModel(behind: kept)
        let task = try XCTUnwrap(model.send("why?"))
        let live = try XCTUnwrap(model.liveReply)
        try await Runs.until("the row") { live.cursor == 2 }
        XCTAssertEqual(shown(live.rows), [Self.plain])
        kept.release()
        await task.value
        XCTAssertEqual(shown(live.rows), [Self.settled])

        let hub = FakeChatsHub(reply: Self.frames)
        hub.runs.with { $0.holdAt = 2 }
        let (mac, _) = try await HubChatContinueTests.opened(hub)
        mac.sendToHubChat("why?")
        try await Runs.until("the row") { mac.openHubReply?.cursor == 2 }
        XCTAssertEqual(shown(mac.openHubReply?.rows), [Self.plain])
    }

    /// The chat route, as this iPhone's engine and a server that is not
    /// gglib answer: the row says the plain word and the time, and settles
    /// on the first answer text. No line ever comes.
    func testTheChatRouteShowsThePlainWordAndTheTime() async throws {
        let server = HeldChat()
        let registry = LoopbackProviderRegistry()
        let url = try XCTUnwrap(URL(string: "http://thinking.chat-route.test/v1"))
        registry.register(server, at: url)
        let model = AppModel(
            store: InMemoryStore(), secrets: InMemorySecrets(), log: NoopLogSink(), registry: registry,
            now: { Self.now })
        try model.addProvider(
            ProviderConfig(name: "server", kind: .openAICompatible(baseURL: url), defaultModel: "mock-27b"),
            credentials: [:])
        model.newConversation()
        let task = try XCTUnwrap(model.send("why?"))
        let live = try XCTUnwrap(model.liveReply)
        server.events.continuation.yield(.reasoning("Hmm."))
        try await Runs.until("the row") { self.shown(live.rows) == [Self.plain] }
        XCTAssertEqual(live.rows.first?.began, Self.now)
        server.events.continuation.yield(.reasoning(" Yes."))
        server.events.continuation.yield(.delta("Hi."))
        try await Runs.until("the row to settle") { self.shown(live.rows) == [Self.settled] }
        server.events.continuation.yield(.finished(reason: "stop", usage: nil))
        server.events.continuation.finish()
        await task.value
        XCTAssertEqual(shown(live.rows), [Self.settled])
    }

    /// A reply stopped or dropped mid-thinking leaves no row still counting:
    /// a chat kept here stopped, and dropped, and a Mac's reply stopped.
    func testAReplyStoppedOrDroppedMidThinkingLeavesNoRowCounting() async throws {
        let stopped = FakeRunHub(frames: [[.reasoning("Let me")]])
        stopped.with {
            $0.holdAt = 1
            $0.lines = [1: Self.line]
        }
        let (model, _) = try await Runs.makeModel(behind: stopped)
        let task = try XCTUnwrap(model.send("why?"))
        let live = try XCTUnwrap(model.liveReply)
        try await Runs.until("the line") { self.shown(live.rows) == [Self.live] }
        model.stop()
        await task.value
        XCTAssertEqual(shown(live.rows), [Self.settled], "a stopped reply's row still counts")

        let dropped = FakeRunHub(frames: Self.frames)
        dropped.with {
            $0.dropAt = 1
            $0.lines = [1: Self.line]
        }
        let (other, _) = try await Runs.makeModel(behind: dropped)
        let readOnce = try XCTUnwrap(other.send("why?"))
        let cut = try XCTUnwrap(other.liveReply)
        await readOnce.value
        XCTAssertEqual(cut.content, "", "the dropped reply read its answer text, which settles the row itself")
        XCTAssertEqual(shown(cut.rows), [Self.settled], "a dropped reply's row still counts")

        let hub = FakeChatsHub(reply: [[.reasoning("Let me")]])
        hub.runs.with {
            $0.holdAt = 1
            $0.lines = [1: Self.line]
        }
        let (mac, _) = try await HubChatContinueTests.opened(hub)
        mac.sendToHubChat("why?")
        try await Runs.until("the line") { self.shown(mac.openHubReply?.rows) == [Self.live] }
        let reply = try XCTUnwrap(mac.openHubReply)
        mac.stopHubReply()
        try await Runs.until("the end") { reply.ended }
        XCTAssertEqual(shown(reply.rows), [Self.settled], "a stopped Mac's reply's row still counts")
    }

    /// The first value of `type` under a view, depth first.
    private func find<T>(_ type: T.Type, in value: Any, depth: Int = 0) -> T? {
        if let found = value as? T { return found }
        guard depth < 40 else { return nil }
        for child in Mirror(reflecting: value).children {
            if let found = find(type, in: child.value, depth: depth + 1) { return found }
        }
        return nil
    }

    /// The Thinking disclosure, with the whole of the thinking, stays where
    /// it was on both doors, above the list that holds the thinking row.
    func testTheThinkingDisclosureStaysAboveTheRow() async throws {
        let (model, _) = try await Runs.makeModel(behind: FakeRunHub(frames: []))
        let kept = LiveReply(conversationID: UUID(), continuingMessageID: nil)
        let turn = HubLiveReply(providerID: UUID(), chatID: 12, runID: "r", question: nil)
        for event in [ChatEvent.reasoning("Let me"), .reasoning(" check.")] {
            model.apply(event, to: kept)
            turn.apply(event, at: Self.now)
        }
        kept.liveRows.say(Self.line)
        turn.liveRows.say(Self.line)
        let keptView = LiveReplyRow(live: kept).body
        let turnView = HubLiveReplyRows(reply: turn, rows: .read([])).body
        XCTAssertEqual(find(ReasoningRow.self, in: keptView)?.text, "Let me check.")
        XCTAssertEqual(find(ReasoningRow.self, in: turnView)?.text, "Let me check.")
        XCTAssertEqual(find(LiveRowsView.self, in: keptView)?.rows.map(\.text), [Self.line])
        XCTAssertEqual(find(LiveRowsView.self, in: turnView)?.rows.map(\.text), [Self.line])
    }

    /// Nothing of the line is kept: the message the reply ends as holds the
    /// text and the thinking as they came and no line, nothing of the reply
    /// is left to draw a row, and the plain chat this phone sent stays a
    /// plain chat run.
    func testNothingOfTheLineIsKeptAndAPlainChatStaysAPlainRun() async throws {
        let hub = FakeRunHub(frames: Self.frames)
        hub.with { $0.lines = [1: "A line only gglib sent."] }
        let (model, _) = try await Runs.makeModel(behind: hub)
        try await XCTUnwrap(model.send("why?")).value
        let message = try Runs.last(model)
        XCTAssertEqual(message.content, "Done.")
        XCTAssertEqual(message.reasoning, "Let me check.")
        XCTAssertNil(model.liveReply, "a finished reply is still drawn live")
        XCTAssertEqual(hub.with { $0.starts.map(\.request.runsAgentLoop) }, [false])
        XCTAssertEqual(hub.with(\.readFrames), [.openai])
    }
}

/// The chat route of a server that is not gglib, held open: what a test
/// yields is what the reply reads.
private final class HeldChat: Provider {
    let events = AsyncStream.makeStream(of: ChatEvent.self)

    func models() async throws -> [ModelInfo] {
        MockProvider.sampleModels
    }

    func stream(_ request: ChatRequest) -> AsyncStream<ChatEvent> {
        events.stream
    }
}
