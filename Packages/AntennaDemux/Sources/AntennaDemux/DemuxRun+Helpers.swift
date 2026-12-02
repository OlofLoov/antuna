import AntennaCore
import CoreMedia
import Foundation

extension DemuxRun {
    /// The builder's stream under the codec name the stream turned out to carry.
    static func named(_ builder: SampleBuilder) -> DemuxedStream {
        let stream = builder.stream
        return DemuxedStream(
            index: stream.index, kind: stream.kind, codec: builder.codecName, extradata: stream.extradata, width: stream.width,
            height: stream.height, sampleRate: stream.sampleRate, channels: stream.channels, interlaced: stream.interlaced,
            language: stream.language, frameRate: stream.frameRate, isDefault: stream.isDefault, title: stream.title,
            isForced: stream.isForced, isAudioDescription: stream.isAudioDescription)
    }

    /// Why a stream whose video has no builder cannot play here. AV1 or VP9
    /// with no hardware decoder in MP4 or QuickTime goes to Apple's player,
    /// which fails with the codec named when it cannot decode it either
    /// (playback-engine/av1-and-vp9-play-where-the-device-decodes-them).
    /// A picture whose configuration is broken cannot be read, whatever
    /// the device (playback-engine/hevc-plays-wherever-the-device-decodes-it).
    static func undecodable(video codec: String, format: String, error: (any Error)? = nil) -> any Error {
        if error as? SampleBuilder.BuildError == .malformed { return PlaybackFailure.unreadable }
        if SampleBuilder.hardwareOnlyCodecs.contains(codec), format.contains("mp4") { return EngineHandoff.toSystemPlayer }
        return PlaybackFailure.cannotDecode(codec: codec)
    }

    /// Channel count from the sound buffers built so far.
    static func channels(_ builder: SampleBuilder) -> Int? {
        builder.formatDescription.flatMap(CMAudioFormatDescriptionGetStreamBasicDescription).map { Int($0.pointee.mChannelsPerFrame) }
    }

    /// Pictures of MPEG-2 can be interlaced frame by frame; H.264 only when
    /// its SPS allows fields, and then VideoToolbox decodes it first.
    static func fieldPictures(for builder: SampleBuilder, keyframe: DemuxedPacket) -> FieldPictures? {
        if builder.codecName == "mpeg2video" { return FieldPictures(decoder: nil) }
        guard builder.codecName == "h264" else { return nil }
        let sps = SampleBuilder.nalUnits(annexB: keyframe.data).first { SampleBuilder.h264Type($0) == 7 }
        guard let sps, SampleBuilder.h264IsInterlaced(sps: sps) == true else { return nil }
        _ = try? builder.sampleBuffer(for: keyframe)
        guard let format = builder.formatDescription, let decoder = try? VideoDecoder(format: format) else { return nil }
        return FieldPictures(decoder: decoder, isInterlacedBySPS: true)
    }

    /// FFmpeg over `bytes`, free to jump in them when the server allows it.
    /// A film whose container gives no length (MPEG-TS) gets one measured
    /// from its two ends, so it can skip and resume; live TV never does.
    static func demuxer(over bytes: any DemuxBytes, options: PlaybackOptions) throws -> Demuxer {
        try Demuxer(
            read: { bytes.read(into: $0, count: $1) }, seek: bytes.canSeek ? seeker(bytes) : nil,
            measuresLength: options.isLive == false)
    }

    /// FFmpeg's seek callback over `bytes`: SEEK_SET, SEEK_CUR and SEEK_END
    /// move, and AVSEEK_SIZE asks for the length.
    static func seeker(_ bytes: any DemuxBytes) -> Demuxer.Seek {
        { offset, whence in
            if whence & 0x10000 != 0 { return Int64(bytes.length ?? -1) }  // AVSEEK_SIZE
            let base: Int
            switch whence & 0x3 {
            case 0: base = 0
            case 1: base = bytes.position
            case 2: base = bytes.length ?? -1
            default: return -1
            }
            guard base >= 0 else { return -1 }
            let target = base + Int(offset)
            return bytes.seek(to: target) ? Int64(target) : -1
        }
    }
}

/// Calls a result handler at most once, from any thread.
final class Once<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var handler: (@Sendable (Value) -> Void)?

    init(_ handler: @escaping @Sendable (Value) -> Void) {
        self.handler = handler
    }

    @Sendable func call(_ value: Value) {
        let handler = lock.withLock {
            defer { self.handler = nil }
            return self.handler
        }
        handler?(value)
    }
}
