import Foundation

struct OpenAIChatPayload: Encodable {
    let model: String
    let messages: [[String: String]]
    let stream: Bool
}

struct OpenAIResponsesPayload: Encodable {
    let model: String
    let instructions: String?
    let input: [[String: String]]
    let stream: Bool
}

struct AnthropicMessagesPayload: Encodable {
    let model: String
    let max_tokens: Int
    let system: String?
    let messages: [[String: String]]
    let stream: Bool
}

struct OpenAIStreamError: LocalizedError {
    let message: String
    let statusCode: Int?

    var errorDescription: String? { message }
}

enum OpenAIClient {
    static func fetchModels(for provider: KeyProvider, timeout: TimeInterval = 12) async throws -> (models: [String], latencyMs: Int) {
        guard let url = URL(string: "\(provider.normalizedBaseURL)/models") else {
            throw OpenAIStreamError(message: "地址格式无效", statusCode: nil)
        }
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = "GET"
        let trimmedKey = provider.apiKey.trimmingCharacters(in: .whitespaces)
        if provider.apiProtocol == .anthropic {
            request.setValue(trimmedKey, forHTTPHeaderField: "x-api-key")
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        } else {
            request.setValue("Bearer \(trimmedKey)", forHTTPHeaderField: "Authorization")
        }

        let start = Date()
        let (data, response) = try await URLSession.shared.data(for: request)
        let latency = Int(Date().timeIntervalSince(start) * 1000)

        let http = response as? HTTPURLResponse
        let code = http?.statusCode ?? 0
        guard (200...299).contains(code) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw OpenAIStreamError(message: "HTTP \(code) \(body.prefix(120))", statusCode: code)
        }

        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = obj["data"] as? [[String: Any]] else {
            return ([], latency)
        }

