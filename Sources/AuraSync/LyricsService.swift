import CryptoKit
import Foundation

struct LyricsResponse: Decodable {
    let trackName: String
    let artistName: String
    let plainLyrics: String?
    let syncedLyrics: String?
}

struct LyricsService {

    func fetchLyrics(
        song: String,
        artist: String,
        album: String,
        duration: Int
    ) async throws -> LyricsResponse {

        var components = URLComponents(
            string: "https://lrclib.net/api/get"
        )!

        components.queryItems = [
            URLQueryItem(name: "track_name", value: song),
            URLQueryItem(name: "artist_name", value: artist),
            URLQueryItem(name: "album_name", value: album),
            URLQueryItem(name: "duration", value: String(duration))
        ]

        guard let url = components.url else {
            throw URLError(.badURL)
        }

        let name = SHA256.hash(data: Data(url.absoluteString.utf8)).map { String(format: "%02x", $0) }.joined()
        let folder = URL.cachesDirectory.appendingPathComponent("AuraSync/Lyrics")
        let file = folder.appendingPathComponent(name)
        if let data = try? Data(contentsOf: file), let cached = try? JSONDecoder().decode(LyricsResponse.self, from: data) {
            return cached
        }
        var request = URLRequest(url: url)

        request.setValue(
            "AuraSync/0.1 (https://github.com/harshavv27/AuraSync)",
            forHTTPHeaderField: "User-Agent"
        )

        let (data, response) = try await URLSession.shared.data(
            for: request
        )

        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }

        let lyrics = try JSONDecoder().decode(
            LyricsResponse.self,
            from: data
        )

        if lyrics.syncedLyrics != nil {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? data.write(to: file, options: .atomic)
        }
        return lyrics
    }
}