import AntennaCore
import SwiftUI

/// The Apple TV channel overlay over live video (tv-channel-overlay
/// capability; `Main`, `Main-Favorites`, `Main-FavoritesEmpty`,
/// `Main-Empty`). Groups 360 wide from the 80 pt safe edge, channels 700
/// wide, the now-and-next panel in the rest of a 1640 wide panel on the
/// overlay material, and the clock top right inside the safe area.
/// Compiles on every platform so the snapshot job renders its previews.
enum ChannelOverlay {
    /// Muted text on the focused white card (design.md deviation "Text muted on focus").
    static let mutedOnFocus = Color(red: 0x4B / 255, green: 0x55 / 255, blue: 0x63 / 255)
    static let tile = Color(red: 0x26 / 255, green: 0x34 / 255, blue: 0x4A / 255)
    static let tileOnFocus = Color(red: 0x1E / 255, green: 0x3A / 255, blue: 0x5F / 255)
    static let tileText = Color(red: 0xD7 / 255, green: 0xDE / 255, blue: 0xE8 / 255)

    /// The three columns over the scrim, with the clock at the top right.
    struct Layout<Groups: View, Channels: View, Panel: View, Clock: View>: View {
        @ViewBuilder var groups: Groups
        @ViewBuilder var channels: Channels
        @ViewBuilder var panel: Panel
        @ViewBuilder var clock: Clock

        var body: some View {
            ZStack(alignment: .topLeading) {
                HStack(spacing: 0) {
                    groups
                        .frame(width: 360)
                    Rectangle()
                        .fill(Palette.surface(0.08))
                        .frame(width: 1)
                    channels
                        .frame(width: 700)
                    panel
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
                // Leading, so the columns keep the safe edge while the panel
                // is empty, as it is when a group is picked from the group column
                // (tv-channel-overlay/the-columns-keep-the-safe-edge).
                .frame(width: 1640, alignment: .leading)
                .frame(maxHeight: .infinity)
                .background { OverlayMaterial() }
                clock
                    .padding(.top, 60)
                    .padding(.trailing, 80)
                    .frame(maxWidth: .infinity, alignment: .topTrailing)
            }
            .foregroundStyle(Palette.text)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("overlay.root")
        }
    }

    // MARK: Groups

    /// The "Groups" eyebrow, the group rows, and Search at the bottom.
    struct GroupColumn<Rows: View, Search: View>: View {
        @ViewBuilder var rows: Rows
        @ViewBuilder var search: Search

