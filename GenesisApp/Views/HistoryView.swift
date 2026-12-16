import GenesisCore
import SwiftUI

public struct HistoryView: View {
    @Environment(AppStore.self) private var store

    public init() {}

    private var totalSeconds: Int {
        let sessionSec = store.sessions.reduce(0) { $0 + $1.activeSeconds }
        if sessionSec > 0 { return sessionSec }
        return Int(store.allManga.reduce(0.0) { $0 + $1.totalMinutesRead * 60.0 })
    }

    private var totalHoursText: String {
        let mins = totalSeconds / 60
        let h = mins / 60
        let m = mins % 60
        return "\(h)h \(m)m"
    }

    private var totalPagesRead: Int {
        store.sessions.reduce(0) { $0 + $1.pagesRead }
    }

    private var topSeries: MangaRecord? {
        store.visibleManga.max { $0.totalMinutesRead < $1.totalMinutesRead }
    }

    public var body: some View {
        let p = store.palette
        let mangaById = Dictionary(uniqueKeysWithValues: store.allManga.map { ($0.id, $0) })

        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                Text("History")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(p.text)
                    .padding(.top, 10)

                // Monthly Recap Collage Card
                VStack(alignment: .leading, spacing: 0) {
                    ZStack(alignment: .bottomLeading) {
                        HStack(spacing: 2) {
                            ForEach(Array(store.visibleManga.prefix(5))) { item in
                                CoverView(manga: item, blurred: store.isBlurred(item), cornerRadius: 0)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        .frame(height: 88)
                        .clipped()

                        Text(Date.now.formatted(.dateTime.month(.wide).year()))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.black.opacity(0.75), in: Capsule())
                            .padding(10)
                    }

                    HStack {
                        Text("\(totalPagesRead) pages")
                            .font(.headline.weight(.bold).monospacedDigit())
                            .foregroundStyle(p.text)
                        Text("· \(totalHoursText) · \(store.sessions.count) sessions")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(p.textMuted)
                    }
                    .padding(14)
                }
                .background(p.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))

                // Streak Banner
                HStack(spacing: 12) {
                    Image(systemName: "flame.fill")
                        .font(.title3)
                        .foregroundStyle(p.actionText)
                        .frame(width: 40, height: 40)
                        .background(p.actionSoft, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        let activeDays = Set(store.sessions.map(\.localDay)).count
                        Text("\(activeDays)-day reading streak")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(p.text)
                        Text("Active reading time tracked automatically in GRDB")
                            .font(.caption)
                            .foregroundStyle(p.textMuted)
                    }
                    Spacer()
                }
                .padding(14)
                .background(p.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))

                // Asymmetric Stats Bento
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Time read")
                            .font(.caption)
                            .foregroundStyle(p.textMuted)
                        Text(totalHoursText)
                            .font(.title2.weight(.bold).monospacedDigit())
                            .foregroundStyle(p.text)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .background(p.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))

                    if let top = topSeries {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Most read")
                                .font(.caption)
                                .foregroundStyle(p.textMuted)
                            Text(top.title)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(p.text)
                                .lineLimit(1)
                            Text(String(format: "%.1f hrs", top.hoursRead))
                                .font(.caption.weight(.bold).monospacedDigit())
                                .foregroundStyle(p.actionText)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .background(p.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))
                        .contentShape(Rectangle())
                        .onTapGesture { store.detailManga = top }
                    }
                }
                .frame(height: 98)

                // Reading History Timeline
                Text("Reading History")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(p.text)
                    .padding(.top, 4)

                if store.sessions.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "clock")
                            .font(.title2)
                            .foregroundStyle(p.textMuted)
                        Text("No reading history yet")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(p.textMuted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 36)
                    .background(p.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))
                } else {
                    ForEach(store.sessions.prefix(20)) { sess in
                        if let target = mangaById[sess.mangaId], !(store.nsfwMode == .hide && target.isNSFW) {
                            Button {
                                store.openReader(for: target)
                            } label: {
                                HStack(spacing: 12) {
                                    CoverView(manga: target, blurred: store.isBlurred(target), cornerRadius: 8)
                                        .frame(width: 44, height: 64)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(target.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(p.text)
                                            .lineLimit(1)
                                            .blur(radius: store.isBlurred(target) ? 5 : 0)
                                        Text("\(sess.localDay) · \(max(1, sess.activeSeconds / 60))m read · \(sess.origin)")
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(p.textMuted)
                                    }
                                    Spacer()
                                    Image(systemName: "play.fill")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(p.actionText)
                                        .frame(width: 32, height: 32)
                                        .background(p.actionSoft, in: Circle())
                                }
                                .padding(10)
                                .background(p.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(p.cardRim, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 165)
        }
    }
}
