import XCTest

@testable import GGChatCore

#if canImport(CryptoKit)
    import CryptoKit
#endif

final class ErrorTests: XCTestCase {
    /// The whole vocabulary, not a list maintained beside it. The list this
    /// replaces named ten codes while the switch handled eleven, so
    /// `invalid_request` was mapped and never checked, and the thirteen
    /// gglib codes nobody had mapped could not show up in it at all.
    /// Walking `allCases` means a code brings its own test with it, and the
    /// exhaustive switch behind `whereToLook` means it cannot be added
    /// without an answer.
    func testEveryDocumentedCodeNamesWhereToLook() {
        XCTAssertFalse(ProviderError.Code.allCases.isEmpty)
        for code in ProviderError.Code.allCases {
            XCTAssertNotEqual(
                ProviderError.whereToLook(forCode: code.rawValue), .unknown,
                "\(code.rawValue) is in the vocabulary and still says nothing")
            XCTAssertNotNil(code.whereToLook.hint, "\(code.rawValue) has no second line to show")
            XCTAssertNotNil(
                ProviderError.server(status: 400, code: code.rawValue, message: "m").hint,
                "\(code.rawValue) draws no second line")
        }
        XCTAssertEqual(ProviderError.whereToLook(forCode: "something_new"), .unknown)
        XCTAssertEqual(ProviderError.whereToLook(forCode: nil), .unknown)
    }

    /// The vocabulary is two published lists, each vendored byte for byte:
    /// modelpipe's `docs/error-codes-v0.json` at v0.6.0, pinned here by its
    /// digest, and gglib's `docs/error-codes.json`, from the gglib
    /// `scripts/gglib_files.txt` names. The lists say where the vocabulary's
    /// codes come from, not who can write one in the wild:
    /// `invalid_pairing_code` is in modelpipe's list because its edge answers
    /// the pairing route from 0.6. gglib's own proxy route,
    /// `POST /v1/remote/pair`, wrote the same code from v0.16.0 to v0.18.x.
    /// From v0.19.0 (gglib #1087) gglib has no such route, and modelpipe's
    /// edge writes the code at `POST /modelpipe/pair`. A list supplies the
    /// vocabulary and nothing else; which side to look at stays decided here,
    /// because `incomplete_request` is written by the serving side and still
    /// means "your upload stopped". modelpipe's digest catches an edit by
    /// hand, and a change to its list shows only when its copy is refreshed
    /// on purpose. gglib's copy has no digest here: it is taken again with
    /// each gglib release, and `scripts/check_gglib_take.sh` holds it to
    /// gglib's file byte for byte.
    func testThePublishedHalfOfTheVocabularyIsModelpipesOwnList() throws {
        let publishedCodes = try codes(
            in: "modelpipe-error-codes-v0.json", digest: Self.modelpipeDigest, from: "modelpipe v0.6.0")
        let published: Set<ProviderError.Code> = [
            .invalidAPIKey, .badRequest, .badGateway, .backendUnreachable, .tunnelUnavailable,
            .incompleteRequest, .invalidPairingCode,
        ]
        XCTAssertEqual(
            Set(published.map(\.rawValue)), publishedCodes,
            "the published half here is not what modelpipe publishes")
    }

