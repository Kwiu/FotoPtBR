import SwiftData
import SwiftUI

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
