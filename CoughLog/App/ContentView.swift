import SwiftUI

/// メインの4タブ構成ビュー（①夜間録音［初期表示］ ②セルフチェック ③履歴・医師向けPDF ④設定・医療情報）
struct ContentView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var notificationService: NotificationService
    @EnvironmentObject private var adService: AdService
    @AppStorage("has_seen_onboarding") private var hasSeenOnboarding = false
    @State private var selectedTab = 0
    @State private var showOnboarding = false

    var body: some View {
        TabView(selection: $selectedTab) {
            CoughMonitorView()
                .tabItem {
                    Label(String(localized: "tab.monitor"), systemImage: "waveform.and.mic")
                }
                .tag(0)

            CoughScreeningView(onStartNightMonitor: {
                selectedTab = 0
            })
            .tabItem {
                Label(String(localized: "tab.screening"), systemImage: "checklist")
            }
            .tag(1)

            HistoryView()
                .tabItem {
                    Label(String(localized: "tab.history"), systemImage: "chart.xyaxis.line")
                }
                .tag(2)

            SettingsView()
                .tabItem {
                    Label(String(localized: "tab.settings"), systemImage: "gearshape")
                }
                .tag(3)
        }
        .onAppear {
            if !hasSeenOnboarding {
                showOnboarding = true
            }
        }
        .onChange(of: notificationService.shouldOpenMonitorTab) { _, shouldOpen in
            if shouldOpen {
                selectedTab = 0
                notificationService.shouldOpenMonitorTab = false
            }
        }
        .onOpenURL { url in
            guard url.scheme?.lowercased() == "coughlog" else { return }
            switch url.host?.lowercased() {
            case "monitor":
                selectedTab = 0
            case "screening":
                selectedTab = 1
            case "history":
                selectedTab = 2
            case "settings":
                selectedTab = 3
            default:
                break
            }
        }
        .sheet(isPresented: $showOnboarding, onDismiss: {
            hasSeenOnboarding = true
            Task {
                await adService.configureIfNeeded()
            }
        }) {
            OnboardingView {
                selectedTab = 0
            }
        }
        .alert(
            String(localized: "common.error"),
            isPresented: Binding(
                get: { appState.alertErrorMessage != nil },
                set: { if !$0 { appState.alertErrorMessage = nil } }
            )
        ) {
            Button(String(localized: "common.ok"), role: .cancel) {}
        } message: {
            Text(appState.alertErrorMessage ?? "")
        }
    }
}
