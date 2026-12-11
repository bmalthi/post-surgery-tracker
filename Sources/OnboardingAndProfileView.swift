import SwiftUI

struct SurgeryProfileSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: LocalBufferStore
    @EnvironmentObject private var healthKit: HealthKitRecoveryService
    @EnvironmentObject private var watchManager: PhoneWatchSessionManager
    @EnvironmentObject private var reminders: ReminderScheduler

    let isOnboarding: Bool

    @State private var procedureName: String = ""
    @State private var procedureCategory: ProcedureCategory = .lowerLimb
    @State private var bodySide: String = "N/A"
    @State private var surgeryDate: Date = Date()
    @State private var preOpWindowDays: Int = 45
    @State private var cadence: RefreshCadence = .twiceWeekly
    @State private var unitPreference: UnitSystemPreference = .system
    @State private var acceptedDisclaimer: Bool = false
    @State private var showLegalSheet: Bool = false
    @State private var showBackupImporter: Bool = false

    private let procedurePresets: [(name: String, category: ProcedureCategory)] = [
        ("Hip Labral / Arthroscopy", .lowerLimb),
        ("Total Hip Replacement", .lowerLimb),
        ("Knee / ACL", .lowerLimb),
        ("Shoulder", .upperLimb),
        ("Ankle / Foot", .lowerLimb),
        ("Spine", .spineOrCore),
        ("General / Abdominal", .generalMedical),
    ]
    private let sides = ["Left", "Right", "Bilateral", "N/A"]

    private var requiresDisclaimerConsent: Bool {
        isOnboarding || !store.buffer.settings.hasAcceptedDisclaimer
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(procedurePresets, id: \.name) { preset in
                                Button(preset.name) {
                                    procedureName = preset.name
                                    procedureCategory = preset.category
                                }
                                .buttonStyle(.bordered)
                                .tint(procedureName == preset.name ? RecoveryPillar.gait.accentColor : .secondary)
                                .font(.caption)
                            }
                        }
                        .padding(.vertical, 4)
                    }

                    TextField("Procedure name", text: $procedureName)

                    Picker("Category", selection: $procedureCategory) {
                        ForEach(ProcedureCategory.allCases) { cat in
                            Text(cat.rawValue).tag(cat)
                        }
                    }

                    Picker("Side", selection: $bodySide) {
                        ForEach(sides, id: \.self) { s in
                            Text(s).tag(s)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Procedure")
                }

                Section("Timeline & Preferences") {
                    DatePicker("Surgery Date", selection: $surgeryDate, displayedComponents: .date)

                    Picker("Pre-Op Baseline Window", selection: $preOpWindowDays) {
                        Text("30 days").tag(30)
                        Text("45 days").tag(45)
                        Text("60 days").tag(60)
                        Text("90 days").tag(90)
                    }

                    Picker("Units", selection: $unitPreference) {
                        ForEach(UnitSystemPreference.allCases) { u in
                            Text(u.label).tag(u)
                        }
                    }

                    Picker("Sync Reminder Cadence", selection: $cadence) {
                        ForEach(RefreshCadence.allCases) { c in
                            Text(c.label).tag(c)
                        }
                    }
                }

                if requiresDisclaimerConsent {
                    Section {
                        Toggle("I understand this app is for personal wellness tracking only and is not medical advice.", isOn: $acceptedDisclaimer)
                            .font(.footnote)

                        Button {
                            showLegalSheet = true
                        } label: {
                            Label("Read Full Disclaimer, References & Privacy Policy", systemImage: "doc.text")
                                .font(.footnote)
                        }
                    } header: {
                        Text("Medical Disclaimer (Required)")
                    } footer: {
                        Text("100% on-device encrypted storage · Zero cloud servers or tracking.")
                    }
                }

                Section {
                    Button {
                        saveAndSync()
                    } label: {
                        Label(isOnboarding ? "Save & Sync Apple Health" : "Save & Resync Apple Health", systemImage: "arrow.triangle.2.circlepath")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(requiresDisclaimerConsent && !acceptedDisclaimer)

                    if isOnboarding {
                        Button("Use Sample 14-Month Demo Data") {
                            saveProfileOnly()
                            store.loadDemoData()
                            dismiss()
                        }
                        .frame(maxWidth: .infinity)
                        .disabled(!acceptedDisclaimer)

                        Button("Restore from Backup File (New iPhone)") {
                            showBackupImporter = true
                        }
                        .frame(maxWidth: .infinity)
                        .disabled(!acceptedDisclaimer)
                    }
                }
            }
            .navigationTitle(isOnboarding ? "Set Up Your Recovery" : "Edit Recovery Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if !isOnboarding {
                        Button("Cancel") { dismiss() }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveProfileOnly()
                        dismiss()
                    }
                    .disabled(requiresDisclaimerConsent && !acceptedDisclaimer)
                }
            }
            .sheet(isPresented: $showLegalSheet) {
                LegalAndPrivacySheet()
            }
            .backupRestoreFlow(isImporterPresented: $showBackupImporter) {
                let snap = RecoveryAnalytics.makeWatchSnapshot(from: store.buffer, isSyncDue: store.isSyncDue)
                watchManager.pushSnapshot(snap)
                dismiss()
            }
            .onAppear {
                let s = store.buffer.settings
                procedureName = s.procedureName
                procedureCategory = s.procedureCategory
                bodySide = s.bodySide
                surgeryDate = s.surgeryDate
                preOpWindowDays = s.preOpWindowDays
                cadence = s.cadence
                unitPreference = s.unitPreference
                acceptedDisclaimer = s.hasAcceptedDisclaimer
            }
        }
    }

    private func saveProfileOnly() {
        var s = store.buffer.settings
        let trimmed = procedureName.trimmingCharacters(in: .whitespacesAndNewlines)
        s.procedureName = trimmed.isEmpty ? "Surgery Recovery" : trimmed
        s.procedureCategory = procedureCategory
        s.bodySide = bodySide
        s.surgeryDate = RecoveryAnalytics.startOfDay(surgeryDate)
        s.preOpWindowDays = preOpWindowDays
        s.cadence = cadence
        s.unitPreference = unitPreference
        s.hasConfiguredProfile = true
        if requiresDisclaimerConsent {
            s.hasAcceptedDisclaimer = acceptedDisclaimer
        }
        store.updateSettings(s)
        let snap = RecoveryAnalytics.makeWatchSnapshot(from: store.buffer, isSyncDue: store.isSyncDue)
        watchManager.pushSnapshot(snap)
        Task { await reminders.applySchedule(for: s) }
    }

    private func saveAndSync() {
        saveProfileOnly()
        dismiss()
        Task {
            await healthKit.syncIncremental(into: store, fullResync: true)
            let snap = RecoveryAnalytics.makeWatchSnapshot(from: store.buffer, isSyncDue: store.isSyncDue)
            watchManager.pushSnapshot(snap)
        }
    }
}
