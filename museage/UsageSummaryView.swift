import SwiftUI
import AppKit

struct UsageSummaryView: View {
    @Environment(UsageStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("OpenCode Go")
                    .font(.headline)
                Spacer(minLength: 12)
                Text(store.statusLine)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            if let usage = store.usage {
                HStack(alignment: .top, spacing: 12) {
                    meterColumn(title: "5-hour", meter: usage.rolling)
                    meterColumn(title: "Weekly", meter: usage.weekly)
                    if let monthly = usage.monthly {
                        meterColumn(title: "Monthly", meter: monthly)
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .frame(width: 300)
    }

    private func meterColumn(title: String, meter: UsageMeter) -> some View {
        let percent = meter.clampedPercent
        let tint = tint(for: percent)
        return VStack(spacing: 3) {
            GaugeIcon(fraction: Double(percent) / 100, tint: tint)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("\(percent)%")
                .font(.system(.body, design: .rounded, weight: .semibold).monospacedDigit())
                .foregroundStyle(tint)
            Text(resetText(for: meter))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    private func tint(for percent: Int) -> Color {
        switch percent {
        case ..<70: .primary
        case ..<90: .orange
        default: .red
        }
    }

    private func resetText(for meter: UsageMeter) -> String {
        let relative = meter.resetsAt.formatted(.relative(presentation: .named))
        return meter.isRateLimited ? "limit reached · resets \(relative)" : "resets \(relative)"
    }
}

private struct GaugeIcon: View {
    let fraction: Double
    let tint: Color

    var body: some View {
        Group {
            if let image = symbolImage {
                Image(nsImage: image)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: "gauge.medium")
                    .resizable()
                    .scaledToFit()
            }
        }
        .frame(width: 26, height: 26)
        .foregroundStyle(tint)
    }

    private var symbolImage: NSImage? {
        let image = NSImage(
            systemSymbolName: "gauge.open",
            variableValue: fraction,
            accessibilityDescription: "Usage"
        )
        image?.isTemplate = true
        return image
    }
}
