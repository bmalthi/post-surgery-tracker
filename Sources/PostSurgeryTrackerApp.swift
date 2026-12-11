import SwiftUI

enum AppTab: String {
    case summary
    case gait
    case volume
    case vitals
    case setup
}

@main
struct PostSurgeryTrackerApp: App {
    @UIApplicationDelegateAdaptor(AppOrientationDelegate.self) private var orientationDelegate
    @StateObject private var store = LocalBufferStore()
    @StateObject private var healthKit = HealthKitRecoveryService()
    @StateObject private var watchManager = PhoneWatchSessionManager()
    @StateObject private var reminders = ReminderScheduler()

    @State private var selectedTab: AppTab = Self.initialTabFromArgs()
    @State private var timeWindow: ChartTimeWindow = Self.initialWindowFromArgs()

    var body: some Scene {
        WindowGroup {
            RootTabView(selectedTab: $selectedTab, timeWindow: $timeWindow)
                .environmentObject(store)
                .environmentObject(healthKit)
                .environmentObject(watchManager)
                .environmentObject(reminders)
                .onAppear {
                    applyLaunchArguments()
                    wireWatchBridge()
                    pushWatchSnapshot()
                }
                .onChange(of: store.buffer.lastSyncedAt) { _, _ in
                    pushWatchSnapshot()
                }
                .onChange(of: store.buffer.checkIns.count) { _, _ in
                    pushWatchSnapshot()
                }
                .onChange(of: store.buffer.settings) { _, _ in
                    pushWatchSnapshot()
                }
        }
    }

    private static func initialTabFromArgs() -> AppTab {
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "--tab"), idx + 1 < args.count {
            switch args[idx + 1].lowercased() {
            case "summary", "overview": return .summary
            case "gait": return .gait
            case "volume": return .volume
            case "vitals", "trends": return .vitals
            case "setup", "export": return .setup
            default: break
            }
        }
        return .summary
    }

    private static func initialWindowFromArgs() -> ChartTimeWindow {
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "--window"), idx + 1 < args.count {
            switch args[idx + 1].lowercased() {
            case "surgery": return .sinceSurgery
            case "l7": return .last7
            case "l28": return .last28
            case "1y": return .oneYear
            case "all": return .allTime
            default: break
            }
        }
        return .sinceSurgery
    }

    private func applyLaunchArguments() {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("--reset-demo") || (args.contains("--demo") && store.buffer.dailyAggregates.count < 500) {
            store.loadDemoData()
        }
        if let idx = args.firstIndex(of: "--units"), idx + 1 < args.count {
            var s = store.buffer.settings
            switch args[idx + 1].lowercased() {
            case "metric": s.unitPreference = .metric
            case "imperial": s.unitPreference = .imperial
            case "system": s.unitPreference = .system
            default: break
            }
            store.updateSettings(s)
        }
        if args.contains("--render-exports") && !store.buffer.dailyAggregates.isEmpty {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 250_000_000)
                let stamp = RecoveryAnalytics.yyyyMMdd(Date())
                _ = store.renderPNG(
                    view: ExportableScorecardView(buffer: store.buffer),
                    filename: "recovery_scorecard_\(stamp).png",
                    size: CGSize(width: 700, height: 410)
                )
                await Task.yield()
                _ = store.renderPNG(
                    view: ExportableGaitCardView(buffer: store.buffer),
                    filename: "movement_quality_gait_\(stamp).png",
                    size: CGSize(width: 700, height: 470)
                )
                await Task.yield()
                _ = store.renderPNG(
                    view: ExportableVolumeCardView(buffer: store.buffer),
                    filename: "movement_volume_\(stamp).png",
                    size: CGSize(width: 700, height: 470)
                )
                await Task.yield()
                _ = store.renderPNG(
                    view: ExportablePhysiologyCardView(buffer: store.buffer),
                    filename: "internal_physiology_\(stamp).png",
                    size: CGSize(width: 700, height: 470)
                )
                await Task.yield()
                _ = store.exportDailyCSV()
                _ = store.exportBufferJSON()
            }
        }
    }

    private func wireWatchBridge() {
        watchManager.onCheckInReceived = { entry in
            store.addCheckIn(entry)
            pushWatchSnapshot()
        }
        watchManager.onSyncRequested = {
            Task {
                await healthKit.syncIncremental(into: store)
                pushWatchSnapshot()
            }
        }
    }

    private func pushWatchSnapshot() {
        let snapshot = RecoveryAnalytics.makeWatchSnapshot(
            from: store.buffer,
            isSyncDue: store.isSyncDue
        )
        watchManager.pushSnapshot(snapshot)
    }
}

struct RootTabView: View {
    @Binding var selectedTab: AppTab
    @Binding var timeWindow: ChartTimeWindow

    var body: some View {
        TabView(selection: $selectedTab) {
            OverviewView(selectedTab: $selectedTab, timeWindow: $timeWindow)
                .tag(AppTab.summary)
                .tabItem {
                    Label("Summary", systemImage: "heart.text.square")
                }

            GaitMechanicsView(timeWindow: $timeWindow)
                .tag(AppTab.gait)
                .tabItem {
                    Label("Gait", systemImage: "figure.walk")
                }

            VolumeActivityView(timeWindow: $timeWindow)
                .tag(AppTab.volume)
                .tabItem {
                    Label("Volume", systemImage: "chart.bar.fill")
                }

            TrendsAndLogsView(timeWindow: $timeWindow)
                .tag(AppTab.vitals)
                .tabItem {
                    Label("Vitals", systemImage: "waveform.path.ecg")
                }

            ExportAndSettingsView()
                .tag(AppTab.setup)
                .tabItem {
                    Label("Setup", systemImage: "slider.horizontal.3")
                }
        }
        .tint(RecoveryPillar.gait.accentColor)
    }
}
