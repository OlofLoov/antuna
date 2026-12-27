import AntennaCore
import CoreMedia
import Foundation

/// One stream from open to end on its own thread: FFmpeg demuxes the bytes,
/// `SampleBuilder` makes sample buffers and the feeds take them. Video
/// before the first keyframe and sound before the first picture are
/// dropped, so playback starts on a whole frame.
///
/// Every sound stream with a builder is read, and the last `soundRing` of
/// each kept, so `selectAudio` switches within a moment: what is queued of
/// the old sound is flushed and the new one starts at the clock's time.
/// Text subtitles and DVB subtitle pictures of every stream go to `cueFound`.
final class DemuxRun: @unchecked Sendable {
    private let bytes: any DemuxBytes
    let videoFeed: SampleFeed
    let audioFeed: SampleFeed
    private let lock = NSLock()
    private var cancelled = false
    private var answer: Once<Result<DemuxStart, any Error>>?
    private var rateFound: (@Sendable (Double) -> Void)?
    private(set) var waitsForSound = true
    private(set) var options = PlaybackOptions()
    /// A sound switch `selectAudio` or `resendSound` asked for and the run
    /// has not made yet. A nil stream means the sound that plays.
    private var requestedSound: (stream: Int?, from: CMTime)?
    /// Set by `restartPictures` until the run sees it.
    private var keyframeRequested = false
    /// Wakes a run that read to the end for a sound request or `cancel`.
    private let soundRequested = DispatchSemaphore(value: 0)

    /// Called when a film's saved time or skip target could not be reached
    /// and it starts from the beginning instead.
    var seekFailed: (@Sendable () -> Void)?
    /// Called with each subtitle line of every text subtitle stream, and
    /// each picture of every DVB subtitle stream.
    var cueFound: (@Sendable (TimedCue) -> Void)?
    /// Called when the picture changes size or dynamic range after the start.
    var pictureChanged: (@Sendable (PictureChange) -> Void)?
    /// Called when pictures are dropped until the next keyframe, with why.
    var pictureDropped: (@Sendable (String) -> Void)?
    /// Called once a sound switch is made, with the new sound's format, and
    /// when the sound that plays changes its channel count.
    var soundSwitched: (@Sendable (PresentationInfo.Audio) -> Void)?
    /// Called when streams appear after the start, and when the run moves
    /// to another sound because the one that played stopped.
    var tracksChanged: (@Sendable (TrackUpdate) -> Void)?

    /// Where a film starts, counted from its beginning; nil from the start.
    private var startAt: CMTime?
    /// Starts on the keyframe at or before `startAt`, decoding nothing hidden.
    private var landsOnKeyframe = false
    /// The film's zero point from an earlier run of the same film, so a
    /// skip counts from where the film's first run started.
    private var knownOrigin: CMTime?
    /// The zero point `startAt` was counted from, once the skip is made.
    private var seekedOrigin: CMTime?
    /// The last moment a live run before this one showed, in the stream's
    /// own times; what comes up to it is dropped.
    private var resumeAfter: CMTime?
    /// What the run tells the engine for the next reconnect.
    let marks = ResumeMarks()

    /// How much of each sound stream is kept for a switch.
    static let soundRing = CMTime(value: 10, timescale: 1)

    init(bytes: any DemuxBytes, videoFeed: SampleFeed, audioFeed: SampleFeed) {
        self.bytes = bytes
        self.videoFeed = videoFeed
        self.audioFeed = audioFeed
    }

    private var isCancelled: Bool {
        lock.withLock { cancelled }
    }

    /// Fails the start with `failure` if it has not happened yet, and stops
    /// reading. Used when no picture arrives in time.
    func giveUp(_ failure: PlaybackFailure) {
        let answer = lock.withLock { self.answer }
        answer?.call(.failure(failure))
        cancel()
    }

    /// Stops reading. The connection closes and the thread ends quietly.
    func cancel() {
        lock.withLock { cancelled = true }
        soundRequested.signal()
        bytes.cancel()
        videoFeed.close()
        audioFeed.close()
    }

