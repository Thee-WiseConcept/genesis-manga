import GenesisCore
import SwiftUI

public struct ReadingStatusBadgeView: View {
    public let status: ReadingProgressStatus
    public var compact: Bool = false

    public init(status: ReadingProgressStatus, compact: Bool = false) {
        self.status = status
        self.compact = compact
    }

    private var badgeColor: Color {
        switch status {
        case .finished: Color(hex: "#22C55E")
        case .caughtUp: Color(hex: "#38BDF8")
        case .reading: Color(hex: "#F59E0B")
        }
    }

    private var iconName: String {
        switch status {
        case .finished: "checkmark.circle.fill"
        case .caughtUp: "clock.badge.checkmark"
        case .reading: "book.fill"
        }
    }

    public var body: some View {
        HStack(spacing: 4) {
            Image(systemName: iconName)
                .font(compact ? .system(size: 9, weight: .bold) : .caption2.weight(.bold))
            Text(status.rawValue)
                .font(compact ? .system(size: 10, weight: .bold) : .caption2.weight(.bold))
        }
        .foregroundStyle(badgeColor)
        .padding(.horizontal, compact ? 7 : 9)
        .padding(.vertical, compact ? 3 : 4)
        .background(badgeColor.opacity(0.16), in: Capsule())
        .overlay(Capsule().strokeBorder(badgeColor.opacity(0.45), lineWidth: 0.8))
    }
}
