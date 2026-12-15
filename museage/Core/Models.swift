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
