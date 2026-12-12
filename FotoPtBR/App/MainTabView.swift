import SwiftUI

struct MainTabView: View {
    @State private var selectedTab: Int = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            ScanHomeView(onOpenSettings: { selectedTab = 3 })
                .tabItem {
                    Label("拍学识图", systemImage: "camera.viewfinder")
                }
                .tag(0)

            FlashcardStudyView(onGoScan: { selectedTab = 0 })
                .tabItem {
                    Label("单词卡片", systemImage: "rectangle.portrait.on.rectangle.portrait.angled")
                }
                .tag(1)

            NotebookListView()
                .tabItem {
                    Label("笔记本", systemImage: "book.closed")
                }
                .tag(2)

            SettingsView()
                .tabItem {
                    Label("设置", systemImage: "gearshape")
                }
                .tag(3)
        }
    }
}
