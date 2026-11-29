import GGChatCore
import XCTest

@testable import GGChatUI

/// Where a reply stops offering "Wrap up thinking", and where it never
/// does. Its end withdraws it, however the reply ended, on both doors. One
/// of the Mac's chats whose reading has dropped keeps its thinking row
/// running, and the press with it. A run whose info leaves `can_wrap_up`
/// out, as a gglib from before the press does, never offers it, and nor
/// does a reply whose reading was put down.
@MainActor
final class WrapUpEndsTests: XCTestCase {
    private typealias Runs = AppModelRunTests
    private typealias Press = WrapUpPressTests

    /// Ends every read `hub` holds open with `event`.
    private func end(_ hub: FakeRunHub, with event: RunEvent) {
        for (_, continuation) in hub.with(\.held) {
            continuation.yield(event)
            continuation.finish()
        }
    }

    /// A reply kept here stops offering it at its end: completed, failed,
    /// stopped, and given up when the hub no longer has the run.
    func testAKeptReplysEndWithdrawsItHoweverItEnded() async throws {
        let ends: [(String, (Press.Thinking) -> Void)] = [
            ("completed", { $0.hub.release() }),
            (
                "failed",
                { run in
                    run.hub.with { state in
                        state.ending = .failed
                        state.error = RunError(code: "model_unavailable", message: "gone")
                    }
                    run.hub.release()
                }
            ),
            ("stopped", { $0.model.stop($0.conversationID) }),
            ("given up", { self.end($0.hub, with: .notFound) }),
        ]
        for (how, ending) in ends {
            let run = try await Press.thinking(FakeRunHub(frames: Press.frames))
            ending(run)
            await run.reading.value
            XCTAssertNil(run.model.liveReply, how)
            XCTAssertFalse(run.live.offersWrapUp, "a \(how) reply still offers it")
            XCTAssertNil(run.model.wrapUpThinking(in: run.conversationID), how)
            XCTAssertEqual(run.hub.with(\.wrapUps), [], how)
        }
    }

    /// One of the Mac's chats stops offering it at its run's end: completed,
    /// failed, stopped, and a run the Mac no longer has.
    func testAMacsReplysEndWithdrawsItHoweverItEnded() async throws {
        let ends: [(String, (AppModel, FakeChatsHub) -> Void)] = [
            ("completed", { $1.runs.release() }),
            (
                "failed",
                { _, hub in
                    hub.runs.with { state in
                        state.ending = .failed
                        state.error = RunError(code: "model_unavailable", message: "gone")
                    }
                    hub.runs.release()
                }
            ),
            ("stopped", { model, _ in model.stopHubReply() }),
            ("not found", { self.end($1.runs, with: .notFound) }),
        ]
        for (how, ending) in ends {
            let hub = FakeChatsHub(reply: Press.frames)
            let (model, reply) = try await Press.macThinking(hub)
            ending(model, hub)
            try await Runs.until("the end, \(how)") { reply.ended }
            XCTAssertFalse(reply.offersWrapUp, "a \(how) reply still offers it")
            XCTAssertNil(model.wrapUpThinking(of: reply), how)
            XCTAssertEqual(hub.runs.with(\.wrapUps), [], how)
        }
    }

    /// One of the Mac's chats whose reading has dropped keeps its thinking
    /// row running, and the press stays with it: sent while the Mac can be
    /// reached, and otherwise not sent, with nothing shown either way.
    func testAMacsReplyWhoseReadingDroppedKeepsThePressWithItsRow() async throws {
        let hub = FakeChatsHub(reply: Press.frames)
        let (model, reply) = try await Press.macThinking(hub)
        let config = try XCTUnwrap(model.providers.first { $0.id == reply.providerID })
        hub.runs.with { $0.readAnswer = .dropped(.transport("the connection dropped")) }
        end(hub.runs, with: .dropped(.transport("the connection dropped")))
        try await Runs.until("the drop") { reply.reading == nil && hub.runs.with(\.reads).count == 2 }
        XCTAssertEqual(ThinkingRowTests.shown(reply.rows), ["0 thinking Thinking | running | -"])
        XCTAssertTrue(reply.offersWrapUp)
        let view = HubLiveReplyRows(reply: reply, rows: .read([])).body
        XCTAssertNotNil(WrapUpButtonTests.find(LiveRowsView.self, in: view)?.wrapUp)

        await model.wrapUpThinking(of: reply)?.value
        XCTAssertEqual(hub.runs.with(\.wrapUps), [reply.runID])
        await model.disconnectPipe(for: config.id, leaving: .closed)
        XCTAssertNil(model.wrapUpThinking(of: reply))
        XCTAssertEqual(hub.runs.with(\.wrapUps), [reply.runID], "a press was sent to a Mac out of reach")
        XCTAssertTrue(reply.offersWrapUp, "the button left its row")
        XCTAssertNil(model.openedHubChat?.notice)
    }

    /// A run whose info leaves `can_wrap_up` out, as a gglib from before
    /// the press does, never offers it, on either door, though its thinking
    /// row runs.
    func testARunWhoseInfoLeavesTheKeyOutNeverOffersIt() async throws {
        let hub = FakeRunHub(frames: Press.frames)
        hub.with { $0.holdAt = 1 }
        let (model, _) = try await Runs.makeModel(behind: hub)
        model.send("why?")
        let live = try XCTUnwrap(model.liveReply)
        try await Runs.until("the thinking") { live.rows.first?.state == .running }
        XCTAssertFalse(live.offersWrapUp)
        XCTAssertNil(model.wrapUpThinking(in: live.conversationID))

        let chats = FakeChatsHub(reply: Press.frames)
        chats.runs.with { $0.holdAt = 1 }
        let (mac, _) = try await HubChatContinueTests.opened(chats)
        mac.sendToHubChat("why?")
        try await Runs.until("the Mac's thinking") { mac.openHubReply?.rows.first?.state == .running }
        let reply = try XCTUnwrap(mac.openHubReply)
        XCTAssertFalse(reply.offersWrapUp)
        XCTAssertNil(mac.wrapUpThinking(of: reply))
        XCTAssertEqual(hub.with(\.wrapUps) + chats.runs.with(\.wrapUps), [])
    }

    /// A reply kept here whose reading was put down, a drop it could not
    /// read on from, is no live reply: it offers nothing, and nothing is
    /// sent, though its message still knows its run can be wrapped up.
    func testAReplyWhoseReadingWasPutDownOffersNothing() async throws {
        let run = try await Press.thinking(FakeRunHub(frames: Press.frames))
        run.hub.with { $0.readAnswer = .dropped(.transport("the connection dropped")) }
        end(run.hub, with: .dropped(.transport("the connection dropped")))
        await run.reading.value
        try await Runs.until("the read-on that got nothing") {
            run.model.liveReply == nil && run.hub.with(\.reads).count == 2
        }
        XCTAssertTrue(try Runs.last(run.model).isBeingWritten)
        XCTAssertTrue(try Runs.last(run.model).runCanWrapUp)
        XCTAssertFalse(run.live.offersWrapUp)
        XCTAssertNil(run.model.wrapUpThinking(in: run.conversationID))
        XCTAssertEqual(run.hub.with(\.wrapUps), [])
    }
}
