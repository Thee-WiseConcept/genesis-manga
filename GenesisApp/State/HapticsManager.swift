import UIKit

@MainActor
public enum Haptics {
    public static var isEnabled: Bool {
        if UserDefaults.standard.object(forKey: "genesis.hapticsEnabled") == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: "genesis.hapticsEnabled")
    }

    public static func pageTurn() {
        guard isEnabled else { return }
        let gen = UIImpactFeedbackGenerator(style: .soft)
        gen.prepare()
        gen.impactOccurred(intensity: 0.45)
    }

    public static func selection() {
        guard isEnabled else { return }
        let gen = UISelectionFeedbackGenerator()
        gen.prepare()
        gen.selectionChanged()
    }

    public static func lightTap() {
        guard isEnabled else { return }
        let gen = UIImpactFeedbackGenerator(style: .light)
        gen.prepare()
        gen.impactOccurred(intensity: 0.65)
    }

    public static func chapterTurn() {
        guard isEnabled else { return }
        let gen = UIImpactFeedbackGenerator(style: .medium)
        gen.prepare()
        gen.impactOccurred(intensity: 0.6)
    }

    public static func success() {
        guard isEnabled else { return }
        let gen = UINotificationFeedbackGenerator()
        gen.prepare()
        gen.notificationOccurred(.success)
    }
}
