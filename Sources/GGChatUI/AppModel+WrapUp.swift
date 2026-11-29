import Foundation
import GGChatCore

// "Wrap up thinking": a press ends the thinking of the step a run's reply is
// in, and the reply goes on (`RunProvider.wrapUpRun`, gglib's `POST
// gglib/runs/{id}/wrap-up`, the sibling of cancel). It is the same press for
// a chat kept here, plain or with the Mac's tools, and a turn on one of the
// Mac's chats. It is offered while a stretch of thinking runs on a reply
// whose run said it can be wrapped up, and the stream alone says when: the
// answer to a press shows nothing, hides nothing and changes nothing, and a
// press that fails is logged by its code alone, as a cancel that fails is.
// Stop is not this: it still cancels the run.
extension AppModel {
    /// Presses "Wrap up thinking" on the reply in flight in a conversation
    /// kept here, in a task of its own, so putting the reply's reading down
    /// does not call it off, and the press puts nothing down. Nil, and
    /// nothing sent, when the reply does not offer it or its hub cannot be
    /// reached now.
    @discardableResult
    public func wrapUpThinking(in conversationID: UUID) -> Task<Void, Never>? {
        guard let live = liveReplies[conversationID], live.offersWrapUp, let id = live.runID,
            let conversation = conversations.first(where: { $0.id == conversationID }),
            let config = provider(for: conversation), let hub = reachableHub(for: config)
        else { return nil }
        return Task { [log] in
            do throws(ProviderError) {
                _ = try await hub.wrapUpRun(id: id)
            } catch {
                log.log(.info, "a run's thinking could not be wrapped up: \(error.code ?? "no code")")
            }
        }
    }

    /// The same press on a reply a Mac is writing to one of its chats, read
    /// now or not, while its Mac can be reached.
    @discardableResult
    func wrapUpThinking(of reply: HubLiveReply) -> Task<Void, Never>? {
        guard reply.offersWrapUp, let config = providers.first(where: { $0.id == reply.providerID }),
            let hub = reachableHubChats(for: config)
        else { return nil }
        let runID = reply.runID
        return Task { [log] in
            do throws(ProviderError) {
                _ = try await hub.wrapUpTurn(runID: runID)
            } catch {
                log.log(.info, "a turn's thinking could not be wrapped up: \(error.code ?? "no code")")
            }
        }
    }
}