    /// gglib's half used to be typed in here from memory, so a code gglib
    /// added failed nothing and reached the person with no line of its own.
    /// Now every code gglib publishes is in exactly one of four places: the
    /// vocabulary, the constants other parts of ggchat match it by,
    /// `notShownHere`, or `notAnsweredYet`. Every code in the vocabulary is
    /// in one published list or the other. `invalid_api_key` is in both:
    /// modelpipe's bearer check and gglib's write it, and both stand on the
    /// serving machine.
    func testGglibsHalfOfTheVocabularyIsGglibsOwnList() throws {
        let modelpipe = try codes(
            in: "modelpipe-error-codes-v0.json", digest: Self.modelpipeDigest, from: "modelpipe v0.6.0")
        // No digest: scripts/check_gglib_take.sh holds this copy to gglib's file.
        let gglib = try codes(
            in: "gglib-error-codes-v0.json", digest: nil, from: "the gglib scripts/gglib_files.txt names")
        let vocabulary = Set(ProviderError.Code.allCases.map(\.rawValue))
        // Codes ggchat matches by string outside the vocabulary, read from
        // the constants themselves: the hub's chats routes, its runs routes
        // and the branching rules each handle theirs on their own path. Those
        // constants also name `invalid_request`, which the vocabulary holds,
        // so it is answered there and not counted here.
        let answeredElsewhere = Set(
            [HubChatsCode.noModel, HubChatsCode.conversationNotFound, HubChatsCode.deviceNotNamed]
                + RunCode.all
                + [BranchRefusal.messageNotFound, .unchanged, .notAReply, .nothingToAnswer, .imagesOnReply].map(\.code)
        ).subtracting(vocabulary)
        // Codes gglib writes that nothing in ggchat matches by string: the
        // daemon's own refusals about runs, chats and folders, the guard a
        // page on another site meets, and the errors a run ends with. One
        // that reaches the app reads as `.unknown`, so gglib's sentence is
        // shown with no hint of its own. Filing a code here is a decision
        // someone made, not a gap nobody saw.
        let notShownHere: Set<String> = [
            "agent_error", "chats_unavailable", "folder_missing", "folder_unusable", "log_full", "max_iterations",
            "not_yours", "origin_not_allowed", "proxy_not_running", "run_panicked", "runs_unavailable",
            "shutting_down", "too_many_tool_calls", "transcript_not_saved", "turn_too_long",
            // A path or method no route takes, and a stop with no daemon to
            // stop. Against gglib's own routes the first two mean a gglib of
            // another version, which its model list already says.
            "unknown_route", "method_not_allowed", "no_daemon_to_stop",
            // gglib's two refusals of a press to end a reply's thinking. A
            // press that fails shows nothing, not even gglib's sentence: it
            // is logged by its code and the reply goes on
            // (`AppModel.wrapUpThinking`), so neither wants a hint.
            "model_not_running", "cannot_wrap_up",
        ]
        // Codes gglib publishes that nobody here has answered or filed yet:
        // no case, no hint, and no decision that none is wanted. Each reads
        // as `.unknown`, so gglib's sentence is shown with no hint of its
        // own. This is a gap, not a choice: a code leaves it for the
        // vocabulary or for `notShownHere`.
        let notAnsweredYet: Set<String> = ["model_load_failed", "no_answer"]
        let accounted = vocabulary.union(answeredElsewhere).union(notShownHere).union(notAnsweredYet)
        for code in gglib.subtracting(accounted).sorted() {
            XCTFail(
                "gglib publishes \(code) and nothing here has read it: give it a case in ProviderError.Code "
                    + "and an answer in whereToLook, or file it in notShownHere with why")
        }
        for code in notAnsweredYet.subtracting(gglib).sorted() {
            XCTFail("\(code) is in notAnsweredYet and gglib no longer publishes it: take it out")
        }
        XCTAssertTrue(
            notAnsweredYet.isDisjoint(with: vocabulary.union(answeredElsewhere).union(notShownHere)),
            "a code in notAnsweredYet has been answered or filed: take it out of notAnsweredYet")
        for code in answeredElsewhere.subtracting(gglib).sorted() {
            XCTFail("ggchat matches \(code) by string and gglib does not publish it: check the constant's spelling")
        }
        for code in notShownHere.subtracting(gglib).sorted() {
            XCTFail("\(code) is filed in notShownHere and gglib no longer publishes it: take it out")
        }
        XCTAssertTrue(
            answeredElsewhere.isDisjoint(with: notShownHere),
            "a code ggchat matches by string is also filed in notShownHere, which says nothing matches it")
        XCTAssertEqual(
            vocabulary,
            modelpipe.union(gglib).subtracting(answeredElsewhere).subtracting(notShownHere).subtracting(notAnsweredYet),
            "a code in the vocabulary is in neither published list, or is also matched elsewhere or filed "
                + "in notShownHere or notAnsweredYet")
    }

    /// The SHA-256 of modelpipe's list as vendored.
    private static let modelpipeDigest = "3bac9cebc2a933e2f663272e62d6d2cae296b7471358ca306405ebc1c993f5bc"

