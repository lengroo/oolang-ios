import QuartzCore
import UIKit

/// The app's refresh-rate request: one display link kept alive with the
/// preferred frame-rate range, so Core Animation paces the display at the
/// chosen rate. This is a hint, not a force: the system still adapts to
/// battery, thermal state and Low Power Mode (which caps at 60), and a
/// display without ProMotion is 60 no matter what. On iPhone, rates above
/// 60 also need CADisableMinimumFrameDurationOnPhone in Info.plist, or
/// Core Animation never goes past 60. The link's callback does nothing;
/// the link exists only to carry the request.
final class FrameRateManager: NSObject {
    static let shared = FrameRateManager()

    private var displayLink: CADisplayLink?

    private override init() {
        super.init()
    }

    /// Installs the display link for the stored rate, or updates the range
    /// of the one already running. Safe to call at launch and on every change.
    func apply() {
        let range: CAFrameRateRange
        if SettingsStore.shared.frameRate >= 120 {
            range = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        } else {
            range = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        }
        if let displayLink {
            displayLink.preferredFrameRateRange = range
            return
        }
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.preferredFrameRateRange = range
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    @objc private func tick() {}
}
