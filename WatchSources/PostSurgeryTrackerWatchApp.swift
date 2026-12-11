import SwiftUI
import WatchKit

@main
struct PostSurgeryTrackerWatchApp: App {
    @StateObject private var session = WatchSessionManager()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .environmentObject(session)
                .onAppear {
                    if ProcessInfo.processInfo.arguments.contains("--demo") {
                        session.loadSamplePreview()
                    } else {
                        session.requestSnapshotFromPhone()
                    }
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active && !ProcessInfo.processInfo.arguments.contains("--demo") {
                        session.requestSnapshotFromPhone()
                    }
                }
        }
    }
}

struct WatchRootView: View {
    @EnvironmentObject private var session: WatchSessionManager

    var body: some View {
        TabView {
            WatchOverviewPage()
            WatchGaitPage()
            WatchCheckInPage()
        }
        .tabViewStyle(.verticalPage)
    }
}

// MARK: - Page 1: Recovery Overview

struct WatchOverviewPage: View {
    @EnvironmentObject private var session: WatchSessionManager

    private var gaitPct: Double? {
        session.snapshot?.pillars.first(where: { $0.pillar == .gait })?.scorePct
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if let snap = session.snapshot {
                    Text(snap.procedureName)
                        .font(.caption2.bold())
                        .foregroundStyle(RecoveryPillar.gait.accentColor)
                        .lineLimit(1)

                    HStack(spacing: 8) {
                        Gauge(value: min(100, max(0, gaitPct ?? 0)), in: 0...100) {
                            Text("Gait")
                        } currentValueLabel: {
                            Text(gaitPct.map { "\(Int($0.rounded()))%" } ?? "—")
                                .font(.caption2.bold().monospacedDigit())
                        }
                        .gaugeStyle(.accessoryCircularCapacity)
                        .tint(RecoveryPillar.gait.accentColor)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(String(format: "Wk %.1f", snap.weeksPostOp))
                                .font(.headline.monospacedDigit())
                            Text("Day \(snap.daysPostOp) Post-Op")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text(snap.isSyncDue ? "Sync Due" : snap.cadenceLabel)
                                .font(.caption2.bold())
                                .foregroundStyle(snap.isSyncDue ? .orange : .green)
                        }
                    }

                    if let syncedAt = snap.syncedAt {
                        Text("Synced \(syncedAt, style: .relative) ago")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }

                    Divider()

                    ForEach(snap.pillars) { item in
                        HStack {
                            Circle()
                                .fill(item.pillar.accentColor)
                                .frame(width: 7, height: 7)
                            Text(item.pillar.rawValue)
                                .font(.caption2)
                                .lineLimit(1)
                            Spacer()
                            Text(item.scorePct.map { "\(Int($0.rounded()))%" } ?? "—")
                                .font(.caption2.bold().monospacedDigit())
                        }
                    }

                    if session.isReachable {
                        HStack(spacing: 6) {
                            Button("Refresh") {
                                session.requestSnapshotFromPhone()
                            }
                            .buttonStyle(.bordered)
                            .font(.caption2)

                            Button("Sync iPhone") {
                                session.requestPhoneSync()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(RecoveryPillar.gait.accentColor)
                            .font(.caption2)
                        }
                    }
                } else {
                    Text("Post-Surgery")
                        .font(.headline)
                    Text(session.statusMessage)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text("Open PostSurgery on iPhone and sync HealthKit to push your snapshot.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Button("Preview Sample") {
                        session.loadSamplePreview()
                    }
                    .buttonStyle(.bordered)
                    .font(.caption2)
                }
            }
            .padding(.horizontal, 4)
        }
    }
}

// MARK: - Page 2: Gait Mechanics

struct WatchGaitPage: View {
    @EnvironmentObject private var session: WatchSessionManager