    /// A vendored list's codes. Given a digest, the list must hash to it,
    /// which says it is the copy taken from the source named. With none, as
    /// for gglib's list, something else holds the copy to its source.
    private func codes(
        in fixture: String, digest pinned: String?, from source: String, file: StaticString = #filePath,
        line: UInt = #line
    ) throws -> Set<String> {
        let data = try Fixtures.data(fixture)
        #if canImport(CryptoKit)
            if let pinned {
                let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
                XCTAssertEqual(
                    digest, pinned,
                    "the vendored list is not the one taken from \(source): take it again from there, not by hand, "
                        + "and give a list taken on purpose its new digest here", file: file, line: line)
            }
        #endif
        struct Published: Decodable {
            struct Entry: Decodable { let code: String }
            let codes: [Entry]
        }
        return Set(try JSONDecoder().decode(Published.self, from: data).codes.map(\.code))
    }

    /// The side named is the side that *wrote* the refusal. modelpipe writes
    /// `bad_gateway` on the serving side, about a backend it reached and
    /// could not read, and can only write `incomplete_request` after the head
    /// has already gone upstream — which makes it "your upload stopped", not
    /// "your JSON is wrong". Both used to point at the other machine.
    /// gglib's `device_not_paired` is the same kind: it reads like this
    /// device's problem, and the serving machine's device gate writes it.
    func testTheSideNamedIsTheSideThatWroteTheRefusal() {
        let expectations: [(ProviderError.Code, WhereToLook)] = [
            (.badGateway, .servingSide),
            (.incompleteRequest, .connectingSide),
            (.invalidAPIKey, .servingSide),
            (.backendUnreachable, .servingSide),
            (.tunnelUnavailable, .connectingSide),
            (.badRequest, .request),
            (.deviceNotPaired, .servingSide),
        ]
        for (code, expected) in expectations {
            XCTAssertEqual(code.whereToLook, expected, code.rawValue)
        }
        // The string the gate puts on the wire, not only the case: a raw value
        // spelt wrong would pass every line above and reach nobody.
        XCTAssertEqual(ProviderError.whereToLook(forCode: "device_not_paired"), .servingSide)
    }

    /// A model still loading, a queue that never reached the request and a
    /// machine whose agent slots are all taken are not a machine to go and
    /// look at. Sending someone to inspect a machine that is doing its job
    /// is worse than saying nothing. `agent_busy` says to wait both ways it
    /// arrives: as a `PUT`'s 429, and as the error of a run that waited in
    /// line for a slot and gave up, which gglib 0.36.0 ends a device's run
    /// with.
    func testAMachineThatIsMerelyBusySaysToWaitRatherThanNamingASide() {
        for code in [ProviderError.Code.modelLoading, .admissionTimeout, .upstreamTimeout, .agentBusy] {
            XCTAssertEqual(code.whereToLook, .waitAndRetry, code.rawValue)
        }
        let loading = ProviderError.server(status: 503, code: "model_loading", message: "Model is loading, retry")
        XCTAssertEqual(loading.whereToLook, .waitAndRetry)
        let busy = "all agent loop slots are in use; try again later"
        let refused = ProviderError.server(status: 429, code: "agent_busy", message: busy)
        let gaveUp = ProviderError.stream(code: "agent_busy", message: busy)
        for error in [refused, gaveUp] {
            XCTAssertEqual(error.whereToLook, .waitAndRetry)
            XCTAssertEqual(error.hint, "The serving machine is busy or still starting; try again in a moment.")
            XCTAssertEqual(Failure(error).hint, error.hint, "a saved failure draws the same line")
        }
        XCTAssertEqual(gaveUp.errorDescription, "The reply stopped: \(busy)")
    }

    func testServerMessageIsRenderedVerbatim() {
        let message = "Agentic loop detected: this conversation repeats the same tool-call batch."
        let error = ProviderError.server(status: 400, code: "loop_detected", message: message)
        XCTAssertEqual(error.errorDescription, message)
        XCTAssertEqual(error.whereToLook.hint, WhereToLook.request.hint)
    }

    func testServerErrorFromNonJSONBody() {
        let error = OpenAICompatibleProvider.serverError(status: 502, body: Data("<html>Bad Gateway</html>".utf8))
        XCTAssertEqual(error, .server(status: 502, code: nil, message: "<html>Bad Gateway</html>"))
        let empty = OpenAICompatibleProvider.serverError(status: 503, body: Data())
        XCTAssertEqual(empty, .server(status: 503, code: nil, message: "The server answered with HTTP 503."))
    }