    /// Queues pictures again from the next keyframe on, as when the video
    /// renderer was flushed after it stopped decoding.
    func restartPictures() {
        lock.withLock { keyframeRequested = true }
    }

    func takeKeyframeRequest() -> Bool {
        lock.withLock {
            defer { keyframeRequested = false }
            return keyframeRequested
        }
    }

    private func takeSoundRequest() -> (stream: Int?, from: CMTime)? {
        lock.withLock {
            defer { requestedSound = nil }
            return requestedSound
        }
    }

    /// Starts the thread. `ready` is called exactly once: with the start,
    /// the `PlaybackFailure` that stops the stream from playing, or
    /// `CancellationError` when `cancel` came first. `ended` is called when a
    /// stream that started stops, with nil when the bytes ran out normally.
    /// `rateFound` is called once when the frame rate becomes known after
    /// the start: the start came before enough frames to tell. `options`
    /// chooses the sound and subtitles it starts with. A live run with
    /// `resumeAfter` starts after that time, as `ShownSkip` describes; a
    /// film with `landsOnKeyframe` at the keyframe before `startAt`.
    func start(
        ready: @escaping @Sendable (Result<DemuxStart, any Error>) -> Void,
        rateFound: @escaping @Sendable (Double) -> Void = { _ in },
        waitsForSound: Bool = true,
        startAt: CMTime? = nil,
        origin: CMTime? = nil,
        resumeAfter: CMTime? = nil,
        options: PlaybackOptions = PlaybackOptions(),
        landsOnKeyframe: Bool = false,
        ended: @escaping @Sendable (PlaybackFailure?) -> Void
    ) {
        self.rateFound = rateFound
        self.startAt = startAt
        self.landsOnKeyframe = landsOnKeyframe
        self.resumeAfter = resumeAfter
        knownOrigin = origin
        self.waitsForSound = waitsForSound
        self.options = options
        let answer = Once(ready)
        lock.withLock { self.answer = answer }
        let thread = Thread { [self] in
            run(ready: answer.call, ended: ended)
            answer.call(.failure(CancellationError()))
        }
        thread.name = "se.codecrave.antenna.demux"
        thread.qualityOfService = .userInitiated
        thread.start()
    }

    /// FFmpeg open on the stream, with a builder for the first video stream
    /// and for every sound stream it can build buffers for.
    struct Prepared {
        let demuxer: Demuxer
        var video: SampleBuilder?
        /// Builders by container stream index.
        var sounds: [Int: SampleBuilder]
        var audioTracks: [TrackStream]
        var subtitleTracks: [TrackStream]
        /// DVB subtitle decoders by container stream index.
        var pictureSubtitles: [Int: DVBSubtitleDecoder]
        /// The sound that plays first, decodable or not.
        let audio: TrackStream?
        let subtitle: TrackStream?
    }

