import Foundation
import Observation

@MainActor
@Observable
final class UsageStore {
    private(set) var usage: GoUsage?
    private(set) var lastUpdated: Date?
    private(set) var lastError: UsageServiceError?
    private(set) var isRefreshing = false
    private(set) var hasKey = false
    
    /// Called whenever visible state changes. NSStatusItem is not SwiftUI, so it needs an explicit render trigger.
    @ObservationIgnored var onUpdate: (@MainActor () -> Void)?

    private let service = UsageService()
    
    init() {
        hasKey = CredentialsStore.readToken() != nil
    }
    
    // MARK: - Derived state
    
    var rollingUsedFraction: Double {
        guard let usage else { return 0 }
        return Double(usage.rolling.clampedPercent) / 100
    }

    var statusLine: String {
        if !hasKey { return "No API key" }
        if let lastError { return lastError.menuDescription }
        guard let lastUpdated else { return "Loading…" }
        return "Updated \(lastUpdated.formatted(.relative(presentation: .named)))"
    }

    var errorMessage: String? {
        lastError?.errorDescription
    }
    
    // MARK: - Loading

    func refresh() async {
        guard !isRefreshing else { return }

        guard let token = CredentialsStore.readToken() else {
            hasKey = false
            usage = nil
            lastUpdated = nil
            lastError = nil
            onUpdate?()
            return
        }

        hasKey = true
        isRefreshing = true
        onUpdate?()

        defer {
            isRefreshing = false
            onUpdate?()
        }

        do {
            usage = try await service.fetch(token: token)
            lastUpdated = Date()
            lastError = nil
        } catch let error as UsageServiceError {
            lastError = error
        } catch {
            lastError = .transport(error.localizedDescription)
        }
    }
}