    /// A key the serving machine no longer admits says so, instead of only
    /// naming that machine: the machine is doing its job, and what is wrong
    /// is this device's key. Every other code keeps its side's line.
    func testAKeyTheServingMachineNoLongerAdmitsSaysSo() {
        let refused = ProviderError.server(
            status: 401, code: "invalid_api_key", message: "invalid or missing bearer token")
        XCTAssertEqual(refused.whereToLook, .servingSide, "the side it names is unchanged")
        XCTAssertEqual(refused.hint, "The serving machine did not accept the key this app sent.")
        XCTAssertEqual(Failure(refused).hint, refused.hint, "a saved failure draws the same line")
        let wedged = ProviderError.server(status: 502, code: "bad_gateway", message: "bad gateway")
        XCTAssertEqual(wedged.hint, WhereToLook.servingSide.hint)
        XCTAssertNil(ProviderError.server(status: 418, code: "something_new", message: "?").hint)
        // `tunnel_unavailable`'s sentence is read in `QuietMachineTests`, and
        // the image codes' in `ImageRefusalTests`, and the drawing codes' in
        // `DrawingWireTests`.
        let read = Set<ProviderError.Code>([.invalidAPIKey, .tunnelUnavailable]).union(ImageRefusalTests.hints.keys)
            .union(DrawingWireTests.hints.keys)
        for code in ProviderError.Code.allCases where !read.contains(code) {
            XCTAssertNil(code.hint, "\(code.rawValue) has a sentence of its own that no test reads")
        }
    }

    /// The side is saved with every failure, by its raw value, so the
    /// strings are part of what is on disk and do not move.
    func testWhereToLookRawValuesArePersistedAndDoNotMove() {
        XCTAssertEqual(
            [WhereToLook.servingSide, .connectingSide, .request, .waitAndRetry, .unknown].map(\.rawValue),
            ["servingSide", "connectingSide", "request", "waitAndRetry", "unknown"])
    }

    /// A failure saved by a later build, naming a side this one has never
    /// heard of, keeps its sentence and its code and reads the side as
    /// unknown, instead of losing the whole value over the line under it.
    func testAFailureSavedByALaterBuildKeepsItsSentence() throws {
        let saved = Data(#"{"message":"resting","code":"relay_resting","whereToLook":"relaySide"}"#.utf8)
        let failure = try JSONDecoder().decode(Failure.self, from: saved)
        XCTAssertEqual(failure, Failure(message: "resting", code: "relay_resting", whereToLook: .unknown))
        XCTAssertEqual(try JSONDecoder().decode(Failure.self, from: JSONEncoder().encode(failure)), failure)
    }

    /// A saved failure is drawn by this build's reading of its code, not by
    /// the side it was saved with, so a code filed under the wrong side once
    /// is filed right in old conversations too. A failure with no code keeps
    /// the side it was saved with.
    func testASavedFailureIsReadByTodaysMappingOfItsCode() {
        let filedWrong = Failure(message: "bad gateway", code: "bad_gateway", whereToLook: .connectingSide)
        XCTAssertEqual(filedWrong.hint, WhereToLook.servingSide.hint)
        let dropped = Failure(message: "gone", code: nil, whereToLook: .connectingSide)
        XCTAssertEqual(dropped.hint, WhereToLook.connectingSide.hint)
    }

    /// An error written into a stream keeps its code, so it names the same
    /// side a refusal with that code would, and its sentence is framed as a
    /// reply that stopped rather than shown as a bare socket message.
    func testAnErrorWrittenIntoAStreamKeepsItsCodeAndItsSentence() {
        let broke = ProviderError.stream(code: "upstream_error", message: "error decoding response body")
        XCTAssertEqual(broke.errorDescription, "The reply stopped: error decoding response body")
        XCTAssertEqual(broke.code, "upstream_error")
        XCTAssertEqual(broke.whereToLook, .servingSide)
        let waited = ProviderError.stream(code: "upstream_timeout", message: "upstream did not respond within 300s")
        XCTAssertEqual(waited.whereToLook, .waitAndRetry)
        XCTAssertEqual(waited.hint, WhereToLook.waitAndRetry.hint)
        XCTAssertEqual(ProviderError.stream(code: nil, message: "m").whereToLook, .unknown)
    }

    func testRedactionKeepsOnlySchemeHostPortPath() throws {
        let url = try XCTUnwrap(URL(string: "http://user:secret@example.test:8080/v1/models?key=abc#frag"))
        XCTAssertEqual(Redaction.describe(url), "http://example.test:8080/v1/models")
    }
}
