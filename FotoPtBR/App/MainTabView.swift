import SwiftUI

struct MainTabView: View {
    @State private var selectedTab: Int = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            ScanHomeView(onOpenSettings: { selectedTab = 3 })
                .tabItem {
                    Label("识图", systemImage: "viewfinder")
                }
                .tag(0)

            FlashcardStudyView(onGoScan: { selectedTab = 0 })
                .tabItem {
                    Label("词卡", systemImage: "rectangle.on.rectangle")
                }
                .tag(1)

            NotebookListView()
                .tabItem {
                    Label("笔记", systemImage: "book")
                }
                .tag(2)

            SettingsView()
                .tabItem {
                    Label("设置", systemImage: "slider.horizontal.3")
                }
                .tag(3)
        }
        .tint(DS.Palette.primary)
        .preferredColorScheme(.light)
    }
}
