import GGChatCore
import XCTest

@testable import GGChatUI

/// "Wrap up thinking" is offered only where it can work: a run whose info
/// says `can_wrap_up`. A reply from this iPhone's engine and one read from
/// the chat route, from a server that is not gglib or a gglib that does
/// not serve runs, is no run, and offers it never, whatever it streams. A
/// gglib's feature words are not read for it: the run's info alone says.
@MainActor
final class WrapUpNotOfferedTests: XCTestCase {
    private typealias Runs = AppModelRunTests
    private static let now = Date(timeIntervalSince1970: 1_700_000_000)

    /// A model with a conversation open on `server`, at an address.
    private func model(on server: any Provider) throws -> (AppModel, ProviderConfig) {
        let registry = LoopbackProviderRegistry()
        let url = try XCTUnwrap(URL(string: "http://wrap-up.chat-route.test/v1"))
        registry.register(server, at: url)
        let model = AppModel(
            store: InMemoryStore(), secrets: InMemorySecrets(), log: NoopLogSink(), registry: registry,
            now: { Self.now })
        let config = ProviderConfig(name: "server", kind: .openAICompatible(baseURL: url), defaultModel: "mock-27b")
        try model.addProvider(config, credentials: [:])
        model.newConversation()
        return (model, config)
    }

    /// A reply read from the chat route, from a server that is not gglib
    /// and from a gglib that does not serve runs: its thinking row runs and
    /// it offers nothing, its view hands its rows no press, and nothing is
    /// sent.
    func testAReplyFromTheChatRouteNeverOffersIt() async throws {
        for serves in [nil, GGLibServer.serving("0.35.0", [.chats, .drawing, .status])] {
            let server = HeldChatRoute()
            let (model, config) = try model(on: server)
            if let serves { model.gglibAnswers[config.id] = .server(serves) }
            let task = try XCTUnwrap(model.send("why?"))
            let live = try XCTUnwrap(model.liveReply)
            server.events.continuation.yield(.reasoning("Hmm."))
            try await Runs.until("the thinking") { live.rows.first?.state == .running }
            XCTAssertNil(live.runID, "the chat route was taken for a run")
            XCTAssertFalse(live.offersWrapUp)
            XCTAssertNil(WrapUpButtonTests.find(LiveRowsView.self, in: LiveReplyRow(live: live).body)?.wrapUp)
            XCTAssertNil(model.wrapUpThinking(in: live.conversationID))
            server.events.continuation.yield(.finished(reason: "stop", usage: nil))
            server.events.continuation.finish()
            await task.value
        }
    }

    /// This iPhone's engine, and a gglib that does not serve runs, are never
    /// a run's hub, whatever the provider in front of them could do.
    func testThisIPhonesEngineAndAGglibWithoutRunsAreNeverARunsHub() throws {
        let model = AppModel(
            store: InMemoryStore(), secrets: InMemorySecrets(), log: NoopLogSink(),
            registry: LoopbackProviderRegistry(), now: { Self.now })
        let hub = FakeRunHub(frames: [])
        let engine = ProviderConfig(name: "This iPhone", kind: .onDevice)
        model.gglibAnswers[engine.id] = .server(.serving("0.35.0"))
        XCTAssertNil(model.runHub(hub, for: engine))
        let url = try XCTUnwrap(URL(string: "http://wrap-up.no-runs.test/v1"))
        let plain = ProviderConfig(name: "desk", kind: .openAICompatible(baseURL: url))
        model.gglibAnswers[plain.id] = .server(.serving("0.35.0", [.chats, .drawing, .status]))
        XCTAssertNil(model.runHub(hub, for: plain))
        model.gglibAnswers[plain.id] = .server(.serving("0.35.0"))
        XCTAssertNotNil(model.runHub(hub, for: plain), "the check above proves nothing")
    }

    /// A gglib that lists a feature word for the press is no different: the
    /// run's info alone says whether it is offered.
    func testAGglibsFeatureWordForThePressIsNotRead() async throws {
        let words = GGLibServer(version: "0.37.0", features: Set(GGLibFeature.allCases.map(\.rawValue) + ["wrap_up"]))
        for (features, canWrapUp) in [(words, true), (words, false), (GGLibServer.serving("0.37.0"), true)] {
            let hub = FakeRunHub(frames: WrapUpPressTests.frames)
            hub.with { state in
                state.gglib = features
                state.canWrapUp = canWrapUp
                state.holdAt = 1
            }
            let (model, _) = try await Runs.makeModel(behind: hub)
            model.send("why?")
            let live = try XCTUnwrap(model.liveReply)
            try await Runs.until("the thinking") { live.rows.first?.state == .running }
            XCTAssertEqual(live.offersWrapUp, canWrapUp, "\(features.features.sorted())")
            hub.release()
        }
    }
}

/// The chat route of a server, held open: what a test yields is what the
/// reply reads.
private final class HeldChatRoute: Provider {
    let events = AsyncStream.makeStream(of: ChatEvent.self)

    func models() async throws -> [ModelInfo] {
        MockProvider.sampleModels
    }

    func stream(_ request: ChatRequest) -> AsyncStream<ChatEvent> {
        events.stream
    }
}
