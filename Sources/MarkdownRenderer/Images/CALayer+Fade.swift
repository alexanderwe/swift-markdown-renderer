#if !os(watchOS)
import QuartzCore

extension CALayer {
    static let fadeDuration = Duration.milliseconds(250)

    /// Shows an image that has arrived later than the text around it.
    func fadeIn() {
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = 0
        animation.duration = Self.fadeDuration / .seconds(1)
        animation.timingFunction = CAMediaTimingFunction(name: .easeOut)
        add(animation, forKey: "fadeIn")
    }
}
#endif