    private func run(
        ready: @escaping @Sendable (Result<DemuxStart, any Error>) -> Void,
        ended: @escaping @Sendable (PlaybackFailure?) -> Void
    ) {
        var prepared: Prepared
        switch prepare() {
        case .success(let value):
            prepared = value
        case .failure(let error):
            if !isCancelled { ready(.failure(error)) }
            return
        }
        defer { prepared.demuxer.close() }
        // A saved time within a film that can skip: read from the keyframe
        // before it and show from the time itself, or from the keyframe for
        // a step of fast-forward. Otherwise the film starts at the beginning.
        var target: CMTime?
        if let startAt, bytes.canSeek, let length = prepared.demuxer.duration, startAt < length {
            let origin = knownOrigin ?? prepared.demuxer.seekOrigin
            if prepared.demuxer.seek(to: startAt, from: origin) {
                seekedOrigin = origin
                target = landsOnKeyframe ? nil : CMTimeAdd(origin, startAt)
            } else {
                seekFailed?()
            }
        }
        // A film read ahead to disk sizes what it holds from its bit rate.
        if let duration = prepared.demuxer.duration { (bytes as? FilmReader)?.film.setDuration(duration.seconds) }
        var state = PumpState(rateKnown: prepared.video?.stream.frameRate != nil)
        state.target = target
        if prepared.demuxer.duration == nil {
            state.timeline = LiveTimeline(wrap: prepared.demuxer.format == "mpegts" ? LiveTimeline.mpegTSWrap : nil)
            state.skip = resumeAfter.map(ShownSkip.init)
        }
        let announced = pump(&prepared, &state, ready: ready)
        guard !isCancelled else { return }
        if announced {
            let failure = state.undecodable ?? bytes.failureReason
            ended(failure)
            // The last seconds of a film still play from the feeds. A sound
            // switch or an audio output change in them is served from the
            // ring until the engine lets the run go.
            if failure == nil { serveSoundRequests(prepared, &state) }
        } else if state.target != nil, state.startTime == nil, state.undecodable == nil, bytes.failureReason == nil {
            // A film whose pictures all end before its saved time or skip,
            // though that time is within the length the film reports.
            ready(.failure(PastTheLastPicture()))
        } else {
            // Bytes that ended with nothing past what was shown before a
            // reconnect sent nothing new, which is worth another try.
            if state.skip != nil { marks.sentOnlyShown = true }
            let nothingNew = state.skip != nil ? PlaybackFailure.stoppedSendingData : .unreadable
            ready(.failure(state.undecodable ?? bytes.failureReason ?? nothingNew))
        }
    }

    /// Looks at the first bytes, opens FFmpeg and picks the streams. HLS at
    /// a raw-looking address, and MP3 or AAC radio, go to Apple's player; a
    /// web page is not a stream.
    private func prepare() -> Result<Prepared, any Error> {
        let bytes = self.bytes
        switch StreamSniff(bytes.peek(StreamProbe.headSize)) {
        case .hls, .audio: return .failure(EngineHandoff.toSystemPlayer)
        case .html: return .failure(PlaybackFailure.unreadable)
        case .other where bytes.contentType?.lowercased().hasPrefix("audio/") == true:
            return .failure(EngineHandoff.toSystemPlayer)
        case .mpegTS, .matroska, .avi, .other: break
        }
        let demuxer: Demuxer
        do {
            demuxer = try Self.demuxer(over: bytes, options: options)
        } catch {
            return .failure(bytes.failureReason ?? PlaybackFailure.unreadable)
        }
        let video = demuxer.streams.first { $0.kind == .video }
        let built = Result(catching: { try video.map(SampleBuilder.init) })
        guard let videoBuilder = built.success else {
            demuxer.close()
            return .failure(Self.undecodable(video: video?.codec ?? "video", format: demuxer.format, error: built.failure))
        }
        let tracks = DemuxStart.tracks(of: demuxer.streams)
        var sounds: [Int: SampleBuilder] = [:]
        for sound in tracks.audio {
            sounds[sound.stream.index] = try? SampleBuilder(stream: sound.stream)
        }
        guard videoBuilder != nil || !sounds.isEmpty else {
            demuxer.close()
            return .failure(tracks.audio.first.map { PlaybackFailure.cannotDecode(codec: $0.stream.codec) } ?? PlaybackFailure.unreadable)
        }
        // Sound the device can play comes first, so a DTS default with a
        // Dolby Digital second track starts on the Dolby one
        // (playback-engine/streams-start-with-sound-the-device-can-play).
        let playable = Set(tracks.audio.filter { sounds[$0.stream.index] != nil }.map(\.track.id))
        let chosen = TrackChoice.initial(
            audio: tracks.audio.map(\.track), subtitles: tracks.subtitles.map(\.track), options: options, playable: playable)
        let audio = tracks.audio.first { $0.track.id == chosen.audio }
        return .success(
            Prepared(
                demuxer: demuxer, video: videoBuilder, sounds: sounds, audioTracks: tracks.audio, subtitleTracks: tracks.subtitles,
                pictureSubtitles: DVBSubtitleDecoder.decoders(for: tracks.subtitles), audio: audio,
                subtitle: tracks.subtitles.first { $0.track.id == chosen.subtitle }))
    }

