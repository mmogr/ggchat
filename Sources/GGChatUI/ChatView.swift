import GGChatCore
import SwiftUI

/// The transcript: flat text on the scrolling background, pinned to the
/// bottom while a reply streams, with the composer floating over it.
struct ChatView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.chatControlsOnPage) private var controlsOnPage
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showingStatus = false
    @State private var editingPrompt = false
    @State private var editing: Message?
    /// Whether the composer's model pill is open as its list; kept here so a
    /// tap on the transcript can close it.
    @State private var pickingModel = false
    /// The height between the top bar and the keyboard or the bottom edge,
    /// which the composer's model list is sized from.
    @State private var room: CGFloat = 0
    let conversation: Conversation

    private var provider: ProviderConfig? {
        model.provider(for: conversation)
    }

    var body: some View {
        let points = model.branchPoints(of: conversation)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                ForEach(conversation.messages) { message in
                    MessageRow(
                        message: message,
                        showsEnding: message.id == conversation.messages.last?.id
                            && !model.isStreaming(conversation.id),
                        advice: message.failure.flatMap { model.advice(for: $0, in: conversation) },
                        writingLine: model.writingLine(for: message, in: conversation),
                        branch: points.first { $0.messageID == message.id }.map {
                            BranchChoice($0) { model.openBranch($0) }
                        },
                        changes: model.messageChanges(in: conversation.id) { editing = $0 }
                    )
                }
                if let live = model.liveReplies[conversation.id] {
                    LiveReplyRow(live: live)
                } else if let end = points.first(where: { $0.messageID == nil }) {
                    BranchEndRow(choice: BranchChoice(end) { model.openBranch($0) })
                }
            }
            .padding(.horizontal)
            .padding(.top)
            .padding(.bottom, 8)
            .footOfTheLatest()
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.bottom)
        .jumpsToLatest(replying: model.isStreaming(conversation.id), in: conversation.id)
        .overlay {
            if conversation.messages.isEmpty, !model.isStreaming(conversation.id) {
                ContentUnavailableView("Say something", systemImage: "text.bubble")
            }
        }
        // While the model list is open, a tap anywhere outside it closes it,
        // as a menu does, and does nothing else: the tap is not also a tap on
        // whatever is under it. The composer is drawn above this, so its own
        // controls, the list among them, still take their taps; the open
        // spaces between them fall through to here. VoiceOver closes the list
        // with the pill, whose hint says so, so this is hidden from it.
        .overlay {
            if pickingModel {
                Color.clear
                    .contentShape(.rect)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(reduceMotion ? nil : .snappy) { pickingModel = false }
                    }
                    .accessibilityHidden(true)
            }
        }
        .safeAreaInset(edge: .bottom) {
            Composer(conversation: conversation, pickingModel: $pickingModel, room: room)
        }
        // Read outside the inset, so the list it is for does not change it.
        // The frame already runs from under the top bar to the keyboard, or
        // to the home indicator while the keyboard is down; the proxy's safe
        // area insets name those bars again, and taking them off as well
        // left an iPhone Duo with the keyboard up no room at all (#277).
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: {
            room = $0
        }
        .navigationTitle(conversation.displayTitle)
        #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
        #endif
        // The title is plain, with no menu: a title menu widens it enough on
        // an iPhone's bar that the bar's own controls fold into a More button.
        // A chat is renamed from its row in the list.
        .toolbar {
            // On an open Duo these are in the chat's panel.
            if !controlsOnPage {
                // Always there, so a prompt can be set before the first
                // message. Whether one is set is in the label, not an
                // accessibility value: the vertical bar an iPhone Duo lays
                // toolbar items in keeps a button's label and identifier and
                // drops its value.
                ToolbarItem(placement: .automatic) {
                    Button {
                        editingPrompt = true
                    } label: {
                        Label(
                            conversation.hasSystemPrompt ? "System prompt, set" : "System prompt",
                            systemImage: promptSymbol
                        )
                    }
                    .accessibilityIdentifier("system-prompt")
                }
                // Only for a model gglib lists as one that thinks.
                if model.offersThinking(for: conversation) {
                    ToolbarItem(placement: .automatic) {
                        ThinkingToggle(isOn: model.thinkingOn(for: conversation)) { on in
                            model.setThinking(on: on, for: conversation.id)
                        }
                    }
                }
                // Only for a paired Mac that offers its MCP servers' tools.
                let tools = model.toolsMenu(for: conversation)
                if !tools.isHidden {
                    ToolbarItem(placement: .automatic) {
                        ToolsMenuButton(menu: tools) { on in
                            model.setTools(on: on, for: conversation.id)
                        } pick: { server, picked in
                            model.setServer(server, picked: picked, for: conversation.id)
                        }
                    }
                }
                if let provider, model.proxyStatusAvailable(for: provider.id) {
                    ToolbarItem(placement: .automatic) {
                        Button("Server status", systemImage: "gauge.with.dots.needle.33percent") {
                            showingStatus = true
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showingStatus) {
            if let provider {
                ProxyStatusView(provider: provider)
            }
        }
        .sheet(isPresented: $editingPrompt) {
            SystemPromptView(conversation: conversation)
        }
        .sheet(item: $editing) { message in
            MessageEditor(message: message) { model.edit(message.id, in: conversation.id, to: $0) }
        }
        // What clears the list's unread mark. Appear, not a `.task`, and no
        // disappear, which iOS 27 sends at once while the chat stays; see
        // `AppModel+ListMarks`. The view is kept when the selection moves, so
        // a move is told as the other chat arriving.
        .onAppear { model.chatAppeared(conversation.id) }
        .onChange(of: conversation.id) { _, shown in model.chatAppeared(shown) }
    }

    /// Filled while a prompt is set, since the transcript never shows it.
    private var promptSymbol: String {
        conversation.hasSystemPrompt ? "person.text.rectangle.fill" : "person.text.rectangle"
    }
}

/// Observes only the live reply, so each token redraws this row alone; the
/// model is read only by its words (`LiveReplyText`), and pressed by "Wrap up
/// thinking" while the reply offers it.
struct LiveReplyRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let live: LiveReply

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            RoleLabel(role: .assistant)
            if !live.reasoning.isEmpty {
                ReasoningRow(text: live.reasoning, isThinking: live.content.isEmpty, wrappedUp: live.thinkingWrappedUp)
            } else if live.thinkingWrappedUp {
                ThinkingWrappedUpLine()
            }
            LiveRowsView(rows: live.rows, wrapUp: press)
            LiveReplyText(live: live)
            LiveReplyWork(live: live)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: live.content.count)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.updatesFrequently)
    }

    /// "Wrap up thinking", while the reply offers it.
    private var press: (@MainActor () -> Void)? {
        live.offersWrapUp ? wrapUp : nil
    }

    private func wrapUp() {
        model.wrapUpThinking(in: live.conversationID)
    }
}

