import GenesisCore
import SwiftUI

public struct AnimatedASCIIArtView: View {
    public let scene: ASCIIArtScene
    public var fontSize: CGFloat
    public var color: Color
    public var accentColor: Color
    public var showGlow: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        scene: ASCIIArtScene,
        fontSize: CGFloat = 13,
        color: Color = .white,
        accentColor: Color = .white,
        showGlow: Bool = true
    ) {
        self.scene = scene
        self.fontSize = fontSize
        self.color = color
        self.accentColor = accentColor
        self.showGlow = showGlow
    }

    public var body: some View {
        let frames = scene.frames
        VStack {
            if reduceMotion {
                asciiText(frames.first ?? "")
            } else {
                TimelineView(.periodic(from: .now, by: scene.frameInterval)) { context in
                    let tick = Int(context.date.timeIntervalSince1970 / scene.frameInterval)
                    let idx = ((tick % max(1, frames.count)) + frames.count) % max(1, frames.count)
                    asciiText(frames[idx])
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .accessibilityLabel(scene.displayName)
    }

    private func asciiText(_ frameText: String) -> some View {
        Text(frameText)
            .font(.system(size: fontSize, weight: .medium, design: .monospaced))
            .foregroundStyle(color)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: true, vertical: true)
            .shadow(color: showGlow ? accentColor.opacity(0.32) : .clear, radius: 10)
    }
}