    /// Reads packets into the feeds until the end or `cancel`, calling
    /// `ready` once the first picture and the sound to play with it are
    /// queued, as `soundCaughtUp` says, or at the end of the bytes once a
    /// first picture is. Returns whether it did.
    ///
    /// Each packet is read and handled in an autorelease pool of its own.
    /// The thread's own pool drains only when the run ends, and what
    /// Foundation and Metal autorelease for a packet (the bytes read back
    /// from the timeshift buffer, the deinterlacer's textures) would stay
    /// for the whole of a live stream
    /// (playback-engine/live-playback-keeps-memory-steady).
    private func pump(
        _ prepared: inout Prepared, _ state: inout PumpState, ready: @Sendable (Result<DemuxStart, any Error>) -> Void
    ) -> Bool {
        state.sound = prepared.audio?.stream.index
        state.streamCount = prepared.demuxer.streams.count
        state.subtitleCodecs = Dictionary(uniqueKeysWithValues: prepared.subtitleTracks.map { ($0.stream.index, $0.stream.codec) })
        while !isCancelled {
            let goesOn = autoreleasepool { pumpPacket(&prepared, &state, ready: ready) }
            guard goesOn else { break }
        }
        // Bytes that end within `soundLead` of the first picture still play.
        if !isCancelled, !state.announced, state.startTime != nil, state.undecodable == nil { announce(prepared, &state, ready: ready) }
        return state.announced
    }

    /// Reads and handles one packet. Returns false at the end of the bytes
    /// or once a feed is closed.
    private func pumpPacket(
        _ prepared: inout Prepared, _ state: inout PumpState, ready: @Sendable (Result<DemuxStart, any Error>) -> Void
    ) -> Bool {
        guard let read = prepared.demuxer.nextPacket() else { return false }
        if prepared.demuxer.streams.count != state.streamCount { addStreams(&prepared, &state) }
        if skipsShown(read, prepared, &state) { return true }
        let packet = place(read, prepared, &state)
        if let request = takeSoundRequest() {
            guard switchSound(to: request, prepared, &state) else { return false }
        }
        if packet.streamIndex == prepared.video?.stream.index, let builder = prepared.video {
            state.sawVideoPacket = true
            guard takeVideo(packet, builder: builder, &state) else { return false }
        } else if let builder = prepared.sounds[packet.streamIndex] {
            keep(packet, in: &state)
            guard followSound(packet, prepared, &state) else { return false }
            guard packet.streamIndex == state.sound else { return true }
            for buffer in (try? builder.sampleBuffers(for: packet)) ?? [] {
                guard takeSound(buffer, &state, hasVideo: prepared.video != nil) else { return false }
            }
            noteSoundFormat(builder, &state)
            guard startWithoutPicture(&prepared, &state) else { return false }
        } else if let decoder = prepared.pictureSubtitles[packet.streamIndex] {
            pictureCues(from: packet, decoder: decoder)
        } else if let codec = state.subtitleCodecs[packet.streamIndex] {
            cue(from: packet, codec: codec)
        }
        if !state.announced, state.startTime != nil, soundCaughtUp(packet, prepared, state) { announce(prepared, &state, ready: ready) }
        return true
    }

    /// Tells the engine the run started.
    private func announce(_ prepared: Prepared, _ state: inout PumpState, ready: @Sendable (Result<DemuxStart, any Error>) -> Void) {
        guard let startTime = state.startTime else { return }
        state.announced = true
        let interlaced = state.fields.map { $0.sawFields || $0.isInterlacedBySPS } ?? false
        let start = describe(prepared, startTime: startTime, frameTimes: state.frameTimes, interlaced: interlaced)
        state.rateKnown = state.rateKnown || start.frameRate != nil || prepared.video == nil
        if let size = start.pictureSize { state.picture = (size, start.dynamicRange) }
        state.soundChannels = start.soundChannels
        ready(.success(start))
    }

