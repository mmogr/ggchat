import GGChatCore
import SwiftData
import XCTest

@testable import GGChatUI

/// Where a reply whose thinking was wrapped up says so, read from the views
/// it is built from: its reasoning row says "Thinking wrapped up" after its
/// own word, live from the moment the mark is read and when the
/// conversation is read again, and VoiceOver hears it. A reply that keeps no
/// reasoning says it on a line of its own. One of the Mac's chats shows the
/// mark from its stream while its reply is live, and writes none of it here.
@MainActor
final class WrapUpMarkViewTests: XCTestCase {
    private typealias Views = WrapUpButtonTests
    private static let stamp = Date(timeIntervalSince1970: 1_700_000_000)

    /// The words the Texts under `value` hold, in order.
    private static func words(in value: Any) -> [String] {
        Views.all(in: value).compactMap { value in
            guard String(describing: type(of: value)) == "Storage" else { return nil }
            return Mirror(reflecting: value).children.first { $0.label == "verbatim" }?.value as? String
        }
    }

    private func model() -> AppModel {
        AppModel(
            store: InMemoryStore(), secrets: InMemorySecrets(), log: NoopLogSink(),
            registry: LoopbackProviderRegistry(), now: { Self.stamp })
    }

    private func reply(marked: Bool, reasoning: String? = "Let me") -> Message {
        Message(
            role: .assistant, content: "Done.", reasoning: reasoning, createdAt: Self.stamp,
            thinkingWrappedUp: marked)
    }

    private func row(_ message: Message) -> Any {
        MessageRow(message: message, showsEnding: false, advice: nil, writingLine: nil).body
    }

    /// The reasoning row of a marked reply says gglib's words, exactly, on
    /// a conversation read again; an unmarked reply's row is as before.
    func testAMarkedReplysReasoningRowSaysSoWhenReadAgain() throws {
        let marked = try XCTUnwrap(Views.find(ReasoningRow.self, in: row(reply(marked: true))))
        XCTAssertTrue(marked.wrappedUp)
        XCTAssertTrue(Self.words(in: marked.body).contains("Thinking wrapped up"))
        let plain = try XCTUnwrap(Views.find(ReasoningRow.self, in: row(reply(marked: false))))
        XCTAssertFalse(plain.wrappedUp)
        XCTAssertFalse(Self.words(in: plain.body).contains("Thinking wrapped up"))
        XCTAssertEqual(GGLibWords.thinkingWrappedUp, "Thinking wrapped up")
    }

    /// VoiceOver hears the mark after the row's own words; an unmarked row
    /// is heard as before.
    func testVoiceOverHearsTheMarkOnTheRow() {
        XCTAssertEqual(
            ReasoningRow.spoken(isThinking: false, expanded: false, wrappedUp: true),
            "Reasoning, collapsed. Thinking wrapped up")
        XCTAssertEqual(
            ReasoningRow.spoken(isThinking: true, expanded: false, wrappedUp: true),
            "Thinking, in progress. Thinking wrapped up")
        XCTAssertEqual(ReasoningRow.spoken(isThinking: false, expanded: true, wrappedUp: false), "Reasoning, expanded")
        let heard = Self.words(in: ReasoningRow(text: "Let me", isThinking: false, wrappedUp: true).body)
        XCTAssertTrue(heard.contains("Reasoning, collapsed. Thinking wrapped up"), "\(heard)")
    }

    /// A marked reply that keeps no reasoning still says so, on a line of
    /// its own, read again and live; an unmarked one has no such line.
    func testAMarkedReplyWithNoReasoningSaysSoOnALineOfItsOwn() throws {
        let line = try XCTUnwrap(Views.find(ThinkingWrappedUpLine.self, in: row(reply(marked: true, reasoning: nil))))
        XCTAssertEqual(Self.words(in: line.body), ["Thinking wrapped up"])
        XCTAssertNil(Views.find(ReasoningRow.self, in: row(reply(marked: true, reasoning: nil))))
        XCTAssertNil(Views.find(ThinkingWrappedUpLine.self, in: row(reply(marked: false, reasoning: nil))))
        XCTAssertNil(Views.find(ThinkingWrappedUpLine.self, in: row(reply(marked: true))))

        let live = LiveReply(conversationID: UUID(), continuingMessageID: nil)
        model().apply(.thinkingWrappedUp, to: live)
        XCTAssertNotNil(Views.find(ThinkingWrappedUpLine.self, in: LiveReplyRow(live: live).body))
    }

    /// Live, on both doors, the reasoning row says so from the moment the
    /// mark is read.
    func testTheLiveReasoningRowSaysSoFromTheMark() throws {
        let model = model()
        let kept = LiveReply(conversationID: UUID(), continuingMessageID: nil)
        let turn = HubLiveReply(providerID: UUID(), chatID: 12, runID: "r", question: nil)
        func shown() -> [Bool?] {
            [
                Views.find(ReasoningRow.self, in: LiveReplyRow(live: kept).body)?.wrappedUp,
                Views.find(ReasoningRow.self, in: HubLiveReplyRows(reply: turn, rows: .read([])).body)?.wrappedUp,
            ]
        }
        for event in [ChatEvent.reasoning("Let me")] {
            model.apply(event, to: kept)
            turn.apply(event, at: Self.stamp)
        }
        XCTAssertEqual(shown(), [false, false])
        model.apply(.thinkingWrappedUp, to: kept)
        turn.apply(.thinkingWrappedUp, at: Self.stamp)
        XCTAssertEqual(shown(), [true, true])
        model.apply(.delta("Done."), to: kept)
        turn.apply(.delta("Done."), at: Self.stamp)
        XCTAssertEqual(shown(), [true, true])
    }

    /// One of the Mac's chats reads the mark from its stream into memory,
    /// and nothing of it, or of the reply, is written to this phone's store.
    func testAMacsLiveMarkIsShownAndNothingOfItIsStored() async throws {
        let store = SwiftDataStore(container: SwiftDataStore.inMemoryContainer())
        let hub = FakeChatsHub(reply: [[.reasoning("Let me")], [.thinkingWrappedUp], [.delta("Done.")]])
        hub.runs.with { $0.holdAt = 3 }
        let (model, _) = try await HubChatContinueTests.opened(hub, store: store)
        let before = try store.context.fetchCount(FetchDescriptor<MessageRecord>())
        model.sendToHubChat("why?")
        try await AppModelRunTests.until("the reply") { model.openHubReply?.content == "Done." }
        let reply = try XCTUnwrap(model.openHubReply)
        XCTAssertTrue(reply.thinkingWrappedUp)
        XCTAssertEqual(try store.context.fetchCount(FetchDescriptor<MessageRecord>()), before)
        XCTAssertFalse(try store.loadConversations().flatMap(\.messages).contains(where: \.thinkingWrappedUp))
        hub.runs.release()
        try await AppModelRunTests.until("the end") { model.hubReplies.isEmpty }
        XCTAssertEqual(try store.context.fetchCount(FetchDescriptor<MessageRecord>()), before)
    }
}
