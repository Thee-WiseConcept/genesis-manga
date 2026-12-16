import GenesisCore
import SwiftUI

public struct ExpandableMangaTitle: View {
    public let title: String
    public var font: Font
    public var color: Color
    public var accentColor: Color
    public var collapsedLines: Int
    public var maxLength: Int
    public var blurred: Bool
    public var accessibilityID: String?

    @State private var isExpanded = false

    public init(
        title: String,
        font: Font = .headline.weight(.semibold),
        color: Color,
        accentColor: Color,
        collapsedLines: Int = 1,
        maxLength: Int = 34,
        blurred: Bool = false,
        accessibilityID: String? = nil
    ) {
        self.title = title
        self.font = font
        self.color = color
        self.accentColor = accentColor
        self.collapsedLines = collapsedLines
        self.maxLength = maxLength
        self.blurred = blurred
        self.accessibilityID = accessibilityID
    }

    public var body: some View {
        let canCollapse = TitleTruncation.shouldCollapse(title, maxLength: maxLength)
        if canCollapse {
            collapsibleView
        } else {
            staticView
        }
    }

    @ViewBuilder
    private var staticView: some View {
        let label = Text(title)
            .font(font)
            .foregroundStyle(color)
            .lineLimit(collapsedLines)
            .multilineTextAlignment(.leading)
            .blur(radius: blurred ? 5 : 0)

        if let accessibilityID {
            label.accessibilityIdentifier(accessibilityID)
        } else {
            label
        }
    }

    @ViewBuilder
    private var collapsibleView: some View {
        let displayText = isExpanded
            ? title
            : TitleTruncation.collapsedPreview(title, maxLength: maxLength)
        let combined = Text(displayText)
            .font(font)
            .foregroundStyle(color)
            + Text(isExpanded ? "  less" : "  more")
            .font(.caption2.weight(.bold))
            .foregroundStyle(accentColor)

        let button = Button {
            Haptics.selection()
            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                isExpanded.toggle()
            }
        } label: {
            combined
                .multilineTextAlignment(.leading)
                .lineLimit(isExpanded ? nil : collapsedLines)
                .fixedSize(horizontal: false, vertical: isExpanded)
                .blur(radius: blurred ? 5 : 0)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(isExpanded ? "Double tap to collapse title" : "Double tap to expand full title")

        if let accessibilityID {
            button.accessibilityIdentifier(accessibilityID)
        } else {
            button
        }
    }
}
