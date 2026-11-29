/// What a provider's stream yields. `.finished` and `.error` are terminal.
public enum ChatEvent: Sendable, Equatable {
    case delta(String)
    case reasoning(String)
    /// gglib took a press of "Wrap up thinking" for the reply
    /// (`RunProvider.wrapUpRun`) and told the model to stop thinking: its
    /// `{"type":"thinking_wrapped_up"}`, numbered like any other of the
    /// run's events and the same on both kinds of run. It ends nothing: the
    /// answer text or the tool call that follows ends the stretch. Only a
    /// run sends one.
    case thinkingWrappedUp
    /// How much of the prompt has been read, sent by gglib before a model
    /// call's first word: in a chat stream when the request asks for it, and
    /// in an agent run before each of its calls.
    case progress(PromptProgress)
    /// A tool the reply called, as one line: its name and what it was given.
    /// With `writing`, a call the model is still writing, as its name and
    /// how many pieces of the reply's calls have streamed: that line stands only until the
    /// next tool line, which takes its place. Only a hub's agent run sends
    /// one.
    case tool(String, writing: Bool = false)
    /// A chunk of the chat route's held a piece of a tool call, its delta's
    /// `tool_calls`. Nothing of the call is read from it: it says only that
    /// one came, which ends a stretch of thinking.
    case toolCallPiece
    /// A tool the reply called, by its call's id, with its name, what the
    /// model gave it and the MCP server it is one of when the run says, to
    /// keep with the reply and draw under it. Sent after the call's line.
    /// Only a hub's agent run sends one.
    case toolCalled(ToolExchange)
    /// What a tool the reply called answered, word for word, by its call's
    /// id, to keep with the reply, and whether the tool said it failed: nil
    /// when the answer does not say, and how long the call took, in gglib's
    /// own words (`duration_display`, as "3ms"), nil when it does not say.
    /// Sent after the call's end. The duration is shown while the reply is
    /// written and never kept.
    case toolAnswered(callID: String, text: String, failed: Bool? = nil, duration: String? = nil)
    /// The images a tool the reply called made, in the order it made them,
    /// by reference: the bytes are the hub's, read by id when drawn. Only a
    /// hub's agent run sends one, and it names the call that made them by
    /// its id, so a reply keeps which tool made which of its images.
    case images([ImageRef], callID: String)
    /// How far a tool the reply called has got, while it works. Only a
    /// hub's agent run sends one, and nothing of it is kept.
    case toolProgress(ToolProgress)
    /// A tool the reply called has finished, well or badly, named by its
    /// call's id: what was shown of its progress is dropped. Sent ahead of
    /// the images it made, when it made any.
    case toolEnded(String)
    /// The reply cannot go on until something else finishes. Only a hub's
    /// agent run sends one.
    case waiting(RunWait)
    /// What one finished model call of a run counted, and why the call ended:
    /// gglib's usage frame on a chat run, its `turn_usage` on an agent run.
    /// A run can send several, and the last is the reply's. The chat route
    /// says both in `.finished` and never sends this.
    case usage(Usage, reason: String?)
    case finished(reason: String?, usage: Usage?)
    case error(ProviderError)
}

extension ChatEvent {
    /// The progress this event says, and nil for any other.
    public var promptProgress: PromptProgress? {
        if case .progress(let progress) = self { progress } else { nil }
    }
}
