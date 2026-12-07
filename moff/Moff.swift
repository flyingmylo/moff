import SwiftUI

@main struct Moff: App {
    @State private var player = PlayerStore(queue: Track.builtIn)

    var body: some Scene {
        WindowGroup {
            PlayerView()
                .environment(player)
        }
    }
}
