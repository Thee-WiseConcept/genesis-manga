import AVFoundation
import MediaPlayer
import UIKit

@MainActor
public final class VolumeButtonObserver {
    private var observation: NSKeyValueObservation?
    private var hiddenVolumeView: MPVolumeView?
    private var baselineVolume: Float = 0.5
    private var isResetting = false
    private var lastTriggerTime: TimeInterval = 0

    public init() {}

    public func start(onStep: @escaping @MainActor (Int) -> Void) {
        stop()

        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, options: [.mixWithOthers])
        try? session.setActive(true)

        baselineVolume = min(0.85, max(0.15, session.outputVolume))
        attachHiddenVolumeView()

        observation = session.observe(\.outputVolume, options: [.old, .new]) { [weak self] _, change in
            guard let oldVal = change.oldValue, let newVal = change.newValue, abs(newVal - oldVal) > 0.001 else {
                return
            }
            Task { @MainActor [weak self] in
                guard let self, !self.isResetting else { return }
                let now = Date.timeIntervalSinceReferenceDate
                guard now - self.lastTriggerTime > 0.14 else {
                    self.resetHardwareVolumeSlider()
                    return
                }
                self.lastTriggerTime = now

                // Volume Down -> next page (+1), Volume Up -> previous page (-1)
                let delta = newVal < oldVal ? 1 : -1
                onStep(delta)
                self.resetHardwareVolumeSlider()
            }
        }
    }

    public func stop() {
        observation?.invalidate()
        observation = nil
        hiddenVolumeView?.removeFromSuperview()
        hiddenVolumeView = nil
    }

    private func attachHiddenVolumeView() {
        guard hiddenVolumeView == nil,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
              let window = scene.windows.first(where: \.isKeyWindow) ?? scene.windows.first else {
            return
        }
        let view = MPVolumeView(frame: CGRect(x: -1000, y: -1000, width: 1, height: 1))
        view.alpha = 0.01
        view.isUserInteractionEnabled = false
        window.addSubview(view)
        hiddenVolumeView = view
    }

    private func resetHardwareVolumeSlider() {
        guard let slider = hiddenVolumeView?.subviews.compactMap({ $0 as? UISlider }).first else { return }
        isResetting = true
        slider.setValue(baselineVolume, animated: false)
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(120))
            self?.isResetting = false
        }
    }
}
