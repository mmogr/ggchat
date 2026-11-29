import GGChatCore
import SwiftUI

/// The reply a Mac is writing to its chat open, under the chat's rows: the
/// question this phone sent, with its images, until the rows read from the
/// Mac hold it, then the reply as it arrives, a row for each tool it calls
/// that says whether it runs, is done or failed, and one for each stretch of
/// its thinking (`LiveRowsView`), under the Thinking disclosure,
/// how far a picture being drawn has got with the latest look at it, and
/// under the reply's text the images its tools made, as the Mac's own page
/// draws them.
struct HubLiveReplyRows: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let reply: HubLiveReply
    let rows: OpenHubChat.State

    var body: some View {
        if let question = reply.questionToDraw(under: rows) {
            MessageRow(message: question, showsEnding: false, advice: nil, writingLine: nil, imagesFromHub: true)
        }
        VStack(alignment: .leading, spacing: 6) {
            RoleLabel(role: .assistant)
            if !reply.reasoning.isEmpty {
                ReasoningRow(
                    text: reply.reasoning, isThinking: reply.content.isEmpty && !reply.ended,
                    wrappedUp: reply.thinkingWrappedUp)
            } else if reply.thinkingWrappedUp {
                ThinkingWrappedUpLine()
            }
            LiveRowsView(rows: reply.rows, wrapUp: press)
            if let progress = reply.promptBeingRead {
                PromptReading(progress: progress)
            } else if reply.awaitsFirstToken {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("Waiting for the first token")
            } else {
                MarkdownBlocksView(blocks: reply.blocks)
            }
            // In the spinner's place while a picture is drawn, and beside
            // the words when the model wrote some before it called the tool.
            if !reply.work.isEmpty {
                ToolWorkView(work: reply.work)
            }
            if !reply.made.isEmpty {
                MessageImages(images: reply.made, fromHub: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: reply.content.count)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.updatesFrequently)
    }

    /// "Wrap up thinking", while the reply offers it.
    private var press: (@MainActor () -> Void)? {
        reply.offersWrapUp ? wrapUp : nil
    }

    private func wrapUp() {
        model.wrapUpThinking(of: reply)
    }
}

/// Where a Mac's chat is carried on: a message field with the images its
/// draft carries, whose button is Stop while the Mac writes the reply, the
/// sentence the last send left, and above them the context ring once the
/// chat has a reading. An image is picked, pasted or dropped
/// as in the local composer, through the one downscale, and a draft may be
/// images alone. Draw is pressed for one message (`DrawToggle`). The field
/// and the toolbar under it are the local composer's rows (`ComposerRows`),
/// in stock controls: the app's glass is the local composer's alone.
struct HubComposer: View {
    @Environment(AppModel.self) private var model
    @State private var draft = Draft()
    @State private var preparing = 0
    let notice: String?
    /// The text and images of a send that went nowhere, put back.
    let unsent: Draft?

    private var canSend: Bool {
        draft.hasContent && preparing == 0 && !model.openHubChatIsWriting
    }

    var body: some View {
        let writing = model.openHubChatIsWriting
        let canSee = model.openedHubChat.map(model.canSeeHubChat) ?? true
        VStack(alignment: .leading, spacing: 8) {
            // The same ring, at the same end, as the local composer's row.
            if let reading = model.hubContextReading {
                HStack {
                    Spacer(minLength: 0)
                    ContextRing(reading: reading)
                }
            }
            if let notice {
                Text(notice)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if !draft.images.isEmpty || preparing > 0 {
                AttachmentStrip(images: draft.images, preparing: preparing > 0) { draft.remove($0) }
            }
            DrawsWithLine(
                isOn: draft.draws, refusal: model.hubDrawRefusal, model: model.hubDrawsWith, menu: model.hubDrawMenu,
                choosing: model.hubDrawAwaitsChoice, refused: model.hubDrawChoiceRefused
            ) {
                model.setHubImageModel($0)
            }
            ComposerRows {
                field
            } leading: {
                AddImageButtons(
                    disabled: writing, refusal: canSee ? nil : "This model cannot read images.", take: take)
                DrawToggle(
                    isOn: draft.draws, refusal: model.hubDrawRefusal, disabled: writing,
                    choosing: model.hubDrawAwaitsChoice
                ) {
                    draft.draws = $0
                } say: {
                    model.lastError = $0
                }
            } send: {
                sendButton
            }
        }
        .padding()
        .keptOffTheFold(maxWidth: 760)
        .dropsImages(take)
        .onChange(of: unsent, initial: true) { _, back in
            guard back != nil, draft.isEmpty, let back = model.takeUnsentHubDraft() else { return }
            draft = back
        }
    }

    private var field: some View {
        TextField("Message", text: $draft.text, axis: .vertical)
            .lineLimit(1...8)
            .textFieldStyle(.roundedBorder)
            .accessibilityIdentifier("hub-composer")
            // Open while the Mac writes, as a chat kept here is; only Send
            // waits for it.
            .onSubmit(sendIfPossible)
            .pastesImages(take)
    }

    private var sendButton: some View {
        let writing = model.openHubChatIsWriting
        return Button {
            if writing { model.stopHubReply() } else { sendIfPossible() }
        } label: {
            Image(systemName: writing ? "stop.fill" : "arrow.up")
                .font(.body.weight(.semibold))
                .frame(minWidth: 28, minHeight: 28)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.circle)
        .disabled(!writing && !canSend)
        .accessibilityLabel(writing ? "Stop" : "Send")
        .keyboardShortcut(.return, modifiers: .command)
    }

    private func sendIfPossible() {
        guard canSend else { return }
        draft.sendToHubChat(through: model)
    }

    private func take(_ files: [Data]) {
        Task { await add(files) }
    }

    /// Each image made ready off the main actor, in the order given. One the
    /// chat's model cannot read is refused at once with gglib's sentence,
    /// and one that cannot be made ready says why.
    private func add(_ files: [Data]) async {
        guard !files.isEmpty, model.admitsImagesToHubChat() else { return }
        preparing += files.count
        defer { preparing -= files.count }
        for made in await ImageIntake.prepare(files) {
            switch made {
            case .success(let image):
                draft.add(image)
            case .failure(let refusal):
                model.lastError = refusal.errorDescription
            }
        }
    }
}