        var body: some View {
            VStack(alignment: .leading, spacing: 6) {
                Eyebrow(text: "Groups")
                    .padding(.horizontal, 16)
                    .padding(.bottom, 18)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 6) { rows }
                }
                .accessibilityIdentifier("overlay.groups")
                Spacer(minLength: 0)
                search
            }
            .padding(EdgeInsets(top: 60, leading: 80, bottom: 60, trailing: 20))
        }
    }

    /// The 20 pt uppercase muted label over a column.
    struct Eyebrow: View {
        let text: LocalizedStringResource
        @Environment(\.locale) private var locale

        var body: some View {
            Text(Words(locale)(text).uppercased(with: locale))
                .font(.boardStyle(20, weight: .semibold))
                .letterSpacing(1.5)
                .foregroundStyle(Palette.textMuted)
        }
    }

    /// How a group row looks when it does not have focus.
    enum GroupLook: Equatable, Sendable {
        case plain
        /// The group whose channels the middle column shows: 0.12 surface, weight 600.
        case selected
    }

    /// One group: optional glyph, name, and how many channels it holds.
    struct GroupRow: View {
        let title: String
        var systemImage: String?
        let count: Int
        let look: GroupLook
        let select: () -> Void

        var body: some View {
            Button(action: select) {
                HStack(spacing: 14) {
                    if let systemImage {
                        Image(systemName: systemImage)
                            .font(.boardStyle(24))
                            .accessibilityHidden(true)
                    }
                    Text(title)
                        .lineLimit(1)
                    Spacer(minLength: 12)
                    CountText(count: count)
                }
            }
            .buttonStyle(GroupStyle(look: look, size: 29))
            .accessibilityAddTraits(look == .selected ? .isSelected : [])
            .accessibilityValue(String(count))
        }
    }

    /// The Search entry at the bottom of the group column.
    struct SearchRow: View {
        let open: () -> Void

        var body: some View {
            Button(action: open) {
                HStack(spacing: 14) {
                    Image(systemName: "magnifyingglass")
                        .font(.boardStyle(24))
                        .accessibilityHidden(true)
                    Text("Search")
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(GroupStyle(look: .plain, size: 26, muted: true))
        }
    }

    private struct CountText: View {
        let count: Int
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            Text(String(count))
                .font(.boardStyle(22))
                .monospacedDigit()
                .foregroundStyle(isFocused ? ChannelOverlay.mutedOnFocus : Palette.textMuted)
        }
    }

    private struct GroupStyle: ButtonStyle {
        let look: GroupLook
        let size: CGFloat
        var muted = false

        func makeBody(configuration: Configuration) -> some View {
            GroupLabel(label: configuration.label, look: look, size: size, muted: muted)
        }
    }

    private struct GroupLabel<Label: View>: View {
        let label: Label
        let look: GroupLook
        let size: CGFloat
        let muted: Bool
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            label
                .font(.boardStyle(size, weight: isFocused || look == .selected ? .semibold : .regular))
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                .focusCard(.medium, resting: fill, restingText: muted ? Palette.textMuted : Palette.text)
        }

        private var fill: Color {
            look == .selected ? Palette.surface(0.12) : .clear
        }
    }

    // MARK: Channels

    /// The group's name over its sort order, then the rows.
    struct ChannelColumn<Rows: View>: View {
        let title: String
        let order: LocalizedStringResource
        @ViewBuilder var rows: Rows

        var body: some View {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Eyebrow(text: .verbatim(title))
                    Spacer(minLength: 12)
                    Text(order)
                        .font(.boardStyle(20))
                        .foregroundStyle(Palette.textMuted)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 18)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("overlay.channelsHeader")
                rows
            }
            .padding(.vertical, 60)
            .padding(.horizontal, 24)
        }
    }

    /// Number, logo tile, name with the programme title on the same line,
    /// the progress bar under them, and the catch-up mark at the trailing
    /// edge (design-system/channel-rows-share-one-anatomy). 92 tall, 100
    /// when focused. The name keeps its room before the title gives way.
    struct ChannelRow<Logo: View>: View {
        let number: ChannelNumber?
        let name: String
        /// The programme title or a state line such as "Loading guide…".
        let detail: String
        /// How far into the programme, 0 to 1; nil draws no bar.
        let progress: Double?
        let hasCatchUp: Bool
        /// `overlay.channel.<rowKey>`; the parts add `.logo`, `.progress`, `.catchup` and `.tile`.
        let identifier: String
        /// "TILE 1" on a channel already in a multi-view tile.
        var badge: String?
        /// The letters Search matched, on the accent tint; none in the overlay.
        var nameRanges: [Range<String.Index>] = []
        var detailRanges: [Range<String.Index>] = []
        let select: () -> Void
        @ViewBuilder var logo: Logo

        var body: some View {
            Button(action: select) {
                HStack(spacing: 20) {
                    NumberText(number: number)
                    logo
                        .frame(width: 76, height: 50)
                        .clipShape(cornerShape(.small))
                        .accessibilityIdentifier("\(identifier).logo")
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline, spacing: 16) {
                            MatchedText(text: name, ranges: nameRanges)
                                .font(.boardStyle(29))
                                .lineLimit(1)
                                .layoutPriority(1)
                            Spacer(minLength: 0)
                            DetailText(text: detail, ranges: detailRanges)
                        }
                        if let progress {
                            ProgressBar(fraction: progress)
                                .accessibilityIdentifier("\(identifier).progress")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if hasCatchUp {
                        CatchUpMark()
                            .accessibilityIdentifier("\(identifier).catchup")
                    }
                    if let badge {
                        TileBadge(text: badge)
                            .accessibilityIdentifier("\(identifier).tile")
                    }
                }
            }
            .buttonStyle(RowStyle())
        }
    }

    private struct DetailText: View {
        let text: String
        let ranges: [Range<String.Index>]
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            MatchedText(text: text, ranges: ranges)
                .font(.boardStyle(22))
                .lineLimit(1)
                .foregroundStyle(isFocused ? ChannelOverlay.mutedOnFocus : Palette.textMuted)
        }
    }

    /// The 4 pt accent bar under a row's name (design-system/a-current-programme-always-shows-its-progress).
    struct ProgressBar: View {
        @Environment(\.accent) private var accent
        let fraction: Double
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(isFocused ? Color.black.opacity(0.12) : Palette.surface(0.16))
                    Capsule().fill(accent.color)
                        .frame(width: proxy.size.width * min(1, max(0, fraction)))
                }
            }
            .frame(height: 4)
            .accessibilityElement()
            .accessibilityValue("\(Int((fraction * 100).rounded())) percent")
        }
    }

    /// The clock-with-arrow glyph for a channel with catch-up.
    private struct CatchUpMark: View {
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            Image(systemName: "clock.arrow.circlepath")
                .font(.boardStyle(24))
                .foregroundStyle(isFocused ? ChannelOverlay.mutedOnFocus : Palette.textMuted)
                .accessibilityLabel("Catch-up")
        }
    }

    private struct NumberText: View {
        let number: ChannelNumber?
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            ChannelNumberText(number)
                .font(.boardStyle(24))
                .monospacedDigit()
                .foregroundStyle(isFocused ? ChannelOverlay.mutedOnFocus : Palette.textMuted)
                .frame(width: 52, alignment: .leading)
        }
    }

    private struct RowStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            RowLabel(label: configuration.label)
        }
    }

    private struct RowLabel<Label: View>: View {
        let label: Label
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            label
                .fontWeight(isFocused ? .semibold : .regular)
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity, minHeight: isFocused ? 100 : 92, alignment: .leading)
                .focusCard(.medium)
        }
    }

    /// The tile drawn while a logo is missing, loading or failed
    /// (design-system/channels-without-a-logo-show-initials).
    struct Initials: View {
        let text: String
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            ZStack {
                isFocused ? ChannelOverlay.tileOnFocus : ChannelOverlay.tile
                Text(text)
                    .font(.boardStyle(16, weight: .bold))
                    .letterSpacing(1)
                    .foregroundStyle(isFocused ? Palette.text : ChannelOverlay.tileText)
            }
            .accessibilityValue(text)
        }
    }
}

