import Foundation

@main
struct GenreTest {

    @MainActor
    static func main() async {

        let service = GenreService()

        let artists = [
            "Foo Fighters",
            "Eminem",
            "Taylor Swift",
            "Ludwig van Beethoven",
            "Phillip Phillips"
        ]

        for artist in artists {

            let genre = await service.getGenre(artist: artist)

            print("Artist:", artist)
            print("Genre:", genre ?? "Unknown")
            print("--------------------")
        }
    }
}