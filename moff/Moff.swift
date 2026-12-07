import SwiftUI

@main struct Moff: App {
    @State private var library = LibraryStore()
    @State private var player = PlayerStore()

    var body: some Scene {
        WindowGroup {
            LibraryView()
                .environment(library)
                .environment(player)
        }
    }
}
