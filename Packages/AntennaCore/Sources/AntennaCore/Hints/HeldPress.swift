/// A Siri Remote press that a hold already acted on. On Apple TV the
/// release of a held select still reaches the button as a click, so a
/// control that does one thing on a click and another on a hold would do
/// both (tvos-shell/one-press-does-one-thing). The hold marks the press;
/// the click that ends it reads the mark and does nothing.
public struct HeldPress: Sendable {
    /// How long after the hold a click still counts as its release.
    public static let releaseWindow = Duration.milliseconds(1500)

    private var heldAt: ContinuousClock.Instant?
    private let remembersUntilRelease: Bool

    /// With `remembersUntilRelease`, the click that ends a hold is its
    /// release however long the hold lasted, for a control whose release
    /// always reaches it as a click. Otherwise only a click within
    /// `releaseWindow` of the hold is.
    public init(remembersUntilRelease: Bool = false) {
        self.remembersUntilRelease = remembersUntilRelease
    }

    /// A hold of the press acted at `now`.
    public mutating func held(at now: ContinuousClock.Instant = .now) {
        heldAt = now
    }

    /// True once, for the click that ends a hold. Any later click, or one
    /// past the release window when the press does not remember until its
    /// release, is a click of its own.
    public mutating func takeRelease(at now: ContinuousClock.Instant = .now) -> Bool {
        defer { heldAt = nil }
        guard let heldAt else { return false }
        return remembersUntilRelease || now - heldAt < Self.releaseWindow
    }
}
