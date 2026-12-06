import AntennaCore
import Foundation
import Testing

@testable import AntennaTV

/// Where the channel overlay opens and how it follows a changing catalogue.
@MainActor
@Suite struct ChannelOverlayModelTests {
    let home = UUID()
    let cabin = UUID()
    let model = ChannelOverlayModel()

    private func channel(_ id: String, group: String?) -> Channel {
        Channel(id: id, name: "Channel \(id)", streamURL: URL(fileURLWithPath: "/\(id).ts"), group: group)
    }

    /// Home has Sport (s1, s2) and News (n1); Cabin has Sport (c1).
    private func catalogue(dropping: Set<String> = [], favorites: [String] = []) -> Catalogue<Int> {
        let homeChannels = [channel("s1", group: "Sport"), channel("s2", group: "Sport"), channel("n1", group: "News")]
            .filter { !dropping.contains($0.id) }
        let channels = Channel.tagged(homeChannels, sourceID: home) + Channel.tagged([channel("c1", group: "Sport")], sourceID: cabin)
        let snapshots = favorites.enumerated().map { FavoriteSnapshot<Int>(channelID: $1, sourceID: nil, sortOrder: $0) }
        return Catalogue(channels: channels, groupOrder: [:], favorites: snapshots)
    }

    private func tagged(_ id: String, in catalogue: Catalogue<Int>) throws -> Channel {
        let key = try #require(catalogue.rows(in: .all).first { $0.id == id })
        return try #require(catalogue.channel(for: key))
    }

    @Test("tv-channel-overlay/it-opens-where-the-user-left-off the playing channel is in the last group")
    func opensOnThePlayingChannel() throws {
        let all = catalogue()
        let playing = try tagged("s2", in: all)
        model.tuned(from: .named(home, "Sport"))
        #expect(model.open(all, playing: playing) == .channel(try #require(RowKey(playing))))
        #expect(model.group == .named(home, "Sport"))
    }

    // The owner had to scroll down the last group's list to find the channel playing.
    @Test("tv-channel-overlay/it-opens-where-the-user-left-off the playing channel is not in the last group")
    func opensOnThePlayingChannelInItsOwnGroup() throws {
        let all = catalogue()
        model.tuned(from: .named(home, "News"))
        let playing = try tagged("s2", in: all)
        #expect(model.open(all, playing: playing) == .channel(try #require(RowKey(playing))))
        #expect(model.group == .named(home, "Sport"))
        #expect(model.lastTuned == .named(home, "News"), "the info bar and swipes keep the last group")
    }

    @Test("tv-channel-overlay/it-opens-where-the-user-left-off the playing channel far down a large group")
    func farDownALargeGroup() throws {
        let channels = Channel.tagged((0..<2000).map { channel("h\($0)", group: "Harbour") }, sourceID: home)
        let large = Catalogue<Int>(channels: channels, groupOrder: [:], favorites: [])
        let playing = try tagged("h1500", in: large)
        model.tuned(from: .named(home, "Harbour"))
        #expect(model.open(large, playing: playing) == .channel(try #require(RowKey(playing))))
        #expect(model.entry(large, playing: playing) == RowKey(playing), "the list opens at the playing row")
        model.tuned(from: .all)
        #expect(model.open(large, playing: playing) == .channel(try #require(RowKey(playing))))
        #expect(model.group == .all)
    }

    @Test("tv-channel-overlay/it-opens-where-the-user-left-off nothing playing opens the last group at its first channel")
    func nothingPlaying() throws {
        let all = catalogue()
        model.tuned(from: .named(home, "News"))
        #expect(model.open(all, playing: nil) == .channel(try #require(RowKey(try tagged("n1", in: all)))))
        #expect(model.group == .named(home, "News"))
    }

    @Test("tv-channel-overlay/it-opens-where-the-user-left-off a cold launch opens the playing channel's own group")
    func coldLaunch() throws {
        let all = catalogue()
        let playing = try tagged("c1", in: all)
        #expect(model.open(all, playing: playing) == .channel(try #require(RowKey(playing))))
        #expect(model.group == .named(cabin, "Sport"), "the same group name in another source is a different group")
    }

    @Test("tv-channel-overlay/it-opens-where-the-user-left-off the playing channel is gone")
    func playingIsGone() throws {
        let before = catalogue()
        let playing = try tagged("s2", in: before)
        model.tuned(from: .named(home, "Sport"))
        let after = catalogue(dropping: ["s2"])
        let target = model.open(after, playing: playing)
        #expect(model.group == .all)
        #expect(target == .channel(try #require(after.rows(in: .all).first)))
    }

    @Test("tv-channel-overlay/it-opens-where-the-user-left-off no channels at all puts focus on All channels")
    func noChannels() {
        let empty = Catalogue<Int>(channels: [], groupOrder: [:], favorites: [])
        #expect(model.open(empty, playing: nil) == .group(.all))
    }

    @Test("tv-channel-overlay/every-group-with-its-size groups in order, each counted, the same name twice")
    func groupsAndCounts() {
        let all = catalogue(favorites: ["n1"])
        #expect(all.groups == [.favorites, .all, .named(home, "Sport"), .named(home, "News"), .named(cabin, "Sport")])
        #expect(all.groups.map(all.count(of:)) == [1, 4, 2, 1, 1])
        #expect(all.groups.map(\.label) == ["Favorites", "All channels", "Sport", "News", "Sport"])
        #expect(String(localized: CatalogueGroup.favorites.order) == "Your order")
        #expect(String(localized: CatalogueGroup.named(home, "Sport").order) == "Sorted by number")
    }

