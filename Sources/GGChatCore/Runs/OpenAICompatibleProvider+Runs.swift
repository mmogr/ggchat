import Foundation

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

// gglib's runs routes, beside the chat route they replace for a hub that has
// them. Same base URL, same key.
extension OpenAICompatibleProvider: RunProvider {
    /// `PUT gglib/runs/{id}` with the body `chat/completions` would be sent, to a
    /// gglib that says it serves runs (`GGLibFeature.runs`).
    ///
    /// A request that names MCP servers (`toolServers`) or draws
    /// (`runsAgentLoop`) is put as `?kind=chat&tools=<word>`, its body the
    /// same: the query, not the body, is what gives the run gglib's tools.
    /// The word (`toolsWord`) is the servers' ids on the Mac joined by
    /// commas, `tools=3,7`, which gglib narrows to those it opens to
    /// devices, or `none` for a run that draws with no server, which
    /// leaves it the drawing tool alone. One that draws adds `&draw=true`,
    /// which lets this message's reply ask for a picture, and with a chosen
    /// image model `&image_model=<id>` after it; gglib refuses that word
    /// without `draw=true`, so no other request says it. Any other request
    /// has no query at all, as before: a gglib reached by address refuses
    /// the words, and any other would spend its agent loop on a plain chat.
    /// A gglib from before ids refuses them, and the question shows the
    /// refusal.
    public func startRun(id: String, _ chatRequest: ChatRequest) async throws(ProviderError) -> RunInfo {
        let body: Data
        do {
            body = try JSONEncoder().encode(ChatCompletionRequest(chatRequest))
        } catch {
            throw .decoding("could not encode the request: \(error)")
        }
        var request = makeRequest(path: "gglib/runs/\(id)", method: "PUT", body: body)
        if chatRequest.runsAgentLoop {
            var query = [
                URLQueryItem(name: "kind", value: "chat"), URLQueryItem(name: "tools", value: chatRequest.toolsWord),
            ]
            if chatRequest.draws {
                query.append(URLQueryItem(name: "draw", value: "true"))
                if let chosen = chatRequest.imageModelID {
                    query.append(URLQueryItem(name: "image_model", value: String(chosen)))
                }
            }
            request.url = request.url?.appending(queryItems: query)
        }
        let (data, response) = try await perform(request)
        try checkStatus(response, data: data)
        return try decode(RunInfo.self, from: data)
    }

    /// `GET gglib/runs/{id}/events?after=N`, read until `event: run` or the end.
    public func runEvents(id: String, after: UInt32, frames: RunFrames) -> AsyncStream<RunEvent> {
        events(ofRun: id, after: after, as: frames)
    }

