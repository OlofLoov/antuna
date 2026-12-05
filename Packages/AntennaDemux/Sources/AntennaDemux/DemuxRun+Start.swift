import CoreMedia
import Foundation

// MARK: When a run starts

extension DemuxRun {
    /// How far past the first picture the sound must be queued before the
    /// run starts, so the sound that follows reaches the renderer ahead of
    /// its time when the bytes come at the pace they play.
    static let soundLead = CMTime(value: 1, timescale: 2)
    /// How far the stream may read past the first picture, by decode time,
    /// waiting for `soundLead` of sound. A channel whose sound is muxed
    /// further behind its pictures, or never comes, starts after this.
    static let soundWait = CMTime(value: 3, timescale: 2)

    /// Whether the sound to play with the first picture is queued. A
    /// broadcast muxer sends sound up to a second after the pictures it
    /// plays with, so on a live channel read at the pace it plays, a clock
    /// started at the first picture would run ahead of the sound for good
    /// (playback-engine/sound-and-picture-start-in-step).
    func soundCaughtUp(_ packet: DemuxedPacket, _ prepared: Prepared, _ state: PumpState) -> Bool {
        guard waitsForSound, prepared.video != nil, let start = state.startTime, state.sound.flatMap({ prepared.sounds[$0] }) != nil
        else { return true }
        if let queued = state.soundQueuedTo, queued >= CMTimeAdd(start, Self.soundLead) { return true }
        // A sound frame after the first in its PES packet has no time.
        return packet.decodeTime.isNumeric && CMTimeSubtract(packet.decodeTime, start) >= Self.soundWait
    }
}