    /// Sends the line in a subtitle packet. A line with no length in the
    /// container stays four seconds.
    private func cue(from packet: DemuxedPacket, codec: String) {
        guard packet.presentationTime.isNumeric, let text = SubtitleText.decode(packet.data, codec: codec) else { return }
        let length = packet.duration.isNumeric && packet.duration > .zero ? packet.duration : CMTime(value: 4, timescale: 1)
        cueFound?(
            TimedCue(
                streamIndex: packet.streamIndex, start: packet.presentationTime, end: CMTimeAdd(packet.presentationTime, length), text: text
            ))
    }

    /// Queues a picture. The first one sets the start and lets through the
    /// sound held back for it; the next few tell the frame rate. Returns
    /// false once the feed is closed.
    func takePicture(_ buffer: CMSampleBuffer, _ state: inout PumpState) -> Bool {
        if state.startTime == nil {
            let first = Self.startTime(first: sampleTime(buffer), target: state.target)
            state.startTime = first
            state.heldSound.filter { sampleTime($0) >= first }.forEach { audioFeed.push($0) }
            state.heldSound = []
        }
        if !state.rateKnown {
            state.frameTimes.append(sampleTime(buffer).seconds)
            if state.announced, state.frameTimes.count >= 6, let rate = FrameRate.estimate(presentationTimes: state.frameTimes) {
                state.rateKnown = true
                rateFound?(rate)
            }
        }
        return videoFeed.push(buffer)
    }

    /// Queues a sound buffer, or holds it back until the first picture.
    /// Returns false once the feed is closed.
    private func takeSound(_ buffer: CMSampleBuffer, _ state: inout PumpState, hasVideo: Bool) -> Bool {
        // A film's sound can trail its pictures in the file, so sound from
        // before its target still comes after the first picture shown.
        if let target = state.target, CMTimeAdd(sampleTime(buffer), CMSampleBufferGetDuration(buffer)) <= target { return true }
        if hasVideo, state.startTime == nil {
            state.heldSound.append(buffer)
            if state.heldSound.count > 200 { state.heldSound.removeFirst() }
            return true
        }
        if state.startTime == nil { state.startTime = Self.startTime(first: sampleTime(buffer), target: state.target) }
        state.soundQueuedTo = CMTimeAdd(sampleTime(buffer), CMSampleBufferGetDuration(buffer))
        return audioFeed.push(buffer)
    }

    /// A film counts from the container's start time, or from the zero point
    /// a skip was counted from; otherwise from the first frame. Counting a
    /// skipped film from its first frame would put its position back at zero.
    private func origin(_ prepared: Prepared, firstFrame: CMTime) -> CMTime {
        guard prepared.demuxer.duration != nil else { return firstFrame }
        if prepared.demuxer.startTime.isNumeric { return prepared.demuxer.startTime }
        return seekedOrigin ?? knownOrigin ?? firstFrame
    }

    private func describe(_ prepared: Prepared, startTime: CMTime, frameTimes: [Double], interlaced: Bool) -> DemuxStart {
        let picture = prepared.video?.formatDescription.map(CMVideoFormatDescriptionGetDimensions)
        let builder = prepared.audio.flatMap { prepared.sounds[$0.stream.index] }
        let audio = builder.map(Self.named) ?? prepared.audio?.stream
        return DemuxStart(
            format: prepared.demuxer.format, streams: prepared.demuxer.streams, video: prepared.video.map(Self.named),
            audio: audio, startTime: startTime, duration: prepared.demuxer.duration,
            pictureSize: picture, dynamicRange: prepared.video?.formatDescription.map(SampleBuilder.dynamicRange) ?? .sdr,
            frameRate: prepared.video.flatMap { $0.stream.frameRate ?? FrameRate.estimate(presentationTimes: frameTimes) },
            videoFormat: prepared.video?.formatDescription, isInterlaced: interlaced,
            origin: origin(prepared, firstFrame: startTime),
            canSeek: bytes.canSeek && prepared.demuxer.duration != nil,
            soundChannels: builder.flatMap(Self.channels) ?? prepared.audio?.stream.channels ?? 0,
            soundDecodable: prepared.audio == nil || builder != nil,
            audioTracks: prepared.audioTracks, subtitleTracks: prepared.subtitleTracks,
            selectedAudio: prepared.audio?.track.id, selectedSubtitle: prepared.subtitle?.track.id)
    }

