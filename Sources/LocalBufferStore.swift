import Foundation
import SwiftUI

@MainActor
final class LocalBufferStore: ObservableObject {
    @Published private(set) var buffer: RecoveryBuffer

    private let fileManager = FileManager.default

    var bufferFileURL: URL {
        documentsDir.appendingPathComponent("recovery_buffer.json")
    }

    var exportsDir: URL {
        let dir = documentsDir.appendingPathComponent("Exports", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private var documentsDir: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    init() {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("recovery_buffer.json")
        if FileManager.default.fileExists(atPath: url.path),
           let data = try? Data(contentsOf: url),
           let decoded = try? Self.decoder.decode(RecoveryBuffer.self, from: data) {
            self.buffer = decoded
        } else {
            self.buffer = .empty()
        }
    }

    private static let compactEncoder: JSONEncoder = {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        return enc
    }()

    private static let prettyEncoder: JSONEncoder = {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        return enc
    }()

    private static let decoder: JSONDecoder = {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return dec
    }()

    private func save() {
        do {
            let data = try Self.compactEncoder.encode(buffer)
            try data.write(to: bufferFileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            print("Failed to save local buffer: \(error)")
        }
    }

    var isSyncDue: Bool {
        guard let interval = buffer.settings.cadence.intervalDays else { return false }
        guard let last = buffer.lastSyncedAt else { return true }
        let days = RecoveryAnalytics.daysBetween(last, Date())
        return days >= interval
    }

    var bufferByteSize: Int64 {
        (try? fileManager.attributesOfItem(atPath: bufferFileURL.path)[.size] as? Int64) ?? 0
    }

    var bufferedDayCount: Int {
        Set(buffer.dailyAggregates.map(\.date)).count
    }

    var dateSpanText: String {
        let dates = buffer.dailyAggregates.map(\.date).sorted()
        guard let first = dates.first, let last = dates.last else { return "Empty" }
        return "\(first) → \(last)"
    }

    func merge(aggregates: [DailyMetricAggregate], syncedAt: Date = Date(), schemaVersion: Int = RecoveryBuffer.currentSchemaVersion) {
        var map: [String: DailyMetricAggregate] = [:]
        for item in buffer.dailyAggregates {
            map[item.id] = item
        }
        for item in aggregates {
            map[item.id] = item
        }
        buffer.dailyAggregates = map.values.sorted {
            if $0.date != $1.date { return $0.date < $1.date }
            return $0.metric.rawValue < $1.metric.rawValue
        }
        buffer.schemaVersion = schemaVersion
        buffer.lastSyncedAt = syncedAt
        buffer.revision = UUID()
        save()
    }

    func updateSettings(_ settings: RecoverySettings) {
        buffer.settings = settings
        buffer.revision = UUID()
        save()
    }

    func addCheckIn(_ entry: CheckInEntry) {
        if !buffer.checkIns.contains(where: { $0.id == entry.id }) {
            buffer.checkIns.append(entry)
            buffer.checkIns.sort { $0.timestamp > $1.timestamp }
            buffer.revision = UUID()
            save()
        }
    }

    func deleteCheckIn(id: UUID) {
        buffer.checkIns.removeAll { $0.id == id }
        buffer.revision = UUID()
        save()
    }

    func loadDemoData() {
        var currentSettings = buffer.settings
        if !currentSettings.hasConfiguredProfile {
            currentSettings.surgeryDate = RecoveryAnalytics.addDays(Date(), -49)
        }
        var sample = RecoveryBuffer.makeSampleData(surgeryDate: currentSettings.surgeryDate)
        currentSettings.calibration = sample.settings.calibration
        sample.settings = currentSettings
        sample.revision = UUID()
        buffer = sample
        save()
    }

    func clearBuffer() {
        buffer = .empty(settings: buffer.settings)
        save()
    }

    // MARK: - Backup Restore (Device Migration)

    enum RestoreMode {
        /// Keep everything on this device; fill gaps from the backup (device data wins on the same day/metric).
        case merge
        /// Discard this device's buffer and adopt the backup wholesale (profile, check-ins, metrics).
        case replace
    }

    var hasUserData: Bool {
        !buffer.dailyAggregates.isEmpty || !buffer.checkIns.isEmpty
    }

    func restore(from imported: RecoveryBuffer, mode: RestoreMode) {
        switch mode {
        case .replace:
            var next = imported
            next.settings.hasConfiguredProfile = true
            next.settings.hasAcceptedDisclaimer = true
            next.schemaVersion = min(imported.schemaVersion, RecoveryBuffer.currentSchemaVersion)
            next.revision = UUID()
            buffer = next

        case .merge:
            var map: [String: DailyMetricAggregate] = [:]
            for item in imported.dailyAggregates { map[item.id] = item }
            for item in buffer.dailyAggregates { map[item.id] = item }
            buffer.dailyAggregates = map.values.sorted {
                if $0.date != $1.date { return $0.date < $1.date }
                return $0.metric.rawValue < $1.metric.rawValue
            }

            var seen = Set(buffer.checkIns.map(\.id))
            for entry in imported.checkIns where !seen.contains(entry.id) {
                buffer.checkIns.append(entry)
                seen.insert(entry.id)
            }
            buffer.checkIns.sort { $0.timestamp > $1.timestamp }

            if !buffer.settings.hasConfiguredProfile {
                buffer.settings = imported.settings
            } else if buffer.settings.calibration == nil {
                buffer.settings.calibration = imported.settings.calibration
            }
            buffer.settings.hasConfiguredProfile = true
            buffer.settings.hasAcceptedDisclaimer = true

            buffer.lastSyncedAt = [buffer.lastSyncedAt, imported.lastSyncedAt].compactMap { $0 }.max()
            buffer.schemaVersion = min(buffer.schemaVersion, imported.schemaVersion, RecoveryBuffer.currentSchemaVersion)
            buffer.revision = UUID()
        }
        save()
    }

    // MARK: - Exports (On-Device Only)

    func exportBufferJSON() -> URL? {
        let dest = exportsDir.appendingPathComponent("post_surgery_buffer.json")
        do {
            let data = try Self.prettyEncoder.encode(buffer)
            try data.write(to: dest, options: [.atomic])
            return dest
        } catch {
            print("JSON export failed: \(error)")
            return nil
        }
    }

    func exportDailyCSV() -> URL? {
        let dest = exportsDir.appendingPathComponent("post_surgery_daily_aggregates.csv")
        var lines: [String] = ["metric,date,n,mean,median,min,max,sum"]
        for r in buffer.dailyAggregates {
            let med = r.median.map { String(format: "%.4f", $0) } ?? ""
            let minS = r.minVal.map { String(format: "%.4f", $0) } ?? ""
            let maxS = r.maxVal.map { String(format: "%.4f", $0) } ?? ""
            let sumS = r.sumVal.map { String(format: "%.4f", $0) } ?? ""
            lines.append("\(r.metric.rawValue),\(r.date),\(r.count),\(String(format: "%.4f", r.mean)),\(med),\(minS),\(maxS),\(sumS)")
        }
        do {
            try lines.joined(separator: "\n").write(to: dest, atomically: true, encoding: .utf8)
            return dest
        } catch {
            print("CSV export failed: \(error)")
            return nil
        }
    }

    func renderPNG<V: View>(view: V, filename: String, size: CGSize) -> URL? {
        let wrapped = view
            .frame(width: size.width, height: size.height)
            .background(Color.white)
            .environment(\.colorScheme, .light)

        let renderer = ImageRenderer(content: wrapped)
        renderer.scale = 3.0
        guard let image = renderer.uiImage, let data = image.pngData() else {
            return nil
        }
        let dest = exportsDir.appendingPathComponent(filename)
        do {
            try data.write(to: dest, options: [.atomic])
            return dest
        } catch {
            print("PNG export failed: \(error)")
            return nil
        }
    }
}
