import SwiftUI

struct MainTabView: View {
    @Binding var selection: Int

    var body: some View {
        TabView(selection: $selection) {
            HomeView()
                .tag(0)
                .tabItem { Label("Data", systemImage: "gauge.with.dots.needle.50percent") }

            StatisticsView(selection: $selection)
                .tag(1)
                .tabItem { Label("Stats", systemImage: "chart.line.uptrend.xyaxis") }

            HistoryView()
                .tag(2)
                .tabItem { Label("History", systemImage: "chart.bar.xaxis") }

            InsightsView()
                .tag(3)
                .tabItem { Label("Insights", systemImage: "sparkles") }

            SettingsView()
                .tag(4)
                .tabItem { Label("Settings", systemImage: "slider.horizontal.3") }
        }
    }
}
