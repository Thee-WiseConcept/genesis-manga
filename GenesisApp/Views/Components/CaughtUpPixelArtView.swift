import SwiftUI

public struct CaughtUpPixelArtView: View {
    public let mangaTitle: String
    public let chapterNumber: Double
    public let variant: Int
    public let accentColor: Color
    public let onBackToManga: () -> Void

    public init(
        mangaTitle: String,
        chapterNumber: Double,
        variant: Int,
        accentColor: Color,
        onBackToManga: @escaping () -> Void
    ) {
        self.mangaTitle = mangaTitle
        self.chapterNumber = chapterNumber
        self.variant = variant
        self.accentColor = accentColor
        self.onBackToManga = onBackToManga
    }

    private var formattedChapter: String {
        if chapterNumber.rounded() == chapterNumber {
            return "\(Int(chapterNumber))"
        }
        return String(format: "%.1f", chapterNumber)
    }

    public var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 20) {
                TimelineView(.periodic(from: .now, by: 0.48)) { context in
                    let frame = Int(context.date.timeIntervalSince1970 / 0.48) % 2
                    Canvas { gc, size in
                        let grid = Self.grid(for: abs(variant) % 4, frame: frame)
                        let rows = grid.count
                        let cols = grid.first?.count ?? 12
                        let px = floor(min(size.width / CGFloat(cols), size.height / CGFloat(rows)))
                        let x0 = (size.width - px * CGFloat(cols)) / 2
                        let y0 = (size.height - px * CGFloat(rows)) / 2

                        for (r, row) in grid.enumerated() {
                            for (c, ch) in row.enumerated() where ch != "." {
                                let color = colorForToken(ch)
                                let rect = CGRect(
                                    x: x0 + CGFloat(c) * px,
                                    y: y0 + CGFloat(r) * px,
                                    width: ceil(px - 0.5),
                                    height: ceil(px - 0.5)
                                )
                                gc.fill(Path(rect), with: .color(color))
                            }
                        }
                    }
                    .frame(width: 144, height: 144)
                }

                VStack(spacing: 8) {
                    Text("All Caught Up!")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)

                    Text("You finished \(mangaTitle) · Ch. \(formattedChapter)")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.76))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)

                    Text("Swipe back to revisit the last page")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.50))
                }

                Button(action: onBackToManga) {
                    Label("Back to Manga", systemImage: "chevron.left")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 12)
                        .background(.white, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("reader-caughtup-back-btn")
            }
            .padding(24)
        }
    }

    private func colorForToken(_ ch: Character) -> Color {
        switch ch {
        case "W": .white
        case "G": Color(hex: "#A1A1AA")
        case "D": Color(hex: "#52525B")
        case "A": accentColor
        case "Y": Color(hex: "#FACC15")
        case "O": Color(hex: "#FB923C")
        case "B": Color(hex: "#38BDF8")
        case "C": Color(hex: "#93C5FD")
        case "P": Color(hex: "#F472B6")
        default: Color(hex: "#27272A")
        }
    }

    private static func grid(for variant: Int, frame: Int) -> [[Character]] {
        let rows: [String]
        switch variant {
        case 0:
            // Sleeping pixel cat + floating Z/z
            if frame == 0 {
                rows = [
                    "........BB..",
                    ".........B..",
                    "........BB..",
                    "..W....W....",
                    "..WW..WW....",
                    "..WWWWWW....",
                    "..WGGGGW.GG.",
                    "..WGPGWW..G.",
                    ".WWWWWWWWG..",
                    ".WWWWWWWW...",
                    "..WWWWWW....",
                    "............"
                ]
            } else {
                rows = [
                    ".......BB...",
                    "........B...",
                    ".......BB...",
                    "..........B.",
                    "..W....W....",
                    "..WW..WW....",
                    "..WWWWWW....",
                    "..WGGGGW..GG",
                    "..WGPGWW..G.",
                    ".WWWWWWWWG..",
                    ".WWWWWWWW...",
                    "..WWWWWW...."
                ]
            }
        case 1:
            // Steaming tea/coffee mug
            if frame == 0 {
                rows = [
                    "...G...G....",
                    "....G...G...",
                    "...G...G....",
                    "............",
                    "..WWWWWW....",
                    "..WAAAAWWW..",
                    "..WAAAAW.W..",
                    "..WWWWWW.W..",
                    "..WWWWWWWW..",
                    "..WWWWWW....",
                    ".DDDDDDDD...",
                    "............"
                ]
            } else {
                rows = [
                    "....G...G...",
                    "...G...G....",
                    "....G...G...",
                    "............",
                    "..WWWWWW....",
                    "..WAAAAWWW..",
                    "..WAAAAW.W..",
                    "..WWWWWW.W..",
                    "..WWWWWWWW..",
                    "..WWWWWW....",
                    ".DDDDDDDD...",
                    "............"
                ]
            }
        case 2:
            // Cozy pixel campfire
            if frame == 0 {
                rows = [
                    "......Y.....",
                    ".....YY.....",
                    "....YOOY....",
                    "....OOOO....",
                    "...OOYYOO...",
                    "...OYYYYO...",
                    "...OOYYOO...",
                    "....OOOO....",
                    "..GG....GG..",
                    "..GGGGGGGG..",
                    "...GG..GG...",
                    "............"
                ]
            } else {
                rows = [
                    ".....Y......",
                    ".......O....",
                    "....YOO.....",
                    "...OOOOY....",
                    "...OYYYYO...",
                    "..OOYYYYOO..",
                    "...OOYYOO...",
                    "....OOOO....",
                    "..GG....GG..",
                    "..GGGGGGGG..",
                    "...GG..GG...",
                    "............"
                ]
            }
        default:
            // Twinkling pixel star companion
            if frame == 0 {
                rows = [
                    ".C........C.",
                    ".....YY.....",
                    ".....YY.....",
                    "...YYYYYY...",
                    ".YYYYYYYYYY.",
                    "..YYDYYDYY..",
                    "..YYYYYYYY..",
                    "...YYAAYY...",
                    "..YYYYYYYY..",
                    "..YYY..YYY..",
                    ".YY......YY.",
                    "............"
                ]
            } else {
                rows = [
                    "....C..C....",
                    ".....YY.....",
                    "..C..YY..C..",
                    "...YYYYYY...",
                    ".YYYYYYYYYY.",
                    "..YYYYYYYY..",
                    "..YYDYYDYY..",
                    "...YYAAYY...",
                    "..YYYYYYYY..",
                    "..YYY..YYY..",
                    ".YY......YY.",
                    "............"
                ]
            }
        }
        return rows.map { Array($0) }
    }
}
