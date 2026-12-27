import AntennaCore
import Testing

@Suite struct PlaybackFailureTests {
    @Test(
        "session-restore-and-recently-watched/a-channel-that-fails-at-launch-gives-way-to-the-list only offline and login failures are not the channel's"
    )
    func aboutTheChannel() {
        let channel: [PlaybackFailure] = [
            .unreachable, .secureConnectionFailed, .notFound, .serverBusy, .serverError, .refused(status: 410), .timedOut,
            .stoppedSendingData, .unreadable, .cannotDecode(codec: "VC-1"), .noDecoderFree,
        ]
        for failure in channel { #expect(failure.isAboutTheChannel, "\(failure)") }
        for failure in [PlaybackFailure.offline, .loginNotOnDevice, .notAllowed] { #expect(!failure.isAboutTheChannel, "\(failure)") }
    }
}
