import CoreMedia
import Foundation

// MARK: Pictures

extension DemuxRun {
    /// Sound held this long with not one packet of the listed picture
    /// starts the stream with sound only, as an off-air channel or a radio
    /// channel that lists a picture needs
    /// (playback-engine/every-common-stream-type-plays).
    static let pictureWait = CMTime(value: 2, timescale: 1)

    /// Drops the picture stream and queues the sound held for it, when the
    /// sound held spans `pictureWait` and the picture stream has sent
    /// nothing. A picture stream that sends packets but no keyframe yet is
    /// waited for. Returns false once the feed is closed.
    func startWithoutPicture(_ prepared: inout Prepared, _ state: inout PumpState) -> Bool {
        guard prepared.video != nil, state.startTime == nil, !state.sawVideoPacket, let first = state.heldSound.first,
            let last = state.heldSound.last,
            CMTimeSubtract(CMSampleBufferGetPresentationTimeStamp(last), CMSampleBufferGetPresentationTimeStamp(first)) >= Self.pictureWait
        else { return true }
        prepared.video = nil
        state.fields = nil
        state.startTime = CMSampleBufferGetPresentationTimeStamp(first)
        let held = state.heldSound
        state.heldSound = []
        for buffer in held {
            state.soundQueuedTo = CMTimeAdd(CMSampleBufferGetPresentationTimeStamp(buffer), CMSampleBufferGetDuration(buffer))
            guard audioFeed.push(buffer) else { return false }
        }
        return true
    }

    /// Queues the pictures of one video packet, or drops it: while the run
    /// waits for a keyframe, when FFmpeg marks it damaged, and when it leads
    /// the keyframe the pictures started at. Returns false once the feed is
    /// closed.
    func takeVideo(_ packet: DemuxedPacket, builder: SampleBuilder, _ state: inout PumpState) -> Bool {
        if takeKeyframeRequest() { waitForKeyframe(nil, &state) }
        if packet.isCorrupt {
            waitForKeyframe("lost video data", &state)
            return true
        }
        if !state.sawKeyframe, !packet.isKeyframe { return true }
        if Self.isLeading(packet, &state) { return true }
        if packet.isKeyframe, state.startTime != nil { state.target = nil }
        state.sawKeyframe = true
        if !state.fieldsDecided {
            state.fieldsDecided = true
            state.fields = Self.fieldPictures(for: builder, keyframe: packet)
        }
        let buffers = (try? builder.sampleBuffers(for: packet)) ?? []
        guard decoderFound(builder, &state) else { return false }
        for buffer in buffers {
            let shown = (try? state.fields?.buffers(from: buffer)) ?? [buffer]
            for picture in shown {
                if let target = state.target, Self.ends(picture, by: target) {
                    guard hide(picture) else { return false }
                    continue
                }
                guard takePicture(picture, &state) else { return false }
            }
        }
        if packet.isKeyframe, state.announced { notePicture(builder, at: packet.presentationTime, &state) }
        return true
    }

    /// How far past a film's target its first picture shown may be and
    /// still start the clock at the target: a picture that covers the
    /// target can come later in decode order than one after it.
    static let reorderReach = CMTime(value: 1, timescale: 2)

    /// The time a run starts at: the target of a film's saved time or skip
    /// when the first picture shown, or the first sound, is within
    /// `reorderReach` of it, the first one's own time otherwise.
    static func startTime(first: CMTime, target: CMTime?) -> CMTime {
        guard let target, first.isNumeric, CMTimeSubtract(first, target) <= reorderReach else { return first }
        return target
    }

    /// Whether `picture` is over by `target`, so the viewer never sees it.
    static func ends(_ picture: CMSampleBuffer, by target: CMTime) -> Bool {
        let time = CMSampleBufferGetPresentationTimeStamp(picture)
        guard time.isNumeric else { return false }
        let duration = CMSampleBufferGetDuration(picture)
        return CMTimeAdd(time, duration.isNumeric ? duration : .zero) <= target
    }

    /// Queues a compressed picture marked not to be shown, so the renderer
    /// decodes it for the pictures that refer to it; drops a decoded one.
    /// Returns false once the feed is closed.
    func hide(_ picture: CMSampleBuffer) -> Bool {
        guard CMSampleBufferGetImageBuffer(picture) == nil else { return true }
        guard let attachments = CMSampleBufferGetSampleAttachmentsArray(picture, createIfNecessary: true),
            CFArrayGetCount(attachments) > 0
        else { return true }
        let first = unsafeBitCast(CFArrayGetValueAtIndex(attachments, 0), to: CFMutableDictionary.self)
        CFDictionarySetValue(
            first, Unmanaged.passUnretained(kCMSampleAttachmentKey_DoNotDisplay).toOpaque(),
            Unmanaged.passUnretained(kCFBooleanTrue).toOpaque())
        return videoFeed.push(picture)
    }

    /// False, with `state.undecodable` set, when the builder made a new
    /// picture format VideoToolbox has no decoder for
    /// (playback-engine/hevc-plays-wherever-the-device-decodes-it).
    func decoderFound(_ builder: SampleBuilder, _ state: inout PumpState) -> Bool {
        guard let format = builder.formatDescription, format !== state.checkedFormat else { return true }
        state.checkedFormat = format
        guard let codec = SampleBuilder.decoderMissing(for: format) else { return true }
        state.undecodable = .cannotDecode(codec: codec)
        return false
    }

    /// Drops pictures until the next keyframe: a picture that refers to a
    /// damaged or missing one decodes to green or smeared blocks
    /// (playback-engine/undecodable-pictures-are-not-shown). The last
    /// picture stays on screen until then.
    func waitForKeyframe(_ reason: String?, _ state: inout PumpState) {
        if state.sawKeyframe, let reason { pictureDropped?(reason) }
        state.sawKeyframe = false
        state.startKeyframe = nil
    }

    /// Whether `packet` is a picture that leads the keyframe the picture
    /// started at: decoded after it but shown before it, as the RASL pictures
    /// after an HEVC CRA and the B-frames after an open-GOP H.264 keyframe
    /// are. They may refer to pictures before the keyframe, which were never
    /// read, and decode to green or broken pictures
    /// (playback-engine/undecodable-pictures-are-not-shown).
    static func isLeading(_ packet: DemuxedPacket, _ state: inout PumpState) -> Bool {
        if packet.isKeyframe {
            state.startKeyframe = state.sawKeyframe ? nil : packet.presentationTime
            return false
        }
        guard let start = state.startKeyframe, start.isNumeric, packet.presentationTime.isNumeric else { return false }
        return packet.presentationTime < start
    }

    /// Reports the picture's new size or dynamic range when a keyframe changes them.
    func notePicture(_ builder: SampleBuilder, at time: CMTime, _ state: inout PumpState) {
        guard let format = builder.formatDescription, format.mediaType == .video else { return }
        let size = CMVideoFormatDescriptionGetDimensions(format)
        let range = SampleBuilder.dynamicRange(of: format)
        if let last = state.picture, last.size.width == size.width, last.size.height == size.height, last.range == range { return }
        state.picture = (size, range)
        pictureChanged?(PictureChange(time: time, size: size, dynamicRange: range, format: format))
    }
}
