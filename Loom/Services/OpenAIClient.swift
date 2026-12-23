import Foundation

struct OpenAIChatPayload: Encodable {
    let model: String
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
        request.setValue("Bearer \(provider.apiKey.trimmingCharacters(in: .whitespaces))", forHTTPHeaderField: "Authorization")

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
}
