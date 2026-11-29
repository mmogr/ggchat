import GGChatCore
import XCTest

@testable import GGChatUI

/// A press of "Wrap up thinking" through the app model, on every run the app
/// reads: a chat kept here, plain or with the Mac's tools, and a turn on one
/// of the Mac's chats. It is the run's wrap-up and never its cancel, sent in
/// a task of its own, and neither its answer nor its failure changes
/// anything on screen: the stream alone says when the press is offered.
@MainActor
final class WrapUpPressTests: XCTestCase {
    private typealias Runs = AppModelRunTests
    static let frames: [[ChatEvent]] = [[.reasoning("Let me")], [.reasoning(" check.")], [.delta("Done.")]]

    /// A chat kept here whose run can be wrapped up, its reply thinking and
    /// held there.
    @MainActor
    struct Thinking {
        let model: AppModel
        let hub: FakeRunHub
        let live: LiveReply
        let reading: Task<Void, Never>
        var runID: String { live.runID ?? "" }
        var conversationID: UUID { live.conversationID }
    }

    static func thinking(_ hub: FakeRunHub, log: any LogSink = NoopLogSink()) async throws -> Thinking {
        hub.with { state in
            state.canWrapUp = true
            state.holdAt = 1
        }
        let (model, _) = try await Runs.makeModel(behind: hub, log: log)
        let reading = try XCTUnwrap(model.send("why?"))
        let live = try XCTUnwrap(model.liveReply)
        try await Runs.until("the thinking") { live.offersWrapUp }
        return Thinking(model: model, hub: hub, live: live, reading: reading)
    }

    /// One of the Mac's chats whose turn's run can be wrapped up, its reply
    /// thinking and held there.
    static func macThinking(
        _ hub: FakeChatsHub, log: any LogSink = NoopLogSink()
    ) async throws -> (AppModel, HubLiveReply) {
        hub.with { $0.turnCanWrapUp = true }
        hub.runs.with { $0.holdAt = 1 }
        let (model, _) = try await HubChatContinueTests.opened(hub, log: log)
        model.sendToHubChat("why?")
        try await Runs.until("the thinking") { model.openHubReply?.offersWrapUp == true }
        return (model, try XCTUnwrap(model.openHubReply))
    }

    /// A plain chat run kept here: the press is the run's wrap-up and no
    /// cancel, and the reading goes on to the reply's end.
    func testAPressOnAPlainRunKeptHereIsItsWrapUpAndNoCancel() async throws {
        let run = try await Self.thinking(FakeRunHub(frames: Self.frames))
        await run.model.wrapUpThinking(in: run.conversationID)?.value
        XCTAssertEqual(run.hub.with(\.wrapUps), [run.runID])
        XCTAssertEqual(run.hub.with(\.cancels), [])
        XCTAssertEqual(run.hub.with { $0.starts.map(\.request.runsAgentLoop) }, [false])
        XCTAssertTrue(run.model.liveReply === run.live, "the press put the reading down")
        run.hub.release()
        await run.reading.value
        XCTAssertEqual(try Runs.last(run.model).content, "Done.")
        XCTAssertEqual(run.hub.with(\.cancels), [])
    }

    /// A chat kept here whose run carries the Mac's tools: the same route.
    func testAPressOnARunWithTheMacsToolsIsTheSameRoute() async throws {
        let hub = FakeRunHub(frames: Self.frames)
        hub.with { state in
            state.canWrapUp = true
            state.holdAt = 1
        }
        let (model, _) = try await DrawingRunTests.makeModel(behind: hub, drawing: .offersTavily)
        model.setServer(3, picked: true, for: try XCTUnwrap(model.selectedConversationID))
        XCTAssertTrue(model.send("why?", images: []))
        try await Runs.until("the thinking") { model.liveReply?.offersWrapUp == true }
        let live = try XCTUnwrap(model.liveReply)
        await model.wrapUpThinking(in: live.conversationID)?.value
        XCTAssertEqual(hub.with { $0.starts.map(\.request.toolServers) }, [[3]])
        XCTAssertEqual(hub.with(\.readFrames), [.agent])
        XCTAssertEqual(hub.with(\.wrapUps), [try XCTUnwrap(live.runID)])
        XCTAssertEqual(hub.with(\.cancels), [])
    }

