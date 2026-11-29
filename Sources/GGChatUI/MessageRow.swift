import GGChatCore
import SwiftUI

/// One stored turn. Flat: a role label, reasoning collapsed, then the
/// content as markdown blocks, with the images it carries above a question's
/// words and under a reply's, where a reply being written draws the images
/// its tools made, and under a reply a collapsed row for each tool it
/// called. The last one, once nothing is streaming after it, says
/// how its turn ended: under a partial reply, with Continue, and under a
/// question with no reply, with Retry and the reason when something gave
/// one. A reply a hub is still writing away from this device offers neither,
/// says where it is being written, and offers Stop. A turn offers
/// Copy, Share, Edit, Regenerate and Branch from here in its menu, lifted
/// as a card of its opening (`MessagePreviewCard`), and where the chat's
/// family parts at it, the switcher (ADR 0010).
struct MessageRow: View {
    @Environment(AppModel.self) private var model
    let message: Message
    /// Whether this row says how its turn ended: it is the last one, and no
    /// reply is streaming into the conversation after it.
    let showsEnding: Bool
    /// What the provider behind this conversation adds about the failure,
    /// when it has something to add.
    let advice: String?
    /// Where the reply is still being written, while a hub writes it.
    let writingLine: String?
    /// Whether the images are a Mac's chat's, read from it into memory,
    /// rather than this device's kept ones.
    var imagesFromHub = false
    /// The switcher at the branch point the turn starts, if the family
    /// parts here.
    var branch: BranchChoice?
    /// What the menu offers on the turn, made the chat's own way; nil for a
    /// turn that offers none.
    var changes: MessageChanges?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                RoleLabel(role: message.role)
                if let branch {
                    Spacer()
                    BranchSwitcher(choice: branch)
                }
            }
            if let reasoning = message.reasoning, !reasoning.isEmpty {
                ReasoningRow(text: reasoning, isThinking: false, wrappedUp: message.thinkingWrappedUp)
            } else if message.thinkingWrappedUp {
                ThinkingWrappedUpLine()
            }
            if message.role != .assistant, !message.images.isEmpty {
                MessageImages(images: message.images, fromHub: imagesFromHub)
            }
            MarkdownBlocksView(blocks: MarkdownBlocks.parse(message.content))
            if message.role == .assistant, !message.images.isEmpty {
                MessageImages(images: message.images, fromHub: imagesFromHub, owner: message.id)
            }
            ToolCallRows(message: message)
            if showsEnding {
                if let writingLine {
                    writingFooter(writingLine)
                } else if message.isPartial {
                    partialFooter
                } else if message.role == .user {
                    unansweredFooter
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contextMenu {
            // As written, so math comes out as its LaTeX: copying selected
            // text gives an object character where math was drawn. Shared
            // the same way.
            if !message.content.isEmpty {
                Button("Copy", systemImage: "doc.on.doc") { Clipboard.copy(message.content) }
                ShareLink(item: message.content)
            }
            if let changes, !message.isBeingWritten {
                Button("Edit", systemImage: "pencil") { changes.edit(message) }
                if message.role == .assistant {
                    Button("Regenerate", systemImage: "arrow.clockwise") { changes.regenerate(message.id) }
                }
                Button("Branch from here", systemImage: "arrow.triangle.branch") { changes.branch(message.id) }
            }
        } preview: {
            MessagePreviewCard(message: message, picture: previewPicture)
        }
    }

    /// Under a reply a hub is still writing: where, and Stop, which is always
    /// a way out even when the hub cannot be reached.
    private func writingFooter(_ line: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(line)
                .font(.caption)
                .foregroundStyle(.secondary)
            Button("Stop", systemImage: "stop.circle") {
                model.stopWriting(message.id)
            }
            .buttonStyle(.bordered)
        }
        .padding(.top, 2)
    }

    /// The first picture of a message with no words, for its long-press
    /// card; read here, where the model is.
    private var previewPicture: CGImage? {
        guard message.content.isEmpty, let image = message.images.first else { return nil }
        return imagesFromHub ? model.hubThumbnail(of: image) : model.thumbnail(of: image)
    }

    private var partialFooter: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let failure = message.failure {
                FailureLines(failure: failure, advice: advice)
            } else {
                Text("Stopped before the reply finished.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button("Continue", systemImage: "arrow.turn.down.right") {
                model.continueReply()
            }
            .buttonStyle(.bordered)
        }
        .padding(.top, 2)
    }

    /// Under a question with no reply at all: why, when something said so,
    /// and a way to ask it again. Only under the last one, like Continue, so
    /// a question asked again in other words does not keep its refusal on
    /// screen.
    private var unansweredFooter: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let failure = message.failure {
                FailureLines(failure: failure, advice: advice)
            }
            Button("Retry", systemImage: "arrow.clockwise") {
                model.retry()
            }
            .buttonStyle(.bordered)
        }
        .padding(.top, 2)
    }
}

/// The sentence that says why, verbatim, then the line about where to look
/// and whatever the provider adds. The symbol is what keeps the sentence from
/// reading as part of the question it sits under.
struct FailureLines: View {
    let failure: Failure
    let advice: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(failure.message, systemImage: "exclamationmark.triangle")
                .font(.callout)
                .foregroundStyle(.red)
            if let hint = failure.hint {
                Text(hint)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let advice {
                Text(advice)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct RoleLabel: View {
    let role: Role

    var body: some View {
        Text(role == .user ? "You" : role == .assistant ? "Assistant" : "System")
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Collapsed by default. While the model is still thinking the label says
/// so, with a subtle symbol effect instead of a spinner.
struct ReasoningRow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let text: String
    let isThinking: Bool
    /// Whether a press of "Wrap up thinking" ended the reply's thinking:
    /// gglib's words for it after the row's own, seen and heard.
    var wrappedUp = false
    @State private var expanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            Text(text)
                .font(.callout)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .padding(.top, 4)
        } label: {
            HStack(spacing: 6) {
                Label(isThinking ? "Thinking" : "Reasoning", systemImage: "brain")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .symbolEffect(.pulse, isActive: isThinking && !reduceMotion)
                    .accessibilityLabel(Self.spoken(isThinking: isThinking, expanded: expanded, wrappedUp: wrappedUp))
                // Heard in the label's words, so not a second time.
                if wrappedUp {
                    Text(GGLibWords.thinkingWrappedUp)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    /// What VoiceOver hears of the row: whether it is thinking, or whether
    /// the reasoning is shown, then gglib's words when a press wrapped the
    /// thinking up.
    static func spoken(isThinking: Bool, expanded: Bool, wrappedUp: Bool) -> String {
        let said = isThinking ? "Thinking, in progress" : "Reasoning, \(expanded ? "expanded" : "collapsed")"
        return wrappedUp ? "\(said). \(GGLibWords.thinkingWrappedUp)" : said
    }
}

/// "Thinking wrapped up" as a line of its own, where a reply that says so
/// has no reasoning row to say it on.
struct ThinkingWrappedUpLine: View {
    var body: some View {
        Label(GGLibWords.thinkingWrappedUp, systemImage: "brain")
            .font(.callout)
            .foregroundStyle(.secondary)
    }
}
