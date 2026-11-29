import XCTest

@testable import GGChatCore

/// The Mac's mark on a reply whose thinking was wrapped up, as it saves it:
/// `"thinkingWrappedUp": true` in the metadata of that turn's assistant row.
/// The rows are gglib's `wrapped_up_reply` in `contracts/chats/recorded.json`,
/// copied here byte for byte as `gglib-chats-recorded.json`, from the gglib
/// `scripts/gglib_files.txt` names, made by gglib's own row writer (gglib
/// pull request #2256): an assistant row with no words that called a tool and
/// carries the mark, the tool's row, and the answer's row with no mark.
final class WrapUpSavedWireTests: XCTestCase {
    private func recordedRows() throws -> [HubMessage] {
        let object = try JSONSerialization.jsonObject(with: try Fixtures.data("gglib-chats-recorded.json"))
        let rows = try XCTUnwrap((object as? [String: Any])?["wrapped_up_reply"], "gglib recorded no wrapped_up_reply")
        return try JSONDecoder().decode([HubMessage].self, from: JSONSerialization.data(withJSONObject: rows))
    }

    /// Three rows, read through this build's own types: the first's
    /// metadata says its thinking was wrapped up, and the other two's do not.
    func testTheRecordedRowsSayWhichTurnsThinkingWasWrappedUp() throws {
        let rows = try recordedRows()
        XCTAssertEqual(rows.map(\.role), ["assistant", "tool", "assistant"])
        XCTAssertEqual(rows.map(\.content), ["", "serde 1.0.228", "serde moved from 1.0.219 to 1.0.228."])
        XCTAssertEqual(rows.map { $0.metadata?.thinkingWrappedUp }, [true, nil, nil])
        XCTAssertEqual(rows.first?.metadata?.toolCalls?.count, 1)
        XCTAssertEqual(rows[1].metadata?.toolCallID, "call-read-1")
    }

    /// A mark that is not a boolean costs only the mark: the row keeps the
    /// rest of its metadata.
    func testAMarkThatIsNotABooleanCostsOnlyTheMark() throws {
        let json =
            #"{"modelName":"qwen3-8b","promptTokens":812,"finishReason":"stop","thinkingWrappedUp":"yes"}"#
        let metadata = try JSONDecoder().decode(HubMessageMetadata.self, from: Data(json.utf8))
        XCTAssertNil(metadata.thinkingWrappedUp)
        XCTAssertEqual(metadata.modelName, "qwen3-8b")
        XCTAssertEqual(metadata.promptTokens, 812)
        XCTAssertEqual(metadata.finishReason, "stop")
    }
}
