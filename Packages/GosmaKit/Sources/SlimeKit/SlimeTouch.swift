import SwiftUI

/// A finger on the screen, whether or not it holds a slime.
struct Touch {
    let start: Date
    var notches = StretchNotches()
}

/// Turns a pull into separate notches: by distance, never by time, and no quicker than a hand can tell apart.
struct StretchNotches {
    static let size = 0.07
    static let pause = 0.04

    /// Starts a notch out, so a poke that slips a little has none.
    private var mark = Self.size
    private var last = Date.distantPast

    /// Returns whether the goo just reached another notch. Going back in is silent, and trembling in place too.
    mutating func pass(_ stretch: Double, at date: Date) -> Bool {
        mark = min(mark, stretch + Self.size)
        guard stretch >= mark + Self.size, date.timeIntervalSince(last) >= Self.pause else { return false }
        mark = stretch
        last = date
        return true
    }
}

/// Slimes on screen that a finger can play with. Points and distances are in view coordinates.
protocol TouchableSlimes: AnyObject {
    var size: CGSize { get set }
    var touch: Touch? { get set }
    /// How far the held slime is pulled out, or nil when none is.
    var stretch: Double? { get }

    func grab(at point: CGPoint)
    func pull(by translation: CGSize)
    func poke()
    func release()
}

/// What a finger does to the slimes, each returning what is worth telling about it. Nothing, if it holds none.
extension TouchableSlimes {
    func drag(from start: CGPoint, by translation: CGSize, at date: Date) -> SlimeCue? {
        let isNew = touch == nil
        if isNew {
            touch = Touch(start: date)
            grab(at: start)
        }
        pull(by: translation)
        guard let stretch else { return nil }
        if isNew { return .grabbed }
        return touch?.notches.pass(stretch, at: date) == true ? .stretched(stretch) : nil
    }

    /// A poke is brief and in one place. Anything else was a pull.
    func finishTouch(translation: CGSize, at date: Date) -> SlimeCue? {
        defer { endTouch() }
        guard let touch, let stretch else { return nil }
        guard date.timeIntervalSince(touch.start) < 0.35, Vec(translation.width, translation.height).length < 10 else {
            return .released(stretch)
        }
        poke()
        return .poked
    }

    /// For a touch that came to nothing, such as one that turned into scrolling.
    func endTouch() {
        touch = nil
        release()
    }
}

/// Lets a finger poke and pull the slimes without getting in the way of a scroll view around them.
struct SlimeTouch: ViewModifier {
    private let slimes: any TouchableSlimes
    private let isEnabled: Bool
    @Environment(\.slimeListener) private var listener

    init(_ slimes: any TouchableSlimes, isEnabled: Bool = true) {
        self.slimes = slimes
        self.isEnabled = isEnabled
    }

    func body(content: Content) -> some View {
        content
            .contentShape(.rect)
            .onGeometryChange(for: CGSize.self, of: \.size) { slimes.size = $0 }
        #if canImport(UIKit)
            .gesture(FingerGesture(slimes: slimes, isEnabled: isEnabled, listener: listener))
        #endif
    }
}

#if canImport(UIKit)
/// A `DragGesture` that starts on touch would keep a scroll view around it from ever scrolling.
/// This one shares the finger, and lets go of the slime once the screen moves.
private struct FingerGesture: UIGestureRecognizerRepresentable {
    let slimes: any TouchableSlimes
    let isEnabled: Bool
    let listener: (any SlimeListener)?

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
        var cue: SlimeCue?
        switch recognizer.state {
        case .began, .changed:
            if touch.isScrolling {
                slimes.endTouch()
                // Drops the finger until it comes down again.
                recognizer.isEnabled = false
                recognizer.isEnabled = true
            } else {
                cue = slimes.drag(from: touch.start, by: translation, at: .now)
            }
        case .ended:
            cue = slimes.finishTouch(translation: translation, at: .now)
        default:
            slimes.endTouch()
        }
        if let cue { listener?.hear(cue) }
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
