import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Backup File Encoding / Decoding (device migration)

/// A backup is the full on-device `RecoveryBuffer` as pretty-printed JSON — profile & settings,
/// pain/milestone check-ins, calibration, and every buffered daily metric (including 7-day
/// CoreMotion insights that cannot be re-pulled later). Older "Full Buffer (JSON)" exports use the
/// same format, so they can be restored too.
enum RecoveryBackup {
    enum BackupError: LocalizedError {
        case unreadable
        case notABackup
        case empty

        var errorDescription: String? {
            switch self {
            case .unreadable:
                return "The file couldn't be opened."
            case .notABackup:
                return "This file isn't a PostSurgery backup."
            case .empty:
                return "This backup doesn't contain any recovery data."
            }
        }
    }

    struct Summary {
        let dayCount: Int
        let firstDate: String?
        let lastDate: String?
        let checkInCount: Int
        let procedureName: String
        let surgeryDate: Date

        var text: String {
            var parts: [String] = []
            parts.append("\(procedureName) · surgery \(surgeryDate.formatted(date: .abbreviated, time: .omitted))")
            if let firstDate, let lastDate {
                parts.append("\(dayCount) days of metrics (\(firstDate) → \(lastDate))")
            } else {
                parts.append("No buffered metrics")
            }
            parts.append("\(checkInCount) pain/milestone check-in\(checkInCount == 1 ? "" : "s")")
            return parts.joined(separator: "\n")
        }
    }

    static func fileName(for date: Date = Date()) -> String {
        "PostSurgery-Backup-\(RecoveryAnalytics.yyyyMMdd(date)).json"
    }

    static func encode(_ buffer: RecoveryBuffer) throws -> Data {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        return try enc.encode(buffer)
    }

    static func decode(_ data: Data) throws -> RecoveryBuffer {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        guard let buffer = try? dec.decode(RecoveryBuffer.self, from: data) else {
            throw BackupError.notABackup
        }
        guard !buffer.dailyAggregates.isEmpty || !buffer.checkIns.isEmpty || buffer.settings.hasConfiguredProfile else {
            throw BackupError.empty
        }
        return buffer
    }

    /// Writes a dated backup file into a private temp folder for sharing.
    static func writeFile(_ buffer: RecoveryBuffer) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("Backup", isDirectory: true)
        try? FileManager.default.removeItem(at: dir)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(fileName())
        try encode(buffer).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        return url
    }

    /// Reads a backup chosen with the Files picker (handles security-scoped URLs).
    static func read(from url: URL) throws -> RecoveryBuffer {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { throw BackupError.unreadable }
        return try decode(data)
    }

    static func summary(of buffer: RecoveryBuffer) -> Summary {
        let dates = Set(buffer.dailyAggregates.map(\.date)).sorted()
        return Summary(
            dayCount: dates.count,
            firstDate: dates.first,
            lastDate: dates.last,
            checkInCount: buffer.checkIns.count,
            procedureName: buffer.settings.procedureName,
            surgeryDate: buffer.settings.surgeryDate
        )
    }
}

/// Lazily writes the backup file only when the user actually picks a share destination.
struct RecoveryBackupFile: Transferable {
    let buffer: RecoveryBuffer

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { item in
            SentTransferredFile(try RecoveryBackup.writeFile(item.buffer))
        }
        .suggestedFileName { _ in RecoveryBackup.fileName() }
    }
}

// MARK: - Restore Flow (file picker → summary → merge / replace → result)

private struct PendingRestore: Identifiable {
    let id = UUID()
    let buffer: RecoveryBuffer
    let summary: RecoveryBackup.Summary
}

private struct BackupRestoreFlowModifier: ViewModifier {
    @EnvironmentObject private var store: LocalBufferStore
    @EnvironmentObject private var reminders: ReminderScheduler

    @Binding var isImporterPresented: Bool
    var onRestored: (() -> Void)?

    @State private var pending: PendingRestore?
    @State private var showChoice = false
    @State private var resultTitle = ""
    @State private var resultMessage = ""
    @State private var showResult = false
    @State private var didRestore = false

    func body(content: Content) -> some View {
        content
            .fileImporter(
                isPresented: $isImporterPresented,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                handlePicked(result)
            }
            .confirmationDialog(
                "Restore This Backup?",
                isPresented: $showChoice,
                titleVisibility: .visible,
                presenting: pending
            ) { item in
                if store.hasUserData {
                    Button("Merge with Data on This iPhone") { apply(item, mode: .merge) }
                    Button("Replace All Data on This iPhone", role: .destructive) { apply(item, mode: .replace) }
                } else {
                    Button("Restore Backup") { apply(item, mode: .replace) }
                }
                Button("Cancel", role: .cancel) { pending = nil }
            } message: { item in
                Text(item.summary.text + (store.hasUserData
                    ? "\n\nMerge keeps this iPhone's data and fills gaps from the backup. Replace overwrites everything here."
                    : ""))
            }
            .alert(resultTitle, isPresented: $showResult) {
                Button("OK") {
                    if didRestore {
                        didRestore = false
                        onRestored?()
                        let settings = store.buffer.settings
                        Task { await reminders.applySchedule(for: settings) }
                    }
                }
            } message: {
                Text(resultMessage)
            }
    }

    private func handlePicked(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            do {
                let imported = try RecoveryBackup.read(from: url)
                pending = PendingRestore(buffer: imported, summary: RecoveryBackup.summary(of: imported))
                // Let the document picker finish dismissing before presenting the dialog.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { showChoice = true }
            } catch {
                presentResult(title: "Couldn't Restore", message: error.localizedDescription, restored: false)
            }
        case .failure(let error):
            presentResult(title: "Couldn't Open File", message: error.localizedDescription, restored: false)
        }
    }

    private func apply(_ item: PendingRestore, mode: LocalBufferStore.RestoreMode) {
        store.restore(from: item.buffer, mode: mode)
        pending = nil
        let s = RecoveryBackup.summary(of: store.buffer)
        presentResult(
            title: "Backup Restored",
            message: "This iPhone now has \(s.dayCount) days of metrics and \(s.checkInCount) check-ins. Sync Apple Health to grant access on this device and pull any newer data.",
            restored: true
        )
    }

    private func presentResult(title: String, message: String, restored: Bool) {
        resultTitle = title
        resultMessage = message
        didRestore = restored
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { showResult = true }
    }
}

extension View {
    /// Attaches the "Restore from Backup File" picker + confirmation flow.
    func backupRestoreFlow(isImporterPresented: Binding<Bool>, onRestored: (() -> Void)? = nil) -> some View {
        modifier(BackupRestoreFlowModifier(isImporterPresented: isImporterPresented, onRestored: onRestored))
    }
}
