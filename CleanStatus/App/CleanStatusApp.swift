import SwiftUI

@main
struct CleanStatusApp: App {
    init() {
        TempStore.clear()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