/// A live reply's words as they arrive, or what stands in their place until
/// they do: the line that names the provider while the reply waits for its
/// pipe or the engine, the prompt being read, or the spinner. The model is
/// read only here, so the row around it reads the reply alone.
struct LiveReplyText: View {
    @Environment(AppModel.self) private var model
    @Environment(\.locale) private var locale
    @Environment(\.calendar) private var calendar
    let live: LiveReply

    var body: some View {
        if let waiting = model.waitingLine(for: live, locale: locale, calendar: calendar) {
            // Plain text, which VoiceOver reads as it is shown. Stop is the
            // composer's button, as for any reply in flight.
            Text(waiting)
                .font(.callout)
                .foregroundStyle(.secondary)
        } else if let progress = live.promptBeingRead {
            PromptReading(progress: progress)
        } else if live.awaitsFirstToken {
            ProgressView()
                .controlSize(.small)
                .accessibilityLabel("Waiting for the first token")
        } else {
            MarkdownBlocksView(blocks: live.blocks)
        }
    }
}

#Preview("Default") {
    NavigationStack {
        ChatView(conversation: AppModel.preview.conversations[0])
    }
    .environment(AppModel.preview)
}

#Preview("Accessibility 5") {
    NavigationStack {
        ChatView(conversation: AppModel.preview.conversations[0])
    }
    .environment(AppModel.preview)
    .dynamicTypeSize(.accessibility5)
}
