import GGChatCore
import SwiftData
import XCTest

@testable import GGChatUI

/// One of the Mac's chats shows the Mac's mark on a reply whose thinking was
/// wrapped up, `"thinkingWrappedUp": true` in the metadata of that turn's
/// assistant row. This phone draws no reasoning row for the Mac's saved
/// rows, so the mark is a line of its own on the reply row; a marked row
/// that is not drawn, a step that only called tools, passes its mark to the
/// next reply row drawn, as a tool's images are passed on, and a question
/// ends it. The rows are gglib's `wrapped_up_reply`, from the fixture the
/// core tests read (`WrapUpSavedWireTests` says where it comes from).
@MainActor
final class WrapUpSavedTests: XCTestCase {
    private static let stamp = Date(timeIntervalSince1970: 1_700_000_000)
    private static let question = HubMessage(
        id: 46, conversationID: 12, role: "user", content: "What moved?", createdAt: "a")

    /// gglib's recorded rows of a reply whose first step's thinking was
    /// wrapped up.
    private func recordedRows() throws -> [HubMessage] {
        let object = try JSONSerialization.jsonObject(with: try RecordedRun.fixture("gglib-chats-recorded.json"))
        let rows = try XCTUnwrap((object as? [String: Any])?["wrapped_up_reply"])
        return try JSONDecoder().decode([HubMessage].self, from: JSONSerialization.data(withJSONObject: rows))
    }

    private func drawn(_ rows: [HubMessage]) -> [Message] {
        let chat = HubChatOpen(conversation: FakeChatsHub.opened.conversation, messages: rows)
        return AppModel.rows(of: chat, at: Self.stamp)
    }

    private func marks(_ messages: [Message]) -> [String] {
        messages.map { "\($0.role.rawValue) \($0.content) | \($0.thinkingWrappedUp)" }
    }

    /// The recorded rows, drawn, are the question and one reply row, the
    /// answer, which carries the mark of the step before it that only
    /// called a tool.
    func testTheRecordedRowsAreOneReplyRowThatCarriesTheMark() throws {
        XCTAssertEqual(
            marks(drawn([Self.question] + (try recordedRows()))),
            ["user What moved? | false", "assistant serde moved from 1.0.219 to 1.0.228. | true"])
    }

    /// A marked reply row that is drawn is drawn marked and passes nothing
    /// on; a question between a marked step and the next reply ends the
    /// carry; and a row with no mark is as before.
    func testAMarkIsDrawnOnItsRowOrTheNextReplyRowAndAQuestionEndsIt() {
        let marked = HubMessageMetadata(thinkingWrappedUp: true)
        func row(_ id: Int64, _ role: String, _ content: String, _ metadata: HubMessageMetadata? = nil) -> HubMessage {
            HubMessage(id: id, conversationID: 12, role: role, content: content, createdAt: "a", metadata: metadata)
        }
        XCTAssertEqual(
            marks(
                drawn([row(1, "user", "Why?"), row(2, "assistant", "Because.", marked), row(3, "assistant", "And.")])),
            ["user Why? | false", "assistant Because. | true", "assistant And. | false"])
        XCTAssertEqual(
            marks(drawn([row(1, "assistant", "", marked), row(2, "user", "Well?"), row(3, "assistant", "Yes.")])),
            ["user Well? | false", "assistant Yes. | false"])
        XCTAssertEqual(
            marks(drawn([row(1, "user", "Why?"), row(2, "assistant", "Because.")])),
            ["user Why? | false", "assistant Because. | false"])
    }

    /// A marked row is drawn with the line "Thinking wrapped up", and one
    /// without a mark is drawn as before.
    func testAMarkedRowIsDrawnWithItsLine() throws {
        let rows = drawn([Self.question] + (try recordedRows()))
        let marked = MessageRow(
            message: rows[1], showsEnding: false, advice: nil, writingLine: nil, imagesFromHub: true)
        let line = try XCTUnwrap(WrapUpButtonTests.find(ThinkingWrappedUpLine.self, in: marked.body))
        XCTAssertEqual(
            WrapUpButtonTests.all(in: line.body).compactMap { value in
                Mirror(reflecting: value).children.first { $0.label == "verbatim" }?.value as? String
            },
            ["Thinking wrapped up"])
        let plain = MessageRow(message: rows[0], showsEnding: false, advice: nil, writingLine: nil, imagesFromHub: true)
        XCTAssertNil(WrapUpButtonTests.find(ThinkingWrappedUpLine.self, in: plain.body))
        XCTAssertNil(WrapUpButtonTests.find(ReasoningRow.self, in: marked.body))
    }

    /// Opening one of the Mac's chats whose rows hold the mark shows it,
    /// and writes nothing of it, or of the chat, to this phone's store.
    func testNothingOfTheMarkIsWrittenToThisPhone() async throws {
        let store = SwiftDataStore(container: SwiftDataStore.inMemoryContainer())
        let hub = FakeChatsHub()
        let rows = FakeChatsHub.opened.messages + [Self.question] + (try recordedRows())
        hub.with { $0.chats[12] = HubChatOpen(conversation: FakeChatsHub.opened.conversation, messages: rows) }
        let (model, _) = try await HubChatContinueTests.opened(hub, store: store)
        guard case .read(let shown)? = model.openedHubChat?.state else { return XCTFail("the rows were not read") }
        XCTAssertEqual(shown.last?.content, "serde moved from 1.0.219 to 1.0.228.")
        XCTAssertEqual(shown.last?.thinkingWrappedUp, true)
        XCTAssertEqual(try store.context.fetchCount(FetchDescriptor<MessageRecord>()), 0)
        XCTAssertFalse(try store.loadConversations().flatMap(\.messages).contains(where: \.thinkingWrappedUp))
    }
}