        let ids = list.compactMap { $0["id"] as? String }.sorted()
        return (ids, latency)
    }

    static func streamChat(
        provider: KeyProvider,
        model: String,
        messages: [[String: String]],
        timeout: TimeInterval = 45,
        onDelta: @escaping @Sendable (String) -> Void
    ) async throws {
        switch provider.apiProtocol {
        case .chatCompletions:
            try await streamChatCompletions(provider: provider, model: model, messages: messages, timeout: timeout, onDelta: onDelta)
        case .responses:
            try await streamResponses(provider: provider, model: model, messages: messages, timeout: timeout, onDelta: onDelta)
        case .anthropic:
            try await streamAnthropic(provider: provider, model: model, messages: messages, timeout: timeout, onDelta: onDelta)
        case .auto:
            let lowerModel = model.lowercased()
            let lowerURL = provider.baseURL.lowercased()
            if lowerURL.contains("anthropic") || lowerModel.hasPrefix("claude-") {
                do {
                    try await streamAnthropic(provider: provider, model: model, messages: messages, timeout: timeout, onDelta: onDelta)
                    return
                } catch let err as OpenAIStreamError {
                    guard err.statusCode == 404 || err.statusCode == 405 || err.statusCode == 400 else { throw err }
                }
            }
            do {
                try await streamChatCompletions(provider: provider, model: model, messages: messages, timeout: timeout, onDelta: onDelta)
            } catch let err as OpenAIStreamError {
                if err.statusCode == 404 || err.statusCode == 405 || err.message.lowercased().contains("responses") {
                    try await streamResponses(provider: provider, model: model, messages: messages, timeout: timeout, onDelta: onDelta)
                } else {
                    throw err
                }
            }
        }
    }

    private static func streamChatCompletions(
        provider: KeyProvider,
        model: String,
        messages: [[String: String]],
        timeout: TimeInterval,
        onDelta: @escaping @Sendable (String) -> Void
    ) async throws {
        guard let url = URL(string: "\(provider.normalizedBaseURL)/chat/completions") else {
            throw OpenAIStreamError(message: "接口地址无效", statusCode: nil)
        }

        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(provider.apiKey.trimmingCharacters(in: .whitespaces))", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(OpenAIChatPayload(model: model, messages: messages, stream: true))

        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw OpenAIStreamError(message: "无有效响应", statusCode: nil)
        }

        guard (200...299).contains(http.statusCode) else {
            var errBody = ""
            for try await line in bytes.lines {
                errBody += line
                if errBody.count > 400 { break }
            }
            throw OpenAIStreamError(message: "HTTP \(http.statusCode) \(errBody.prefix(160))", statusCode: http.statusCode)
        }

        var emittedAny = false
        for try await line in bytes.lines {
            try Task.checkCancellation()
            guard line.hasPrefix("data:") else { continue }
            let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
            if payload == "[DONE]" { break }
            guard let data = payload.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let choices = obj["choices"] as? [[String: Any]],
                  let first = choices.first else { continue }

            if let delta = first["delta"] as? [String: Any],
               let text = delta["content"] as? String, !text.isEmpty {
                emittedAny = true
                onDelta(text)
            } else if let msg = first["message"] as? [String: Any],
                      let text = msg["content"] as? String, !text.isEmpty {
                emittedAny = true
                onDelta(text)
            }
        }

        if !emittedAny {
            throw OpenAIStreamError(message: "接口返回了空内容", statusCode: nil)
        }
    }

    private static func streamResponses(
        provider: KeyProvider,
        model: String,
        messages: [[String: String]],
        timeout: TimeInterval,
        onDelta: @escaping @Sendable (String) -> Void
    ) async throws {
        guard let url = URL(string: "\(provider.normalizedBaseURL)/responses") else {
            throw OpenAIStreamError(message: "Responses 接口地址无效", statusCode: nil)
        }

        let systemParts = messages.filter { $0["role"] == "system" }.compactMap { $0["content"] }
        let instructions = systemParts.isEmpty ? nil : systemParts.joined(separator: "\n\n")
        let inputMsgs = messages
            .filter { $0["role"] != "system" }
            .map { msg -> [String: String] in
                [
                    "role": msg["role"] ?? "user",
                    "content": msg["content"] ?? ""
                ]
            }

        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(provider.apiKey.trimmingCharacters(in: .whitespaces))", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(
            OpenAIResponsesPayload(model: model, instructions: instructions, input: inputMsgs, stream: true)
        )

        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw OpenAIStreamError(message: "无有效响应", statusCode: nil)
        }

        guard (200...299).contains(http.statusCode) else {
            var errBody = ""
            for try await line in bytes.lines {
                errBody += line
                if errBody.count > 400 { break }
            }
            throw OpenAIStreamError(message: "HTTP \(http.statusCode) \(errBody.prefix(160))", statusCode: http.statusCode)
        }

        var emittedAny = false
        for try await line in bytes.lines {
            try Task.checkCancellation()
            guard line.hasPrefix("data:") else { continue }
            let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
            if payload == "[DONE]" { break }
            guard let data = payload.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let type = obj["type"] as? String else { continue }

            if type == "response.output_text.delta",
               let delta = obj["delta"] as? String, !delta.isEmpty {
                emittedAny = true
                onDelta(delta)
            } else if type == "response.failed" {
                let errMsg = ((obj["response"] as? [String: Any])?["error"] as? [String: Any])?["message"] as? String ?? "response.failed"
                throw OpenAIStreamError(message: errMsg, statusCode: nil)
            } else if type == "response.completed", !emittedAny,
                      let resp = obj["response"] as? [String: Any],
                      let output = resp["output"] as? [[String: Any]] {
                for item in output {
                    guard let content = item["content"] as? [[String: Any]] else { continue }
                    for part in content {
                        if let text = part["text"] as? String, !text.isEmpty {
                            emittedAny = true
                            onDelta(text)
                        }
                    }
                }
            }
        }

        if !emittedAny {
            throw OpenAIStreamError(message: "Responses 接口返回了空内容", statusCode: nil)
        }
    }

    private static func streamAnthropic(
        provider: KeyProvider,
        model: String,
        messages: [[String: String]],
        timeout: TimeInterval,
        onDelta: @escaping @Sendable (String) -> Void
    ) async throws {
        guard let url = URL(string: "\(provider.normalizedBaseURL)/messages") else {
            throw OpenAIStreamError(message: "Anthropic 接口地址无效", statusCode: nil)
        }

        let systemParts = messages.filter { $0["role"] == "system" }.compactMap { $0["content"] }
        let system = systemParts.isEmpty ? nil : systemParts.joined(separator: "\n\n")
        let convo = messages
            .filter { $0["role"] != "system" }
            .map { msg -> [String: String] in
                [
                    "role": (msg["role"] == "assistant") ? "assistant" : "user",
                    "content": msg["content"] ?? ""
                ]
            }

        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(provider.apiKey.trimmingCharacters(in: .whitespaces), forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.httpBody = try JSONEncoder().encode(
            AnthropicMessagesPayload(model: model, max_tokens: 4096, system: system, messages: convo, stream: true)
        )

        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw OpenAIStreamError(message: "无有效响应", statusCode: nil)
        }

        guard (200...299).contains(http.statusCode) else {
            var errBody = ""
            for try await line in bytes.lines {
                errBody += line
                if errBody.count > 400 { break }
            }
            throw OpenAIStreamError(message: "HTTP \(http.statusCode) \(errBody.prefix(160))", statusCode: http.statusCode)
        }

        var emittedAny = false
        for try await line in bytes.lines {
            try Task.checkCancellation()
            guard line.hasPrefix("data:") else { continue }
            let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
            guard let data = payload.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let type = obj["type"] as? String else { continue }

            if type == "content_block_delta",
               let delta = obj["delta"] as? [String: Any],
               let text = delta["text"] as? String, !text.isEmpty {
                emittedAny = true
                onDelta(text)
            } else if type == "error" {
                let msg = (obj["error"] as? [String: Any])?["message"] as? String ?? "Anthropic error"
                throw OpenAIStreamError(message: msg, statusCode: nil)
            }
        }

        if !emittedAny {
            throw OpenAIStreamError(message: "Anthropic 接口返回了空内容", statusCode: nil)
        }
    }
}
