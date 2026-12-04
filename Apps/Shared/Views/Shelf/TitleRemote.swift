#if os(tvOS)
    import SwiftUI
    import UIKit

    /// Clicks left and right and slides on the Siri Remote while a movie or
    /// episode plays, seen by recognizers on the window
    /// (player-controls-and-playback-errors/move-around-in-a-movie-or-episode).
    /// SwiftUI's move command cannot tell a click from a swipe, and here a
    /// click skips while a slide moves the target. Holding left or right
    /// starts a scan; a held press is never also a click
    /// (player-controls-and-playback-errors/fast-forward-and-rewind-in-a-movie-or-episode).
    /// `active` is false while the audio and subtitles panel is open, so the
    /// remote moves focus there as usual.
    struct TitleRemote: UIViewRepresentable {
        let active: Bool
        /// A click on the right of the touch surface, or on its left. The
        /// caller turns the side into a direction with `isTrailing(right:)`.
        let click: (_ right: Bool) -> Void
        /// Left or right held half a second, on the same side as `click`.
        let held: (_ right: Bool) -> Void
        let slideBegan: () -> Void
        /// How far the finger moved since it came down, as a share of the
        /// surface's width, positive to the right.
        let slid: (_ share: Double) -> Void
        let slideEnded: () -> Void

        func makeCoordinator() -> Coordinator { Coordinator() }

        func makeUIView(context: Context) -> WindowWatcher {
            let view = WindowWatcher()
            view.isUserInteractionEnabled = false
            view.attached = { window in context.coordinator.attach(to: window) }
            return view
        }

        func updateUIView(_ view: WindowWatcher, context: Context) {
            let coordinator = context.coordinator
            coordinator.active = active
            coordinator.click = click
            coordinator.held = held
            coordinator.slideBegan = slideBegan
            coordinator.slid = slid
            coordinator.slideEnded = slideEnded
        }

        static func dismantleUIView(_ view: WindowWatcher, coordinator: Coordinator) {
            coordinator.detach()
        }

        final class WindowWatcher: UIView {
            var attached: ((UIWindow?) -> Void)?

            override func didMoveToWindow() {
                super.didMoveToWindow()
                attached?(window)
            }
        }

        @MainActor
        final class Coordinator: NSObject, UIGestureRecognizerDelegate {
            var active = false
            var click: (Bool) -> Void = { _ in }
            var held: (Bool) -> Void = { _ in }
            var slideBegan: () -> Void = {}
            var slid: (Double) -> Void = { _ in }
            var slideEnded: () -> Void = {}
            private let left = UITapGestureRecognizer()
            private let right = UITapGestureRecognizer()
            private let leftHold = UILongPressGestureRecognizer()
            private let rightHold = UILongPressGestureRecognizer()
            private let pan = UIPanGestureRecognizer()
            private weak var window: UIWindow?

            override init() {
                super.init()
                left.allowedPressTypes = [NSNumber(value: UIPress.PressType.leftArrow.rawValue)]
                right.allowedPressTypes = [NSNumber(value: UIPress.PressType.rightArrow.rawValue)]
                leftHold.allowedPressTypes = left.allowedPressTypes
                rightHold.allowedPressTypes = right.allowedPressTypes
                pan.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.indirect.rawValue)]
                for recognizer in recognizers {
                    recognizer.cancelsTouchesInView = false
                    recognizer.delegate = self
                }
                for hold in [leftHold, rightHold] {
                    hold.minimumPressDuration = 0.5
                    hold.allowedTouchTypes = []
                    hold.addTarget(self, action: #selector(heldDown(_:)))
                }
                // A click is a press let go before the hold: a held press does not skip as well.
                left.require(toFail: leftHold)
                right.require(toFail: rightHold)
                left.addTarget(self, action: #selector(clicked(_:)))
                right.addTarget(self, action: #selector(clicked(_:)))
                pan.addTarget(self, action: #selector(panned(_:)))
            }

            func attach(to window: UIWindow?) {
                guard window !== self.window else { return }
                detach()
                self.window = window
                for recognizer in recognizers { window?.addGestureRecognizer(recognizer) }
            }

            func detach() {
                for recognizer in recognizers { recognizer.view?.removeGestureRecognizer(recognizer) }
                window = nil
            }

            private var recognizers: [UIGestureRecognizer] { [left, right, leftHold, rightHold, pan] }

            nonisolated func gestureRecognizer(
                _ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
            ) -> Bool {
                true
            }

            @objc private func clicked(_ recognizer: UITapGestureRecognizer) {
                guard active, recognizer.state == .ended else { return }
                click(recognizer === right)
            }

            @objc private func heldDown(_ recognizer: UILongPressGestureRecognizer) {
                guard active, recognizer.state == .began else { return }
                held(recognizer === rightHold)
            }

            @objc private func panned(_ recognizer: UIPanGestureRecognizer) {
                guard active || recognizer.state != .began, let view = recognizer.view else { return }
                switch recognizer.state {
                case .began:
                    slideBegan()
                case .changed:
                    slid(recognizer.translation(in: view).x / max(1, view.bounds.width))
                case .ended, .cancelled, .failed:
                    slideEnded()
                default:
                    break
                }
            }
        }
    }
#endif