    /// A turn on one of the Mac's chats: the same route, and no cancel.
    func testAPressOnAMacsTurnIsTheSameRouteAndNoCancel() async throws {
        let hub = FakeChatsHub(reply: Self.frames)
        let (model, reply) = try await Self.macThinking(hub)
        await model.wrapUpThinking(of: reply)?.value
        XCTAssertEqual(hub.runs.with(\.wrapUps), [reply.runID])
        XCTAssertEqual(hub.runs.with(\.cancels), [])
        XCTAssertEqual(hub.with(\.cancelsAsked), 0)
        hub.runs.release()
        try await Runs.until("the end") { reply.ended }
        XCTAssertEqual(reply.content, "Done.", "the press put the reading down")
        XCTAssertEqual(hub.runs.with(\.cancels), [])
    }

    /// Stop still cancels, on both doors, and sends no press, whether or not
    /// one was made before it.
    func testStopStillCancelsAndSendsNoPress() async throws {
        for pressed in [false, true] {
            let run = try await Self.thinking(FakeRunHub(frames: Self.frames))
            if pressed { await run.model.wrapUpThinking(in: run.conversationID)?.value }
            run.model.stop(run.conversationID)
            await run.reading.value
            XCTAssertEqual(run.hub.with(\.cancels), [run.runID])
            XCTAssertEqual(run.hub.with(\.wrapUps), pressed ? [run.runID] : [])

            let hub = FakeChatsHub(reply: Self.frames)
            let (model, reply) = try await Self.macThinking(hub)
            if pressed { await model.wrapUpThinking(of: reply)?.value }
            model.stopHubReply()
            try await Runs.until("the end") { reply.ended }
            XCTAssertEqual(hub.runs.with(\.cancels), [reply.runID])
            XCTAssertEqual(hub.runs.with(\.wrapUps), pressed ? [reply.runID] : [])
        }
    }

    /// What the screen holds of a reply kept here and its conversation.
    private func screen(_ run: Thinking) -> [String] {
        let live = run.live
        return ThinkingRowTests.shown(live.rows) + [
            live.content, live.reasoning, "\(live.offersWrapUp)", "\(live.error.map { "\($0)" } ?? "-")",
            run.model.lastError ?? "-", "\(run.model.selectedConversation?.messages.count ?? -1)",
            "\(run.model.liveReply === live)",
        ]
    }

    /// The answer to a press changes nothing on screen: no row, no button,
    /// no text and no error, the press offered as before. Twice in one
    /// stretch is two presses, and still nothing changes.
    func testTheAnswerToAPressChangesNothingOnScreen() async throws {
        let run = try await Self.thinking(FakeRunHub(frames: Self.frames))
        let before = screen(run)
        XCTAssertEqual(before.prefix(1), ["0 thinking Thinking | running | -"])
        await run.model.wrapUpThinking(in: run.conversationID)?.value
        XCTAssertEqual(screen(run), before)
        await run.model.wrapUpThinking(in: run.conversationID)?.value
        XCTAssertEqual(screen(run), before)
        XCTAssertEqual(run.hub.with(\.wrapUps), [run.runID, run.runID])

        let hub = FakeChatsHub(reply: Self.frames)
        let (model, reply) = try await Self.macThinking(hub)
        let shown = { [ThinkingRowTests.shown(reply.rows), [reply.content, "\(reply.offersWrapUp)"]] }
        let macBefore = shown()
        await model.wrapUpThinking(of: reply)?.value
        XCTAssertEqual(shown(), macBefore)
        XCTAssertNil(model.openedHubChat?.notice)
        XCTAssertTrue(reply.offersWrapUp)
    }

