import SwiftUI

@main
struct CountNemoApp: App {
    var body: some Scene {
        WindowGroup {
            HomeView()
                .onAppear { AdManager.shared.start() }
        }
    }
}
