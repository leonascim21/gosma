import SwiftUI

/// Slimes on screen that a finger can play with. Points and distances are in view coordinates.
protocol TouchableSlimes: AnyObject {
    var size: CGSize { get set }
    /// When the finger now on screen came down.
    var touchStart: Date? { get set }

    func grab(at point: CGPoint)
    func pull(by translation: CGSize)
    /// Returns whether there was a slime under the finger.
    func poke() -> Bool
    func release()
}

extension TouchableSlimes {
    func drag(from start: CGPoint, by translation: CGSize, at date: Date) {
        if touchStart == nil {
            touchStart = date
            grab(at: start)
        }
        pull(by: translation)
    }

    /// Returns whether it was a poke: brief, in one place and on a slime.
    func finishTouch(translation: CGSize, at date: Date) -> Bool {
        defer { endTouch() }
        guard let touchStart, date.timeIntervalSince(touchStart) < 0.35,
              Vec(translation.width, translation.height).length < 10 else { return false }
        return poke()
    }

    func endTouch() {
        touchStart = nil
        release()
    }
}

/// Lets a finger poke and pull the slimes without getting in the way of a scroll view around them.
struct SlimeTouch: ViewModifier {
    private let slimes: any TouchableSlimes
    private let isEnabled: Bool
    @State private var pokes = 0

    init(_ slimes: any TouchableSlimes, isEnabled: Bool = true) {
        self.slimes = slimes
        self.isEnabled = isEnabled
    }

    func body(content: Content) -> some View {
        content
            .contentShape(.rect)
            .onGeometryChange(for: CGSize.self, of: \.size) { slimes.size = $0 }
        #if canImport(UIKit)
            .gesture(FingerGesture(slimes: slimes, isEnabled: isEnabled) { pokes += 1 })
        #endif
            .sensoryFeedback(.impact(flexibility: .soft), trigger: pokes)
    }
}

#if canImport(UIKit)
/// A `DragGesture` that starts on touch would keep a scroll view around it from ever scrolling.
/// This one shares the finger, and lets go of the slime once the screen moves.
private struct FingerGesture: UIGestureRecognizerRepresentable {
    let slimes: any TouchableSlimes
    let isEnabled: Bool
    let onPoke: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = 0
        recognizer.allowableMovement = .greatestFiniteMagnitude
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        recognizer.isEnabled = isEnabled
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let finger = context.converter.localLocation, touch = context.coordinator
        if recognizer.state == .began { touch.start = finger }
        let translation = CGSize(width: finger.x - touch.start.x, height: finger.y - touch.start.y)
        switch recognizer.state {
        case .began, .changed:
            if touch.isScrolling {
                slimes.endTouch()
                // Drops the finger until it comes down again.
                recognizer.isEnabled = false
                recognizer.isEnabled = true
            } else {
                slimes.drag(from: touch.start, by: translation, at: .now)
            }
        case .ended:
            if slimes.finishTouch(translation: translation, at: .now) { onPoke() }
        default:
            slimes.endTouch()
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var start = CGPoint.zero
        private weak var scrolling: UIPanGestureRecognizer?

        var isScrolling: Bool { scrolling?.state == .began || scrolling?.state == .changed }

        func gestureRecognizer(
            _ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool {
            guard let scrollView = other.view as? UIScrollView, other === scrollView.panGestureRecognizer else { return false }
            scrolling = scrollView.panGestureRecognizer
            return true
        }
    }
}
#endif
