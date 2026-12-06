import AntennaCore
import Foundation
import Testing

@testable import Antenna

#if os(iOS) || os(macOS)
    /// The row Live's list opens at on iPhone, iPad and Mac.
    @MainActor
    @Suite struct LivePlayingRowTests {
        let live: LiveModel

        /// News holds n1; Harbour holds h1 to h800.
        init() async throws {
            let harbour = (1...800).map { number in
                Channel(id: "h\(number)", name: "Harbour \(number)", streamURL: URL(fileURLWithPath: "/h\(number).ts"), group: "Harbour")
            }
            let channels = [Channel(id: "n1", name: "News One", streamURL: URL(fileURLWithPath: "/n1.ts"), group: "News")] + harbour
            live = LiveModel(
                .init(
                    engine: UITestingLive.Engine(log: nil), load: { _ in Playlist(channels: channels) }, hasLogin: { _ in true },
                    guide: nil, programmes: UITestingLive.guide))
            live.sourcesChanged([SourceDescriptor(id: UUID(), name: "Home", kind: .m3u, url: URL(fileURLWithPath: "/home.m3u"))])
            await live.settled()
        }

        private func channel(_ name: String) throws -> Channel {
            try #require(live.channels.first { $0.name == name })
        }

        private func group(_ name: String) throws -> CatalogueGroup {
            try #require(live.catalogue.groups.first { live.catalogue.label(of: $0) == name })
        }

        // The list opened at its top, and the owner scrolled down the whole list to find the channel playing.
        @Test("live-tv-on-iphone-ipad-mac/pick-a-group the list opens on the playing channel far down the group")
        func opensOnThePlayingChannel() throws {
            #expect(live.playingRow == nil, "nothing playing opens at the top")
            let playing = try channel("Harbour 700")
            live.pick(playing)
            live.show(try group("Harbour"))
            #expect(live.playingRow == RowKey(playing))
            live.show(.all)
            #expect(live.playingRow == RowKey(playing))
        }

        @Test("live-tv-on-iphone-ipad-mac/pick-a-group a group without the playing channel opens at its top")
        func otherGroupOpensAtTheTop() throws {
            live.pick(try channel("Harbour 700"))
            live.show(try group("News"))
            #expect(live.playingRow == nil)
            live.show(try group("Harbour"))
            live.filter = "Harbour 1"
            #expect(live.playingRow == nil, "a filter that hides the channel opens at the top")
        }
    }
#endif