    private func isNearBaseline(_ item: WatchMetricItem) -> Bool? {
        guard let latest = item.latestValue, let base = item.baselineValue, base != 0 else {
            return nil
        }
        switch item.key {
        case .asymmetryPct:
            return latest <= base + 2.0
        case .doubleSupportPct:
            return latest <= base * 1.05
        default:
            return latest >= base * 0.95
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 7) {
                Text("Gait Mechanics")
                    .font(.headline)

                if let snap = session.snapshot {
                    ForEach(snap.gaitMetrics) { item in
                        let near = isNearBaseline(item)
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 5) {
                                if let near {
                                    Circle()
                                        .fill(near ? Color.green : Color.orange)
                                        .frame(width: 6, height: 6)
                                }
                                Text(item.key.shortName)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                if let v = item.latestValue {
                                    Text("\(item.key.formatDisplay(v, imperial: snap.usesImperial)) \(item.key.displayUnit(imperial: snap.usesImperial))")
                                        .font(.caption2.bold().monospacedDigit())
                                } else {
                                    Text("—")
                                        .font(.caption2)
                                }
                            }
                            if let base = item.baselineValue {
                                Text("Pre-op: \(item.key.formatDisplay(base, imperial: snap.usesImperial)) \(item.key.displayUnit(imperial: snap.usesImperial))")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    if let steadiness = snap.latestSteadinessPct {
                        Divider()
                        HStack {
                            Text("Steadiness")
                                .font(.caption2)
                            Spacer()
                            Text("\(String(format: "%.1f", steadiness))%")
                                .font(.caption2.bold().monospacedDigit())
                                .foregroundStyle(RecoveryPillar.gait.accentColor)
                        }
                    }
                } else {
                    Text("No gait snapshot yet.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 4)
        }
    }
}

// MARK: - Page 3: Quick Check-In

struct WatchCheckInPage: View {
    @EnvironmentObject private var session: WatchSessionManager

    @State private var painScore: Int = 2
    @State private var selectedMilestone: String? = "PT Session"
    @State private var didLogToast = false

    private let milestones = ["PT Session", "Long Walk", "Stairs", "Soreness", "Great Day", "Cane Free"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("Quick Check-In")
                    .font(.headline)

                HStack {
                    Button {
                        if painScore > 0 { painScore -= 1 }
                    } label: {
                        Image(systemName: "minus")
                    }
                    .buttonStyle(.bordered)

                    Spacer()
                    VStack(spacing: 0) {
                        Text("\(painScore)/10")
                            .font(.title3.bold().monospacedDigit())
                        Text("Pain")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()

                    Button {
                        if painScore < 10 { painScore += 1 }
                    } label: {
                        Image(systemName: "plus")
                    }
                    .buttonStyle(.bordered)
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4)], spacing: 4) {
                    ForEach(milestones, id: \.self) { tag in
                        Button {
                            selectedMilestone = (selectedMilestone == tag) ? nil : tag
                        } label: {
                            Text(tag)
                                .font(.system(size: 10, weight: .semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(selectedMilestone == tag ? RecoveryPillar.gait.accentColor : .secondary)
                    }
                }

                Button {
                    session.sendCheckIn(painScore: painScore, milestone: selectedMilestone)
                    WKInterfaceDevice.current().play(.success)
                    didLogToast = true
                    Task {
                        try? await Task.sleep(nanoseconds: 2_000_000_000)
                        didLogToast = false
                    }
                } label: {
                    Text(didLogToast ? "Logged!" : "Log Check-In")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(didLogToast ? .green : RecoveryPillar.gait.accentColor)

                if let recent = session.snapshot?.recentCheckIns.prefix(2), !recent.isEmpty {
                    Divider()
                    ForEach(Array(recent)) { item in
                        HStack {
                            Text("\(item.painScore)/10")
                                .font(.system(size: 10, weight: .bold).monospacedDigit())
                                .foregroundStyle(.orange)
                            Text(item.milestone ?? "Check-in")
                                .font(.system(size: 10))
                                .lineLimit(1)
                            Spacer()
                            Text(String(item.dateString.dropFirst(5)))
                                .font(.system(size: 9).monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .padding(.horizontal, 4)
        }
    }
}
