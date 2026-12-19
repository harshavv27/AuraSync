import Foundation

@MainActor
final class GenreService {

    private struct ArtistResponse: Decodable {
        let artists: [Artist]
    }

    private struct Artist: Decodable {
        let name: String
        let tags: [Tag]?
    }

    private struct Tag: Decodable {
        let name: String
        let count: Int
    }

    private var cache: [String: String] = [:]
    private var lastRequest = Date.distantPast

    func getGenre(artist: String) async -> String? {

        let key = artist.lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Check previously stored results

        if let cachedGenre = cache[key] {
            return cachedGenre
        }

        // Prepare API URL

        guard var components = URLComponents(
            string: "https://musicbrainz.org/ws/2/artist/"
        ) else {
            return nil
        }

        let escapedArtist = artist
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")

        components.queryItems = [
            URLQueryItem(
                name: "query",
                value: "artist:\"\(escapedArtist)\""
            ),
            URLQueryItem(name: "fmt", value: "json"),
            URLQueryItem(name: "limit", value: "5")
        ]

        guard let url = components.url else {
            return nil
        }

        var request = URLRequest(url: url)

        request.setValue(
            "AuraSync/0.1 (https://github.com/harshavv27/AuraSync)",
            forHTTPHeaderField: "User-Agent"
        )

        request.timeoutInterval = 15

        do {

            // Respect API rate limits

            let elapsed = Date().timeIntervalSince(lastRequest)

            if elapsed < 1.2 {
                try await Task.sleep(
                    nanoseconds: UInt64(
                        (1.2 - elapsed) * 1_000_000_000
                    )
                )
            }

            lastRequest = Date()

            let (data, response) =
                try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse,
                  httpResponse.statusCode == 200 else {
                print("Genre API request failed.")
                return nil
            }

            let result = try JSONDecoder().decode(
                ArtistResponse.self,
                from: data
            )

            guard let matchedArtist = result.artists.first(
                where: { $0.name.lowercased() == key }
            ) else {
                return nil
            }

            guard let tags = matchedArtist.tags else {
                return nil
            }

            let sortedTags = tags
                .filter { $0.count > 0 }
                .sorted { $0.count > $1.count }

            print("MusicBrainz artist:", matchedArtist.name)

            for tag in sortedTags {

                if let genre = classify(tag.name) {

                    cache[key] = genre

                    print("Detected tag:", tag.name)

                    return genre
                }
            }

        } catch {
            print("Genre error:", error)
        }

        return nil
    }

    private func classify(_ tag: String) -> String? {

        let genre = tag.lowercased()
            .replacingOccurrences(of: "-", with: " ")

        let words = genre.split(separator: " ")

        if genre.contains("hip hop") ||
            words.contains("rap") ||
            words.contains("trap") {
            return "hip-hop"
        }

        if genre.contains("classical") ||
            genre.contains("baroque") ||
            genre.contains("opera") ||
            genre.contains("orchestral") {
            return "classical"
        }

        if genre.contains("indie") ||
            genre.contains("lo fi") ||
            genre.contains("ambient") ||
            genre.contains("folk") {
            return "indie-chill"
        }

        if genre.contains("rock") ||
            genre.contains("metal") ||
            genre.contains("punk") ||
            genre.contains("grunge") {
            return "rock"
        }

        if genre.contains("pop") {
            return "pop"
        }

        return nil
    }
}