    /// A press refused, or one that never reaches the hub, shows nothing,
    /// is logged by its code alone with nothing the run named, and the
    /// reply goes on being read to its end.
    func testAFailedPressShowsNothingIsLoggedByItsCodeAndTheReplyGoesOn() async throws {
        let failures: [(ProviderError, String)] = [
            (.server(status: 404, code: RunCode.notFound, message: "no run"), RunCode.notFound),
            (.server(status: 409, code: "cannot_wrap_up", message: "no"), "cannot_wrap_up"),
            (.transport("the connection dropped"), "no code"),
        ]
        for (failure, code) in failures {
            let log = CapturingLogSink()
            let hub = FakeRunHub(frames: Self.frames)
            hub.with { $0.wrapUpFailure = failure }
            let run = try await Self.thinking(hub, log: log)
            let before = screen(run)
            await run.model.wrapUpThinking(in: run.conversationID)?.value
            XCTAssertEqual(screen(run), before, code)
            let said = log.lines.filter { $0.contains("wrapped up") }
            XCTAssertEqual(said, ["[info] a run's thinking could not be wrapped up: \(code)"], code)
            XCTAssertFalse(log.lines.contains { $0.contains(run.runID) }, "a run's id in a log line")
            run.hub.release()
            await run.reading.value
            XCTAssertEqual(try Runs.last(run.model).content, "Done.", code)
            XCTAssertEqual(run.hub.with(\.cancels), [], code)
        }
    }

    /// The same on one of the Mac's chats: a press the Mac refused shows
    /// nothing, is logged by its code alone, and the reply is read to its end.
    func testAMacsFailedPressShowsNothingAndIsLoggedByItsCode() async throws {
        let log = CapturingLogSink()
        let hub = FakeChatsHub(reply: Self.frames)
        hub.runs.with { $0.wrapUpFailure = .server(status: 409, code: "cannot_wrap_up", message: "no") }
        let (model, reply) = try await Self.macThinking(hub, log: log)
        let shown = { [ThinkingRowTests.shown(reply.rows), [reply.content, "\(reply.offersWrapUp)"]] }
        let before = shown()
        await model.wrapUpThinking(of: reply)?.value
        XCTAssertEqual(shown(), before)
        XCTAssertNil(model.openedHubChat?.notice)
        XCTAssertEqual(
            log.lines.filter { $0.contains("wrapped up") },
            ["[info] a turn's thinking could not be wrapped up: cannot_wrap_up"])
        XCTAssertFalse(log.lines.contains { $0.contains(reply.runID) }, "a run's id in a log line")
        hub.runs.release()
        try await Runs.until("the end") { reply.ended }
        XCTAssertEqual(reply.content, "Done.")
        XCTAssertEqual(hub.runs.with(\.cancels), [])
    }

    /// A press is sent in a task of its own: the reply's reading put down
    /// while the press is on its way does not call it off.
    func testPuttingTheReadingDownDoesNotCallAPressOff() async throws {
        let hub = FakeRunHub(frames: Self.frames)
        hub.with { $0.holdsWrapUps = true }
        let run = try await Self.thinking(hub)
        let press = try XCTUnwrap(run.model.wrapUpThinking(in: run.conversationID))
        try await Runs.until("the press") { hub.with(\.wrapUps).count == 1 }
        run.model.stop(run.conversationID)
        try await Runs.until("the reply put down") { run.model.liveReply == nil && hub.with(\.cancels).count == 1 }
        hub.with { $0.holdsWrapUps = false }
        await run.reading.value
        await press.value
        XCTAssertEqual(hub.with(\.wrapUpsCalledOff), 0, "putting the reading down called the press off")
        XCTAssertEqual(hub.with(\.cancels), [run.runID])
    }
}
