import SwiftData
import SwiftUI

@MainActor
@main
struct FotoPtBRApp: App {
    @StateObject private var speechService = SpeechService()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(speechService)
        }
        .modelContainer(for: NoteItem.self)
    }
}