    /// A run's events, each read as `frames` says its data is written.
    func events(ofRun id: String, after: UInt32, as frames: RunFrames) -> AsyncStream<RunEvent> {
        AsyncStream { continuation in
            let task = Task {
                if let end = await self.readRun(id, after: after, as: frames, into: continuation) {
                    continuation.yield(end)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// `POST gglib/runs/{id}/cancel`.
    public func cancelRun(id: String) async throws(ProviderError) -> RunInfo {
        let request = makeRequest(path: "gglib/runs/\(id)/cancel", method: "POST", body: nil)
        let (data, response) = try await perform(request)
        try checkStatus(response, data: data)
        return try decode(RunInfo.self, from: data)
    }

    /// `POST gglib/runs/{id}/wrap-up`, with no body: ends the thinking of
    /// the step the run is in, and the reply goes on. The sibling of cancel.
    public func wrapUpRun(id: String) async throws(ProviderError) -> RunInfo {
        let request = makeRequest(path: "gglib/runs/\(id)/wrap-up", method: "POST", body: nil)
        let (data, response) = try await perform(request)
        try checkStatus(response, data: data)
        return try decode(RunInfo.self, from: data)
    }

    /// Passes on each numbered event above `after` as one frame, and returns
    /// how the stream ended, or nil when the reader was cancelled.
    ///
    /// An event numbered at or below the last one passed on is dropped, so a
    /// hub that sends one twice, or from further back than it was asked, has
    /// no event applied twice.
    ///
    /// A `preview` is read by its name, ahead of the numbering: it is not
    /// one of the run's numbered events, and whatever id came with it or
    /// before it, it moves no cursor. One that does not read is passed over.
    /// A `thinking`, the model's thinking in one line, is read the same way,
    /// and passed on as gglib wrote it.
    private func readRun(
        _ id: String, after: UInt32, as frames: RunFrames, into continuation: AsyncStream<RunEvent>.Continuation
    ) async -> RunEvent? {
        var request = makeRequest(path: "gglib/runs/\(id)/events", method: "GET", body: nil)
        request.url = request.url?.appending(queryItems: [URLQueryItem(name: "after", value: String(after))])
        var cursor = after
        var reply = ReplyState()
        reply.yieldsUsage = true
        do {
            let items = try await eventStream(
                request, over: streamingSession, flushingAtEnd: false, requiringEventStream: true)
            for try await item in items {
                guard case .event(let event) = item else { continue }
                if event.event == "run" {
                    return .ended(try decode(RunInfo.self, from: Data(event.data.utf8)))
                }
                if event.event == "preview" {
                    if let frame = try? JSONDecoder().decode(PreviewFrame.self, from: Data(event.data.utf8)) {
                        continuation.yield(.preview(frame))
                    }
                    continue
                }
                if event.event == "thinking" {
                    if let thinking = try? JSONDecoder().decode(ThinkingLine.self, from: Data(event.data.utf8)) {
                        continuation.yield(.thinking(thinking.line))
                    }
                    continue
                }
                guard let seq = event.id.flatMap(UInt32.init), seq > cursor else { continue }
                cursor = seq
                let events: [ChatEvent] =
                    switch frames {
                    case .openai: Self.wrapUpMark(event) ?? frame(event, into: &reply)
                    case .agent: Self.agentEvents(event)
                    case .unknown: []
                    }
                continuation.yield(.frame(seq: seq, events: events))
            }
            return .dropped(nil)
        } catch is CancellationError {
            return nil
        } catch let error as ProviderError {
            return Self.end(of: error)
        } catch {
            return Task.isCancelled ? nil : .dropped(.transport(error.localizedDescription))
        }
    }

    /// The `type` of gglib's mark that it took a press of wrap-up, which it
    /// logs among a plain chat run's chunks as among an agent run's frames.
    static let wrapUpMarkType = "thinking_wrapped_up"

    /// gglib's mark that it took a press of wrap-up, when a numbered event of
    /// a plain chat run is one: read ahead of the chunk reader, which would
    /// take it for a chunk with nothing in it. Nil for every chunk.
    static func wrapUpMark(_ event: SSEEvent) -> [ChatEvent]? {
        let typed = try? JSONDecoder().decode(TypedFrame.self, from: Data(event.data.utf8))
        return typed?.type == wrapUpMarkType ? [.thinkingWrappedUp] : nil
    }

    /// What one numbered event means for the reply, as the chat route reads
    /// it. An in-stream error is passed on and the reading goes on: the run's
    /// last report, not the error, says how it ended.
    private func frame(_ event: SSEEvent, into reply: inout ReplyState) -> [ChatEvent] {
        switch read(event, into: &reply) {
        case .yield(let events): events
        case .skip: []
        case .end(let events, let failure): events + [.error(failure)]
        }
    }

    /// How a read that failed with `error` ends: a 404 is a run the hub does
    /// not have, any other 4xx, or a report the hub sent that cannot be read,
    /// is a refusal, and the rest is a drop: a 5xx, no answer at all, or a
    /// 2xx that is not an event stream. The hub never sends that last one; a
    /// captive portal or a relay's page in front of it does, and the run is
    /// still there once the hub can be reached.
    static func end(of error: ProviderError) -> RunEvent {
        switch error {
        case .server(404, _, _): .notFound
        case .server(let status, _, _) where (400..<500).contains(status): .refused(error)
        case .decoding: .refused(error)
        case .server, .stream, .transport, .invalidResponse: .dropped(error)
        }
    }
}

/// The `type` of a numbered event that has one, as gglib's own marks do and
/// the chat route's chunks do not.
private struct TypedFrame: Decodable {
    let type: String
}

/// gglib's `event: thinking`, `{"line": "…"}`: what the model is thinking,
/// in one line, the opening sentence of its newest paragraph of thinking,
/// word for word. Shown and never kept; nothing is decided from it.
private struct ThinkingLine: Decodable {
    let line: String
}
