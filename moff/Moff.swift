import SwiftUI

@main
struct Moff: App {
    @State private var library: LibraryStore
    @State private var player: PlayerStore

    init() {
        let library = LibraryStore()
        let player = PlayerStore()
        player.onTrackStarted = { track in library.markPlayed(track.id) }
        _library = State(initialValue: library)
        _player = State(initialValue: player)
    }

    var body: some Scene {
        WindowGroup {
            LibraryView()
                .environment(library)
                .environment(player)
        }
    }
}
