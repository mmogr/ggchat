import GGChatCore
import XCTest

@testable import GGChatUI

/// How "Wrap up thinking" is drawn, read from the views it is built from: on
/// the stretch of thinking that runs, after its time, beside the row and not
/// in it, so VoiceOver reaches it as an element of its own and the row is
/// heard as before; one line of the caption font, as the row is, with a
/// touch area 44 points high that takes up no room. Each door's reply view
/// hands its rows the press while the reply offers it, and none otherwise.
@MainActor
final class WrapUpButtonTests: XCTestCase {
    private static let began = Date(timeIntervalSince1970: 1_700_000_000)

    private static func name(of value: Any) -> String { String(describing: type(of: value)) }

    /// The values under `value`, itself first, depth first.
    static func all(in value: Any, depth: Int = 0) -> [Any] {
        guard depth < 40 else { return [value] }
        return [value] + Mirror(reflecting: value).children.flatMap { all(in: $0.value, depth: depth + 1) }
    }

    /// The first value of `type` under a view, depth first.
    static func find<T>(_ type: T.Type, in value: Any) -> T? {
        all(in: value).lazy.compactMap { $0 as? T }.first
    }

    /// The words the Texts under `value` hold, in order.
    private static func words(in value: Any) -> [String] {
        all(in: value).compactMap { value in
            guard name(of: value) == "Storage" else { return nil }
            return Mirror(reflecting: value).children.first { $0.label == "verbatim" }?.value as? String
        }
    }

    private static let running = LiveRow(
        id: 0, kind: .thinking, text: "Let me check the cache key.", state: .running, began: began,
        lastThought: began)

    /// The label is gglib's, exactly.
    func testTheLabelIsGglibsWordsExactly() {
        XCTAssertEqual(GGLibWords.wrapUpThinking, "Wrap up thinking")
        XCTAssertEqual(Self.words(in: WrapUpButton(press: {}).body), ["Wrap up thinking"])
    }

    /// The button comes after the row, the row's time included, beside it
    /// and not inside it: the row is still the one element, with children
    /// ignored and its own label and value, and the button, a Button of its
    /// own, is outside that element. A row with no press has no button.
    func testTheButtonIsBesideTheRowAndAnElementOfItsOwn() throws {
        let line = LiveRowLine(row: Self.running, wrapUp: {}).body
        let parts = Self.all(in: line)
        let row = try XCTUnwrap(parts.firstIndex { $0 is LiveRowView })
        let button = try XCTUnwrap(parts.firstIndex { $0 is WrapUpButton })
        XCTAssertLessThan(row, button, "the button is not after the row")
        let inRow = Self.all(in: try XCTUnwrap(parts[row] as? LiveRowView).body)
        XCTAssertFalse(inRow.contains { $0 is WrapUpButton }, "the button is inside the row's element")
        XCTAssertNil(Self.find(WrapUpButton.self, in: LiveRowLine(row: Self.running, wrapUp: nil).body))
        XCTAssertTrue(Self.all(in: WrapUpButton(press: {}).body).contains { Self.name(of: $0).hasPrefix("Button<") })
        // The row is heard as #326 left it, and never its count.
        XCTAssertEqual(Self.running.spoken, "Thinking: Let me check the cache key.")
        XCTAssertNil(Self.running.spokenTime)
    }

    /// One line of the caption font, as the row is, and its own width kept
    /// while the row's text gives way, so the line is no taller with it.
    /// Pressed over 44 points around its middle, a content shape that takes
    /// up no room: no frame and no padding is set on it.
    func testTheButtonIsOneLineAndItsTouchAreaTakesUpNoRoom() throws {
        let parts = Self.all(in: WrapUpButton(press: {}).body)
        let names = parts.map(Self.name(of:))
        XCTAssertTrue(names.contains { $0.hasPrefix("_EnvironmentKeyWritingModifier<Optional<Int>>") }, "no line limit")
        let limit = parts.first { Self.name(of: $0) == "_EnvironmentKeyWritingModifier<Optional<Int>>" }
        XCTAssertEqual(
            limit.flatMap { Mirror(reflecting: $0).children.first { $0.label == "value" }?.value as? Int? }, 1)
        XCTAssertTrue(names.contains { $0.hasPrefix("_FixedSizeLayout") }, "the button gives way to the row")
        XCTAssertFalse(names.contains { $0 == "_FrameLayout" || $0 == "_PaddingLayout" }, "the button takes up room")
        let area = try XCTUnwrap(Self.find(TouchArea.self, in: WrapUpButton(press: {}).body))
        XCTAssertGreaterThanOrEqual(area.height, 44)
        XCTAssertEqual(WrapUpButton.touchHeight, 44)
        let line = CGRect(x: 0, y: 0, width: 96, height: 16)
        XCTAssertEqual(area.path(in: line).boundingRect, CGRect(x: 0, y: -14, width: 96, height: 44))
        XCTAssertEqual(area.path(in: CGRect(x: 0, y: 0, width: 96, height: 60)).boundingRect.height, 60)
    }

    /// Each door's reply view hands its rows the press while the reply
    /// offers it, and none once it does not: a run that cannot be wrapped
    /// up, and a stretch that is over.
    func testEachDoorHandsItsRowsThePressOnlyWhileItIsOffered() {
        let model = AppModel(
            store: InMemoryStore(), secrets: InMemorySecrets(), log: NoopLogSink(),
            registry: LoopbackProviderRegistry(), now: { Self.began })
        for canWrapUp in [true, false] {
            let kept = LiveReply(conversationID: UUID(), continuingMessageID: nil)
            let turn = HubLiveReply(providerID: UUID(), chatID: 12, runID: "r", question: nil)
            kept.canWrapUp = canWrapUp
            turn.canWrapUp = canWrapUp
            model.apply(.reasoning("Let me"), to: kept)
            turn.apply(.reasoning("Let me"), at: Self.began)
            let pressed = { (view: Any) in Self.find(LiveRowsView.self, in: view)?.wrapUp != nil }
            XCTAssertEqual(pressed(LiveReplyRow(live: kept).body), canWrapUp)
            XCTAssertEqual(pressed(HubLiveReplyRows(reply: turn, rows: .read([])).body), canWrapUp)
            model.apply(.delta("Done."), to: kept)
            turn.apply(.delta("Done."), at: Self.began)
            XCTAssertFalse(pressed(LiveReplyRow(live: kept).body))
            XCTAssertFalse(pressed(HubLiveReplyRows(reply: turn, rows: .read([])).body))
        }
    }
}
