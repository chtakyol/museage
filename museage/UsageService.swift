import Foundation

struct GoUsageResponse: Decodable {
    let usage: GoUsage
}

struct GoUsage: Decodable {
    let rolling: UsageMeter
    let weekly: UsageMeter
    let monthly: UsageMeter?
}

struct UsageMeter: Decodable {
    let status: String
    let percent: Int
    let resetsAt: Date

    var isRateLimited: Bool { status == "rate-limited" }
    var clampedPercent: Int { min(max(percent, 0), 100) }
}

enum UsageServiceError: LocalizedError {
    case unauthorized
    case noSubscription(String?)
    case rateLimited(retryAfter: Int?)
    case server(Int)
    case transport(String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .unauthorized:
            return "The API key was rejected (401). Create a new key in the OpenCode Console."
        case .noSubscription(let detail):
            return detail ?? "This key has no active OpenCode Go subscription (403)."
        case .rateLimited(let retryAfter):
            if let retryAfter {
                return "Usage API is rate limiting requests. Retry in \(retryAfter)s."
            }
            return "Usage API is rate limiting requests. Retry shortly."
        case .server(let status):
            return "Usage endpoint returned HTTP \(status)."
        case .transport(let message):
            return "Network error: \(message)"
        case .invalidResponse:
            return "Usage endpoint returned an unexpected response."
        }
    }

    /// Compact text for the status menu.
    var menuDescription: String {
        switch self {
        case .unauthorized: "API key rejected"
        case .noSubscription: "No Go subscription"
        case .rateLimited: "Usage API busy"
        case .server(let status): "Server error \(status)"
        case .transport: "Offline"
        case .invalidResponse: "Bad response"
        }
    }
}

struct UsageService {
    static let endpoint = URL(string: "https://opencode.ai/inference/go/v1/usage")!

    func fetch(token: String) async throws -> GoUsage {
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "GET"
        request.timeoutInterval = 20
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw UsageServiceError.transport(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw UsageServiceError.invalidResponse
        }

        switch http.statusCode {
        case 200..<300:
            return try decode(data)
        case 401:
            throw UsageServiceError.unauthorized
        case 403:
            throw UsageServiceError.noSubscription(serverMessage(from: data))
        case 429:
            let retryAfter = http.value(forHTTPHeaderField: "Retry-After").flatMap(Int.init)
            throw UsageServiceError.rateLimited(retryAfter: retryAfter)
        default:
            throw UsageServiceError.server(http.statusCode)
        }
    }

    private func decode(_ data: Data) throws -> GoUsage {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let raw = try container.decode(String.self)

            // "2026-12-10T16:29:00.000Z" — fractional seconds are mandatory here.
            let fractional = ISO8601DateFormatter()
            fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = fractional.date(from: raw) { return date }

            let plain = ISO8601DateFormatter()
            plain.formatOptions = [.withInternetDateTime]
            if let date = plain.date(from: raw) { return date }

            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unsupported ISO-8601 date: \(raw)"
            )
        }

        do {
            return try decoder.decode(GoUsageResponse.self, from: data).usage
        } catch {
            throw UsageServiceError.invalidResponse
        }
    }

    private func serverMessage(from data: Data) -> String? {
        struct Envelope: Decodable {
            struct Payload: Decodable { let message: String? }
            let error: Payload?
        }
        return (try? JSONDecoder().decode(Envelope.self, from: data))?.error?.message
    }
}
