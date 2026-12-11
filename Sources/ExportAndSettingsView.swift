import SwiftUI
import UserNotifications

struct ExportAndSettingsView: View {
    @EnvironmentObject private var store: LocalBufferStore
    @EnvironmentObject private var healthKit: HealthKitRecoveryService
    @EnvironmentObject private var watchManager: PhoneWatchSessionManager
    @EnvironmentObject private var reminders: ReminderScheduler

    @State private var scorecardPNGURL: URL?
    @State private var gaitPNGURL: URL?
    @State private var volumePNGURL: URL?
    @State private var physiologyPNGURL: URL?
    @State private var csvURL: URL?
    @State private var showClearConfirm = false
    @State private var showProfileSheet = false
    @State private var showLegalSheet = false
    @State private var showBackupImporter = false

    private var appVersionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "v\(version) (\(build)) · 100% On-Device"
    }

    private let weekdayOptions: [(Int, String)] = [
        (1, "Sunday"),
        (2, "Monday"),
        (3, "Tuesday"),
        (4, "Wednesday"),
        (5, "Thursday"),
        (6, "Friday"),
        (7, "Saturday"),
    ]

    private let hourOptions: [Int] = Array(7...20)

    private var surgeryDateBinding: Binding<Date> {
        Binding(
            get: { store.buffer.settings.surgeryDate },
            set: { newVal in
                var s = store.buffer.settings
                s.surgeryDate = RecoveryAnalytics.startOfDay(newVal)
                store.updateSettings(s)
            }
        )
    }

    private var preOpWindowBinding: Binding<Int> {
        Binding(
            get: { store.buffer.settings.preOpWindowDays },
            set: { newVal in
                var s = store.buffer.settings
                s.preOpWindowDays = newVal
                store.updateSettings(s)
            }
        )
    }

    private var cadenceBinding: Binding<RefreshCadence> {
        Binding(
            get: { store.buffer.settings.cadence },
            set: { newVal in
                var s = store.buffer.settings
                s.cadence = newVal
                store.updateSettings(s)
                Task { await reminders.applySchedule(for: s) }
            }
        )
    }

    private var reminderWeekdayBinding: Binding<Int> {
        Binding(
            get: { store.buffer.settings.reminderWeekday },
            set: { newVal in
                var s = store.buffer.settings
                s.reminderWeekday = newVal
                store.updateSettings(s)
                Task { await reminders.applySchedule(for: s) }
            }
        )
    }

    private var reminderHourBinding: Binding<Int> {
        Binding(
            get: { store.buffer.settings.reminderHour },
            set: { newVal in
                var s = store.buffer.settings
                s.reminderHour = newVal
                store.updateSettings(s)
                Task { await reminders.applySchedule(for: s) }
            }
        )
    }

    private var enableCoreMotionBinding: Binding<Bool> {
        Binding(
            get: { store.buffer.settings.enableCoreMotionInsights },
            set: { newVal in
                var s = store.buffer.settings
                s.enableCoreMotionInsights = newVal
                store.updateSettings(s)
            }
        )
    }

    private var unitPreferenceBinding: Binding<UnitSystemPreference> {
        Binding(
            get: { store.buffer.settings.unitPreference },
            set: { newVal in
                var s = store.buffer.settings
                s.unitPreference = newVal
                store.updateSettings(s)
                let snap = RecoveryAnalytics.makeWatchSnapshot(from: store.buffer, isSyncDue: store.isSyncDue)
                watchManager.pushSnapshot(snap)
            }
        )
    }

    private var notificationStatusLabel: (text: String, color: Color) {
        switch reminders.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return ("Allowed", .green)
        case .denied:
            return ("Denied — enable in iOS Settings", .red)
        case .notDetermined:
            return ("Not Set", .secondary)
        @unknown default:
            return ("Unknown", .secondary)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Recovery Profile & Timeline") {
                    HStack {
                        Text("Procedure")
                        Spacer()
                        Text("\(store.buffer.settings.procedureName)\(store.buffer.settings.bodySide != "N/A" ? " (\(store.buffer.settings.bodySide))" : "")")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    DatePicker(
                        "Surgery Date",
                        selection: surgeryDateBinding,
                        displayedComponents: .date
                    )

                    Picker("Pre-Op Baseline Window", selection: preOpWindowBinding) {
                        Text("30 days").tag(30)
                        Text("45 days").tag(45)
                        Text("60 days").tag(60)
                        Text("90 days").tag(90)
                    }

                    Picker("Units", selection: unitPreferenceBinding) {
                        ForEach(UnitSystemPreference.allCases) { u in
                            Text(u.label).tag(u)
                        }
                    }

                    Button("Edit Procedure & Side...") {
                        showProfileSheet = true
                    }
                }

                Section {
                    Picker("Reminder Cadence", selection: cadenceBinding) {
                        ForEach(RefreshCadence.allCases) { c in
                            Text(c.label).tag(c)
                        }
                    }

                    if store.buffer.settings.cadence == .weekly {
                        Picker("Reminder Day", selection: reminderWeekdayBinding) {
                            ForEach(weekdayOptions, id: \.0) { day, name in
                                Text(name).tag(day)
                            }
                        }

                        Picker("Reminder Time", selection: reminderHourBinding) {
                            ForEach(hourOptions, id: \.self) { hr in
                                Text(formatHour(hr)).tag(hr)
                            }
                        }
                    }

                    if store.buffer.settings.cadence != .manual {
                        HStack {
                            Text("Notifications")
                            Spacer()
                            Text(notificationStatusLabel.text)
                                .font(.caption)
                                .foregroundStyle(notificationStatusLabel.color)
                        }

                        if let nextDue = store.buffer.nextSyncDueDate {
                            HStack {
                                Text("Next Check-In Due")
                                Spacer()
                                Text(nextDue.formatted(date: .abbreviated, time: .omitted))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(store.isSyncDue ? .orange : .secondary)
                            }
                        }
                    }

                    HStack {
                        Text("Storage Mode")
                        Spacer()
                        Label("100% On-Device (No Cloud)", systemImage: "lock.shield")
                            .font(.caption)
                            .foregroundStyle(.green)
                    }

                    HStack {
                        Text("Buffered Days")
                        Spacer()
                        Text("\(store.bufferedDayCount) days (\(store.dateSpanText))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    HStack {
                        Text("Local Buffer Size")
                        Spacer()
                        Text(ByteCountFormatter.string(fromByteCount: store.bufferByteSize, countStyle: .file))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Local Buffer & Cadence")
                } footer: {
                    Text("HealthKit metrics persist indefinitely. CoreMotion insights pull your rolling 7-day sensor window — Every 3 Days (+ a Day-6 backup alert if ignored) keeps them gap-free.")
                }

                Section {
                    let cal = store.buffer.settings.calibration ?? .standardDefault
                    HStack {
                        Text("Source")
                        Spacer()
                        Text(cal.source.rawValue)
                            .font(.caption.bold())
                            .foregroundStyle(cal.source == .populationDefault ? .secondary : RecoveryPillar.gait.accentColor)
                    }

                    HStack {
                        Text("Calibrated Strides")
                        Spacer()
                        let imp = store.buffer.settings.usesImperial
                        let scale = imp ? (100.0 / 2.54) : 100.0
                        let unit = imp ? "in" : "cm"
                        Text(String(
                            format: imp ? "%.1f / %.1f / %.1f %@" : "%.0f / %.0f / %.0f %@",
                            cal.sustainedStrideM * scale,
                            cal.shortWalkStrideM * scale,
                            cal.indoorStrideM * scale,
                            unit
                        ))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    }

                    HStack {
                        Text("Steady Cadence & 10m Cutoffs")
                        Spacer()
                        Text(String(
                            format: "%.0f spm · ≥%.0f / ≥%.0f steps",
                            cal.naturalCadenceSpm,
                            cal.sustainedSteps10Min,
                            cal.shortSteps10Min
                        ))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    }

                    HStack {
                        Text("Watch Indoor Factor")
                        Spacer()
                        Text(String(format: "%.2f×", cal.watchIndoorDiscount))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    Toggle("7-Day CoreMotion Insights", isOn: enableCoreMotionBinding)

                    Button {
                        Task {
                            await healthKit.syncIncremental(into: store, fullResync: false)
                            let snap = RecoveryAnalytics.makeWatchSnapshot(from: store.buffer, isSyncDue: store.isSyncDue)
                            watchManager.pushSnapshot(snap)
                            await reminders.applySchedule(for: store.buffer.settings)
                        }
                    } label: {
                        Label("Recalibrate & Sync Now", systemImage: "figure.walk.motion")
                    }
                    .disabled(healthKit.isSyncing)
                } header: {
                    Text("Personal Motion Calibration")
                } footer: {
                    Text("Learns your sustained, short, and indoor stride plus daytime fatigue & sitting streaks from 7-day CoreMotion + pre-op HealthKit step length (falls back to HealthKit height or defaults).")
                }

                Section("Export Charts & Data (3× Retina PNGs)") {
                    Button {
                        generateExports()
                    } label: {
                        Label("Refresh All Export Files", systemImage: "wand.and.stars")
                    }
                    .disabled(store.buffer.dailyAggregates.isEmpty)

                    if let scorecardPNGURL {
                        ShareLink(item: scorecardPNGURL) {
                            Label("Share 4-Pillar Scorecard (PNG)", systemImage: "chart.xyaxis.line")
                        }
                    }
                    if let gaitPNGURL {
                        ShareLink(item: gaitPNGURL) {
                            Label("Share Gait Mechanics 2×2 (PNG)", systemImage: "figure.walk")
                        }
                    }
                    if let volumePNGURL {
                        ShareLink(item: volumePNGURL) {
                            Label("Share Movement Volume 26w+Daily (PNG)", systemImage: "chart.bar.fill")
                        }
                    }
                    if let physiologyPNGURL {
                        ShareLink(item: physiologyPNGURL) {
                            Label("Share Internal Physiology 2×2 (PNG)", systemImage: "heart.text.square")
                        }
                    }
                    if let csvURL {
                        ShareLink(item: csvURL) {
                            Label("Share Daily Aggregates (CSV)", systemImage: "tablecells")
                        }
                    }
                }

                Section {
                    ShareLink(
                        item: RecoveryBackupFile(buffer: store.buffer),
                        preview: SharePreview(
                            RecoveryBackup.fileName(),
                            image: Image(systemName: "externaldrive.badge.checkmark")
                        )
                    ) {
                        Label("Export Backup File", systemImage: "square.and.arrow.up.on.square")
                    }
                    .disabled(!store.hasUserData && !store.buffer.settings.hasConfiguredProfile)

                    Button {
                        showBackupImporter = true
                    } label: {
                        Label("Restore from Backup File…", systemImage: "square.and.arrow.down.on.square")
                    }
                } header: {
                    Text("Backup & Restore (Move to a New iPhone)")
                } footer: {
                    Text("One JSON file with your profile, pain check-ins, and every buffered daily metric — including 7-day motion insights that can't be re-pulled later. Save it to Files or AirDrop it to your new iPhone, then tap Restore. The file is unencrypted health data, so keep it somewhere private. iCloud backups and Quick Start transfers also carry this app's data automatically.")
                }

                Section("Apple Watch Companion") {
                    HStack {
                        Text("Status")
                        Spacer()
                        Text(watchManager.isReachable ? "Connected" : (watchManager.isWatchAppInstalled ? "Installed" : "Not Installed"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Text(watchManager.statusText)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Button {
                        let snap = RecoveryAnalytics.makeWatchSnapshot(
                            from: store.buffer,
                            isSyncDue: store.isSyncDue
                        )
                        watchManager.pushSnapshot(snap)
                    } label: {
                        Label("Push Snapshot to Watch Now", systemImage: "applewatch.radiowaves.left.and.right")
                    }
                }

                Section("Buffer Tools") {
                    Button {
                        Task {
                            await healthKit.syncIncremental(into: store, fullResync: true)
                            let snap = RecoveryAnalytics.makeWatchSnapshot(from: store.buffer, isSyncDue: store.isSyncDue)
                            watchManager.pushSnapshot(snap)
                            await reminders.applySchedule(for: store.buffer.settings)
                        }
                    } label: {
                        Label("Full Multi-Year Resync from Apple Health", systemImage: "arrow.clockwise")
                    }
                    .disabled(healthKit.isSyncing)

                    Button {
                        store.loadDemoData()
                        generateExports()
                    } label: {
                        Label("Load Sample Recovery Data", systemImage: "sparkles")
                    }

                    Button(role: .destructive) {
                        showClearConfirm = true
                    } label: {
                        Label("Clear Local Buffer", systemImage: "trash")
                    }
                }

                Section("About, Medical Disclaimer & Privacy") {
                    Button {
                        showLegalSheet = true
                    } label: {
                        Label("Disclaimer, References & Privacy Policy", systemImage: "doc.text.magnifyingglass")
                    }

                    HStack {
                        Text("Version")
                        Spacer()
                        Text(appVersionText)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Export & Setup")
            .onAppear {
                Task { await reminders.refreshAuthorizationStatus() }
                if !store.buffer.dailyAggregates.isEmpty && csvURL == nil {
                    generateExports()
                }
            }
            .onChange(of: store.buffer.lastSyncedAt) { _, _ in
                if !store.buffer.dailyAggregates.isEmpty {
                    generateExports()
                }
            }
            .onChange(of: store.buffer.settings) { _, _ in
                if !store.buffer.dailyAggregates.isEmpty {
                    generateExports()
                }
            }
            .sheet(isPresented: $showProfileSheet) {
                SurgeryProfileSheet(isOnboarding: false)
            }
            .sheet(isPresented: $showLegalSheet) {
                LegalAndPrivacySheet()
            }
            .backupRestoreFlow(isImporterPresented: $showBackupImporter) {
                let snap = RecoveryAnalytics.makeWatchSnapshot(from: store.buffer, isSyncDue: store.isSyncDue)
                watchManager.pushSnapshot(snap)
                if !store.buffer.dailyAggregates.isEmpty {
                    generateExports()
                }
            }
            .confirmationDialog("Clear all buffered metrics and check-ins from this device?", isPresented: $showClearConfirm, titleVisibility: .visible) {
                Button("Clear Local Buffer", role: .destructive) {
                    store.clearBuffer()
                    scorecardPNGURL = nil
                    gaitPNGURL = nil
                    volumePNGURL = nil
                    physiologyPNGURL = nil
                    csvURL = nil
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    private func formatHour(_ hr: Int) -> String {
        if hr == 12 { return "12:00 PM" }
        if hr > 12 { return "\(hr - 12):00 PM" }
        return "\(hr):00 AM"
    }

    private func generateExports() {
        Task { @MainActor in
            let stamp = RecoveryAnalytics.yyyyMMdd(Date())
            scorecardPNGURL = store.renderPNG(
                view: ExportableScorecardView(buffer: store.buffer),
                filename: "recovery_scorecard_\(stamp).png",
                size: CGSize(width: 700, height: 410)
            )
            await Task.yield()
            gaitPNGURL = store.renderPNG(
                view: ExportableGaitCardView(buffer: store.buffer),
                filename: "movement_quality_gait_\(stamp).png",
                size: CGSize(width: 700, height: 470)
            )
            await Task.yield()
            volumePNGURL = store.renderPNG(
                view: ExportableVolumeCardView(buffer: store.buffer),
                filename: "movement_volume_\(stamp).png",
                size: CGSize(width: 700, height: 470)
            )
            await Task.yield()
            physiologyPNGURL = store.renderPNG(
                view: ExportablePhysiologyCardView(buffer: store.buffer),
                filename: "internal_physiology_\(stamp).png",
                size: CGSize(width: 700, height: 470)
            )
            await Task.yield()
            csvURL = store.exportDailyCSV()
        }
    }
}