    @Test("tv-channel-overlay/every-group-with-its-size changes while open keep the highlight or fall back")
    func changesWhileOpen() throws {
        let before = catalogue()
        let s2 = try #require(RowKey(try tagged("s2", in: before)))
        _ = model.open(before, playing: try tagged("s2", in: before))
        #expect(
            model.catalogueChanged(catalogue(favorites: ["n1"]), focused: .channel(s2)) == .channel(s2),
            "the same channel stays highlighted")
        let without = catalogue(dropping: ["s2"])
        let first = try #require(without.rows(in: .named(home, "Sport")).first)
        #expect(model.catalogueChanged(without, focused: .channel(s2)) == .channel(first), "else the group's first channel")
        let noSport = catalogue(dropping: ["s1", "s2"])
        let moved = model.catalogueChanged(noSport, focused: .channel(s2))
        #expect(model.group == .all, "a group that is gone shows All channels")
        #expect(moved == .channel(try #require(noSport.rows(in: .all).first)))
    }

    @Test("tv-channel-overlay/picking-a-group-shows-its-channels moving to a group and entering its channels")
    func entry() throws {
        let all = catalogue()
        let playing = try tagged("s2", in: all)
        model.show(.named(home, "Sport"))
        #expect(model.entry(all, playing: playing) == RowKey(playing))
        model.show(.named(home, "News"))
        #expect(model.entry(all, playing: playing) == RowKey(try tagged("n1", in: all)))
        model.show(.favorites)
        #expect(model.entry(all, playing: playing) == nil, "an empty group leaves focus where it is")
    }

    @Test("tv-channel-overlay/picking-a-group-shows-its-channels back into a list lands on the row left, a new list on its entry")
    func target() throws {
        let all = catalogue()
        let playing = try tagged("c1", in: all)
        let s1 = try #require(RowKey(try tagged("s1", in: all)))
        let s2 = try #require(RowKey(try tagged("s2", in: all)))
        model.show(.named(home, "Sport"))
        #expect(model.target(all, playing: playing) == s1, "the first row when the group does not hold the playing channel")
        model.highlight(s2)
        model.show(.named(home, "Sport"))
        #expect(model.target(all, playing: playing) == s2, "the same group keeps its list and the row left")
        model.show(.named(home, "News"))
        model.show(.named(home, "Sport"))
        #expect(model.target(all, playing: playing) == s1, "a group shown again opens a fresh list")
        model.show(.named(cabin, "Sport"))
        #expect(model.target(all, playing: playing) == RowKey(playing))
    }

    @Test("tv-channel-overlay/empty-groups-tell-the-user-what-to-do the empty Favorites and All channels lines")
    func emptyText() {
        let all = catalogue()
        model.show(.favorites)
        #expect(model.emptyText(all).map { String(localized: $0) } == "No favorites yet. Hold select on a channel to add it.")
        model.show(.all)
        #expect(model.emptyText(all) == nil)
        let empty = Catalogue<Int>(channels: [], groupOrder: [:], favorites: [])
        _ = model.open(empty, playing: nil)
        #expect(model.group == .all)
        #expect(model.emptyText(empty).map { String(localized: $0) } == "No channels yet. Add a source in Settings.")
        #expect(model.group.label == "All channels")
        #expect(String(localized: model.group.order) == "Sorted by number")
    }

    @Test("tv-channel-overlay/now-and-next-for-the-highlighted-channel the panel follows the highlighted row of the shown group")
    func panelRow() throws {
        let all = catalogue()
        let playing = try tagged("s1", in: all)
        _ = model.open(all, playing: playing)
        #expect(model.panelRow(all) == RowKey(playing))
        let s2 = try #require(RowKey(try tagged("s2", in: all)))
        model.highlight(s2)
        #expect(model.panelRow(all) == s2)
        model.show(.favorites)
        #expect(model.panelRow(all) == nil, "an empty group leaves the panel empty")
    }

    @Test("tv-zap-bar-and-number-entry/swipe-up-and-down-to-change-channel up and down step through the current list and wrap")
    func steps() throws {
        let all = catalogue()
        let s1 = try tagged("s1", in: all)
        let s2 = try tagged("s2", in: all)
        model.tuned(from: .named(home, "Sport"))
        #expect(model.step(all, from: s1, by: 1) == s2)
        #expect(model.step(all, from: s2, by: 1) == s1, "past the end wraps to the first")
        #expect(model.step(all, from: s1, by: -1) == s2, "before the first wraps to the last")
        let c1 = try tagged("c1", in: all)
        model.tuned(from: .named(cabin, "Sport"))
        #expect(model.step(all, from: c1, by: 1) == c1, "a list of one stays on the channel")
        let n1 = try tagged("n1", in: all)
        let fromAll = model.step(all, from: n1, by: 1)
        #expect(fromAll == (try tagged("c1", in: all)), "outside the current list, All channels is stepped")
    }
}
