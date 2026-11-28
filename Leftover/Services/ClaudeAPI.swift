import Foundation

/// The shared parts of calling the Claude Messages API: one request shape
/// (structured JSON output), one error type, one transport.
nonisolated enum ClaudeAPI {
    static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    static let apiVersion = "2026-10-21"
    static let model = "claude-opus-5-5"
    /// If the model declines a request, the API retries it on another model.
    static let fallbackBeta = "server-side-fallback-2026-07-01"

    enum APIError: Error, Equatable {
        case http(status: Int)
        case refused
        case unexpectedResponse
    }

    /// A request whose reply must match `schema` (structured outputs).
    static func requestBody(system: String, user: String, schema: [String: Any]) throws -> Data {
        let body: [String: Any] = [
            "model": model,
            "max_tokens": 4096,
            "system": system,
            "messages": [["role": "user", "content": user]],
            "output_config": [
                "effort": "low",
                "format": ["type": "json_schema", "schema": schema],
            ],
            "fallbacks": "default",
        ]
        return try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
    }

    static func send(_ body: Data, apiKey: String, session: URLSession = .shared) async throws -> Data {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue(apiVersion, forHTTPHeaderField: "anthropic-version")
        request.setValue(fallbackBeta, forHTTPHeaderField: "anthropic-beta")
        request.httpBody = body

        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw APIError.http(status: status) }
        return data
    }

    private struct MessageResponse: Decodable {
        let stopReason: String?
        let content: [Block]

        struct Block: Decodable {
            let type: String
            let text: String?
        }

        enum CodingKeys: String, CodingKey {
            case stopReason = "stop_reason"
            case content
        }
    }

    /// The JSON text of the reply. Thinking and fallback blocks are skipped.
    static func structuredText(from data: Data) throws -> String {
        let message = try JSONDecoder().decode(MessageResponse.self, from: data)
        if message.stopReason == "refusal" { throw APIError.refused }
        guard let text = message.content.first(where: { $0.type == "text" })?.text else {
            throw APIError.unexpectedResponse
        }
        return text
    }
}
