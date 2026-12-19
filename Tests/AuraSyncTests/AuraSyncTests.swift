import AppKit
import Testing
@testable import AuraSync

@Test func packagedArtworkIsReadable() {
    for genre in ["classical", "rock", "hip-hop", "pop", "indie-chill"] {
        let urls = Bundle.module.urls(forResourcesWithExtension: "jpg", subdirectory: genre) ?? []
        #expect(urls.count >= 4)
        #expect(urls.allSatisfy { NSImage(contentsOf: $0) != nil })
    }
}

@Test func lyricsFollowPlaybackAfterASeek() {
    let lines = LyricsParser.parse("[00:10.00]Second\n[ar:Example]\n[00:02.50]First")
    #expect(lines.last { $0.time <= 11 }?.text == "Second")
    #expect(lines.last { $0.time <= 3 }?.text == "First")
    #expect(lines.last { $0.time <= 1 } == nil)
}

@Test(.enabled(if: ProcessInfo.processInfo.environment["AURASYNC_TEST_PCM"] != nil))
func liveAudioPrediction() throws {
    let path = try #require(ProcessInfo.processInfo.environment["AURASYNC_TEST_PCM"])
    let data = try Data(contentsOf: URL(fileURLWithPath: path))
    let samples = data.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
    let result = try Prediction.classify(samples)
    print("Live sample:", result.label, result.confidence)
    #expect((0...1).contains(result.confidence))
    #expect(["rock", "classical", "pop", "indie-chill", "hip-hop"].contains(result.collection))
}
