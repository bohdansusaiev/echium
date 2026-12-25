import Accelerate
import AVFoundation
import YTMKit

/// Smart crossfade: where a song's music really starts and ends, found by decoding its first 10 or last
/// 30 seconds and looking for the first or last 50 ms louder than −50 dBFS.
enum MusicEdges {
    /// Seconds into the song where its music ends (`atEnd`) or starts; nil where it can't tell, as for
    /// an HLS stream or a file whose bytes won't come. Off the main actor: it downloads and decodes.
    @concurrent nonisolated static func find(_ stream: ResolvedStream, atEnd: Bool) async -> Double? {
        let seconds: Double = atEnd ? 30 : 10
        if stream.url.isFileURL {   // a download: read it where it is
            let length = if let known = stream.duration { known } else {
                try? await AVURLAsset(url: stream.url).load(.duration).seconds
            }
            guard let length, length > 0 else { return nil }
            let from = atEnd ? max(0, length - seconds) : 0
            let range = CMTimeRange(start: CMTime(seconds: from, preferredTimescale: 600),
                                    duration: CMTime(seconds: seconds, preferredTimescale: 600))
            return await edge(in: stream.url, startsAt: nil, range: range, atEnd: atEnd)
        }
        guard let clip = await ytm.clip(of: stream, seconds: seconds, atEnd: atEnd) else { return nil }
        let file = URL.temporaryDirectory.appending(path: "echium-edge-\(UUID().uuidString).mp4")
        guard (try? clip.data.write(to: file)) != nil else { return nil }
        defer { try? FileManager.default.removeItem(at: file) }
        return await edge(in: file, startsAt: clip.startsAt, range: nil, atEnd: atEnd)
    }

    /// Decodes `file` (or `range` of it) and finds its edge. A clip's own clock may start anywhere, so its
    /// times count from its first sample, at `startsAt` seconds into the song.
    private nonisolated static func edge(in file: URL, startsAt: Double?, range: CMTimeRange?,
                                         atEnd: Bool) async -> Double? {
        let asset = AVURLAsset(url: file)
        guard let track = try? await asset.loadTracks(withMediaType: .audio).first,
              let reader = try? AVAssetReader(asset: asset) else { return nil }
        if let range { reader.timeRange = range }
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsNonInterleaved: false, AVLinearPCMIsBigEndianKey: false,
        ])
        guard reader.canAdd(output) else { return nil }
        reader.add(output)
        guard reader.startReading() else { return nil }
        var heard: Loudness?, firstTime: Double?
        while let buffer = output.copyNextSampleBuffer() {
            if firstTime == nil, let format = buffer.formatDescription?.audioStreamBasicDescription {
                firstTime = buffer.presentationTimeStamp.seconds
                heard = Loudness(channels: max(1, Int(format.mChannelsPerFrame)), rate: format.mSampleRate)
            }
            guard let data = try? buffer.dataBuffer?.dataBytes() else { continue }
            data.withUnsafeBytes { heard?.add($0.bindMemory(to: Float.self)) }
        }
        guard reader.status == .completed, let firstTime, let loud = heard?.span else { return nil }
        return (startsAt ?? firstTime) + (atEnd ? loud.upperBound : loud.lowerBound)
    }

    /// Finds where the music is in sound that comes piece by piece, keeping only what the next piece goes on from: half
    /// a minute of it whole took 12 MB and more, for each song.
    struct Loudness {
        private let size: Int, rate: Double, channels: Int
        /// Less than a window's samples, waiting for the rest of it.
        private var rest: [Float] = []
        private var windows = 0, first: Int?, last: Int?

        /// 50 ms to a window.
        init(channels: Int, rate: Double) {
            (self.channels, self.rate) = (channels, rate)
            size = max(1, Int(rate * 0.05)) * channels
        }

        /// The next samples, interleaved.
        mutating func add(_ samples: some Sequence<Float>) {
            rest.append(contentsOf: samples)
            var at = 0
            while at + size <= rest.count {
                if Self.isLoud(rest[at..<at + size]) { (first, last) = (first ?? windows, windows) }
                windows += 1
                at += size
            }
            rest.removeFirst(at)
        }

        /// From the start of the first window louder than −50 dBFS (RMS) to the end of the last, in seconds; nil if
        /// it's all quieter than that.
        var span: ClosedRange<Double>? {
            let endsLoud = !rest.isEmpty && Self.isLoud(rest[...])
            guard rate > 0, let first = first ?? (endsLoud ? windows : nil),
                  let last = endsLoud ? windows : last else { return nil }
            let window = Double(size / channels) / rate
            let length = Double((windows * size + rest.count) / channels) / rate
            return Double(first) * window...min(Double(last + 1) * window, length)
        }

        private static func isLoud(_ window: ArraySlice<Float>) -> Bool {
            let floor: Float = 0.003_162   // −50 dBFS
            return vDSP.sumOfSquares(window) / Float(window.count) > floor * floor
        }
    }
}
