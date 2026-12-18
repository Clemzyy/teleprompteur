import SwiftUI

@main
struct TeleprompteurApp: App {
    @StateObject private var store = ScriptStore()
    @StateObject private var settings = PrompterSettings()

    var body: some Scene {
        WindowGroup {
            LibraryView()
                .environmentObject(store)
                .environmentObject(settings)
        }
    }
}