extension ChannelOverlay {
    /// One muted line under the channel column's header, which never takes
    /// the highlight, such as "Sport One isn't responding. Select it to try
    /// again." (`TV-Overlay-NotResponding`).
    struct Notice: View {
        let text: LocalizedStringResource

        var body: some View {
            Text(text)
                .font(.boardStyle(24))
                .foregroundStyle(Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 20)
                .padding(.bottom, 18)
                .accessibilityIdentifier("overlay.notice")
        }
    }
}

// MARK: Previews

private struct PreviewRow {
    let name: String
    let detail: String
    let progress: Double?
}

private let previewRows = [
    PreviewRow(name: "Eurosport 1", detail: "Tennis: Paris Masters", progress: 0.35),
    PreviewRow(name: "Eurosport 2", detail: "Cycling highlights", progress: 0.8),
    PreviewRow(name: "Sport One", detail: "Premier League: Arsenal v Liverpool", progress: 0.78),
    PreviewRow(name: "Sport Two", detail: "No programme information", progress: nil),
    PreviewRow(name: "Arena HD", detail: "Loading guide…", progress: nil),
]

private struct OverlayPreview: View {
    var stage = Color(red: 0x1A / 255, green: 0x25 / 255, blue: 0x35 / 255)
    var notice: LocalizedStringResource?

    var body: some View {
        ZStack(alignment: .topLeading) {
            stage
            ChannelOverlay.Layout {
                ChannelOverlay.GroupColumn {
                    ChannelOverlay.GroupRow(title: "Favorites", systemImage: "star", count: 3, look: .plain) {}
                    ChannelOverlay.GroupRow(title: "All channels", count: 369, look: .plain) {}
                    ChannelOverlay.GroupRow(title: "Sport", count: 42, look: .selected) {}
                    ChannelOverlay.GroupRow(title: "News", count: 36, look: .plain) {}
                    ChannelOverlay.GroupRow(title: "Kids", count: 27, look: .plain) {}
                } search: {
                    ChannelOverlay.SearchRow {}
                }
            } channels: {
                ChannelOverlay.ChannelColumn(title: "Sport", order: "Sorted by number") {
                    if let notice {
                        ChannelOverlay.Notice(text: notice)
                    }
                    ForEach(Array(previewRows.enumerated()), id: \.offset) { index, row in
                        ChannelOverlay.ChannelRow(
                            number: ChannelNumber(major: 101 + index), name: row.name, detail: row.detail, progress: row.progress,
                            hasCatchUp: index == 2,
                            identifier: "overlay.channel.\(index)", select: {}
                        ) {
                            ChannelOverlay.Initials(text: String(row.name.prefix(2)).uppercased())
                        }
                    }
                }
            } panel: {
                EmptyView()
            } clock: {
                TVClock(date: Date(timeIntervalSince1970: 1_800_000_000))
            }
        }
    }
}

#Preview("Channel overlay, a group selected", traits: .fixedLayout(width: 1920, height: 1080)) {
    OverlayPreview()
}

#Preview("Channel overlay, launch channel not responding", traits: .fixedLayout(width: 1920, height: 1080)) {
    OverlayPreview(stage: Palette.ground, notice: "Sport One isn't responding. Select it to try again.")
}

#Preview("Channel overlay, a group selected, Arabic", traits: .fixedLayout(width: 1920, height: 1080)) {
    OverlayPreview()
        .previewLanguage(.arabic)
}

#Preview("Channel overlay, Favorites empty", traits: .fixedLayout(width: 1920, height: 1080)) {
    ZStack(alignment: .topLeading) {
        Color(red: 0x1A / 255, green: 0x25 / 255, blue: 0x35 / 255)
        ChannelOverlay.Layout {
            ChannelOverlay.GroupColumn {
                ChannelOverlay.GroupRow(title: "Favorites", systemImage: "star", count: 0, look: .selected) {}
                ChannelOverlay.GroupRow(title: "All channels", count: 12, look: .plain) {}
            } search: {
                ChannelOverlay.SearchRow {}
            }
        } channels: {
            ChannelOverlay.ChannelColumn(title: "Favorites", order: "Your order") {
                ChannelOverlay.EmptyGroup(text: "No favorites yet. Hold select on a channel to add it.")
            }
        } panel: {
            EmptyView()
        } clock: {
            TVClock(date: Date(timeIntervalSince1970: 1_800_000_000))
        }
    }
}

/// Search's highlighted text, named here because `ChannelOverlay` has a `SearchRow` of its own.
private typealias MatchedText = SearchRow.Highlighted