    private func sampleTime(_ buffer: CMSampleBuffer) -> CMTime {
        CMSampleBufferGetPresentationTimeStamp(buffer)
    }
}

// MARK: Sound rings and switches

extension DemuxRun {
    /// Plays the sound of the container stream `stream` from `time` on the
    /// stream's clock, the time on screen now.
    func selectAudio(stream: Int, from time: CMTime) {
        lock.withLock { requestedSound = (stream, time) }
        soundRequested.signal()
    }

    /// Queues the sound that plays again from `time`, out of its ring, as
    /// when the audio renderer dropped what it held.
    func resendSound(from time: CMTime) {
        lock.withLock { requestedSound = (nil, time) }
        soundRequested.signal()
    }

    /// Keeps `packet` in its sound stream's ring, dropping what is older than `soundRing`.
    private func keep(_ packet: DemuxedPacket, in state: inout PumpState) {
        // Changed in place: a copy out of the dictionary would copy every
        // packet the ring holds.
        state.rings[packet.streamIndex, default: SoundRing(length: Self.soundRing)].add(packet)
    }

    /// Waits for sound requests after the last packet and serves them,
    /// until `cancel`.
    private func serveSoundRequests(_ prepared: Prepared, _ state: inout PumpState) {
        while !isCancelled {
            soundRequested.wait()
            guard !isCancelled else { return }
            if let request = takeSoundRequest(), !switchSound(to: request, prepared, &state) { return }
        }
    }

    /// Makes a sound switch: drops what is queued of the old sound and
    /// queues the new one from the requested time out of its ring. Returns
    /// false once the feed is closed.
    private func switchSound(to request: (stream: Int?, from: CMTime), _ prepared: Prepared, _ state: inout PumpState) -> Bool {
        let resend = request.stream == nil
        guard let stream = request.stream ?? state.sound, resend || stream != state.sound,
            let track = prepared.audioTracks.first(where: { $0.stream.index == stream })
        else { return true }
        state.sound = stream
        audioFeed.flush()
        // Before the first picture the sound is still held back for it.
        if resend, state.startTime == nil { return true }
        state.heldSound = []
        guard let builder = prepared.sounds[stream] else {
            soundSwitched?(PresentationInfo.Audio(codec: track.stream.codec, channels: track.stream.channels, isDecodable: false))
            return true
        }
        guard queueKept(stream, from: request.from, builder: builder, state) else { return false }
        let channels = Self.channels(builder) ?? track.stream.channels
        state.soundChannels = channels
        soundSwitched?(PresentationInfo.Audio(codec: builder.codecName, channels: channels, isDecodable: true))
        return true
    }

    /// Reports a new channel count of the sound that plays, as when a
    /// channel goes from stereo to 5.1 for a film.
    private func noteSoundFormat(_ builder: SampleBuilder, _ state: inout PumpState) {
        guard state.announced, let channels = Self.channels(builder), channels != state.soundChannels else { return }
        state.soundChannels = channels
        soundSwitched?(PresentationInfo.Audio(codec: builder.codecName, channels: channels, isDecodable: true))
    }
}

extension Result {
    /// The success value, nil for a failure.
    fileprivate var success: Success? {
        if case .success(let value) = self { return value }
        return nil
    }

    /// The error of a failure, nil for a success.
    fileprivate var failure: Failure? {
        if case .failure(let error) = self { return error }
        return nil
    }
}
