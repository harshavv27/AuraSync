import ScreenCaptureKit
import Foundation
import Accelerate

struct Prediction: Sendable {
    let label: String
    let confidence: Double
    let mood: String

    var collection: String {
        switch label {
        case "hiphop": "hip-hop"
        case "punk", "rock": "rock"
        case "electronic", "pop": "pop"
        case "classical": "classical"
        default: "indie-chill"
        }
    }

    static func classify(_ samples: [Float]) throws -> Prediction {
        let checkout = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("ML")
        let installed = URL.applicationSupportDirectory.appendingPathComponent("AuraSync/ML")
        let folder = FileManager.default.fileExists(atPath: installed.appendingPathComponent("live_genre.py").path) ? installed : checkout
        let process = Process()
        process.executableURL = folder.appendingPathComponent(".venv-clap/bin/python")
        process.arguments = [folder.appendingPathComponent("live_genre.py").path]
        var environment = ProcessInfo.processInfo.environment
        environment["HF_HUB_OFFLINE"] = "1"
        process.environment = environment
        let input = Pipe()
        let output = Pipe()
        process.standardInput = input
        process.standardOutput = output
        try process.run()
        defer {
            try? input.fileHandleForWriting.close()
            if process.isRunning { process.terminate() }
        }
        try input.fileHandleForWriting.write(contentsOf: samples.withUnsafeBytes { Data($0) })
        try input.fileHandleForWriting.close()
        while process.isRunning {
            try Task.checkCancellation()
            Thread.sleep(forTimeInterval: 0.1)
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        let words = String(decoding: data, as: UTF8.self).split(whereSeparator: \.isWhitespace)
        guard process.terminationStatus == 0, words.count == 3,
              let score = Double(words[1]) else { throw CocoaError(.fileReadCorruptFile) }
        return Prediction(label: String(words[0]), confidence: score, mood: String(words[2]))
    }
}

final class SpotifyAudio: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    // All sample state is confined to the stream's serial output queue.
    private let queue = DispatchQueue(label: "AuraSync.audio")
    private var samples: [Float] = []
    private var spectrum = Spectrum()
    private let bundleID: String
    private var lastUpdate = 0.0
    private let receive: @MainActor @Sendable (Float, [Float]?, [Double], Bool) -> Void
    private let failed: @MainActor @Sendable () -> Void

    init(bundleID: String, receive: @escaping @MainActor @Sendable (Float, [Float]?, [Double], Bool) -> Void,
         failed: @escaping @MainActor @Sendable () -> Void) {
        self.bundleID = bundleID
        self.receive = receive
        self.failed = failed
    }

    func start() async throws -> SCStream {
        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: false)
        let apps = content.applications.filter { $0.bundleIdentifier == bundleID }
        guard let screen = content.displays.first, !apps.isEmpty else { throw CocoaError(.fileNoSuchFile) }
        let filter = SCContentFilter(display: screen, including: apps, exceptingWindows: [])
        let config = SCStreamConfiguration()
        config.capturesAudio = true
        config.sampleRate = 48000
        config.channelCount = 1
        config.width = 2
        config.height = 2
        config.minimumFrameInterval = CMTime(value: 1, timescale: 1)
        let stream = SCStream(filter: filter, configuration: config, delegate: self)
        try stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: queue)
        try await stream.startCapture()
        return stream
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        Task { @MainActor in failed() }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio, let block = buffer.dataBuffer,
              let format = buffer.formatDescription?.audioStreamBasicDescription,
              format.mFormatFlags & kAudioFormatFlagIsFloat != 0,
              format.mChannelsPerFrame == 1, format.mSampleRate == 48000,
              buffer.numSamples > 0 else { return }
        var audio = [Float](repeating: 0, count: buffer.numSamples)
        let result = audio.withUnsafeMutableBytes {
            CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: $0.count, destination: $0.baseAddress!)
        }
        guard result == noErr else { return }
        let level = vDSP.rootMeanSquare(audio)
        var clip: [Float]?
        if samples.count < 480000 && (level > 0.001 || !samples.isEmpty) {
            samples.append(contentsOf: audio.prefix(480000 - samples.count))
            if samples.count == 480000 { clip = samples }
        }
        let now = ProcessInfo.processInfo.systemUptime
        spectrum.update(audio, time: now)
        guard now - lastUpdate >= 0.05 || clip != nil else { return }
        lastUpdate = now
        Task { @MainActor [clip, bands = spectrum.bands, beat = spectrum.beat] in receive(min(1, level * 5), clip, bands, beat) }
    }
}
