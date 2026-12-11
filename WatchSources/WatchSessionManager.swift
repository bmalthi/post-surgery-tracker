import Foundation
import WatchConnectivity

@MainActor
final class WatchSessionManager: NSObject, ObservableObject, WCSessionDelegate {
    @Published var snapshot: WatchRecoverySnapshot?
    @Published var isReachable = false
    @Published var statusMessage = "Waiting for iPhone snapshot..."

    private let cacheURL: URL = {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("watch_snapshot.json")
    }()

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    override init() {
        super.init()
        loadCachedSnapshot()
        if WCSession.isSupported() {
            let s = WCSession.default
            s.delegate = self
            s.activate()
        } else {
            statusMessage = "WatchConnectivity unavailable."
        }
    }

    private func loadCachedSnapshot() {
        guard FileManager.default.fileExists(atPath: cacheURL.path),
              let data = try? Data(contentsOf: cacheURL),
              let decoded = try? Self.decoder.decode(WatchRecoverySnapshot.self, from: data) else {
            return
        }
        snapshot = decoded
        statusMessage = "Loaded local snapshot."
    }

    private func saveSnapshot(_ snap: WatchRecoverySnapshot) {
        snapshot = snap
        if let data = try? Self.encoder.encode(snap) {
            try? data.write(to: cacheURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
    }

    func loadSamplePreview() {
        let sample = RecoveryAnalytics.makeWatchSnapshot(from: .makeSampleData(), isSyncDue: false)
        saveSnapshot(sample)
        statusMessage = "Loaded sample preview."
    }

    func requestSnapshotFromPhone() {
        guard WCSession.isSupported() else { return }
        let s = WCSession.default
        let ctx = s.receivedApplicationContext
        if !ctx.isEmpty {
            applyContext(ctx)
        }
        guard s.activationState == .activated, s.isReachable else { return }
        s.sendMessage(["command": "requestSnapshot"], replyHandler: { reply in
            Task { @MainActor in
                self.applyContext(reply)
            }
        }, errorHandler: nil)
    }

    func sendCheckIn(painScore: Int, milestone: String?) {
        let entry = CheckInEntry(
            painScore: painScore,
            milestone: milestone,
            note: nil,
            source: "Apple Watch"
        )

        if var current = snapshot {
            var updated = current.recentCheckIns
            updated.insert(entry, at: 0)
            current = WatchRecoverySnapshot(
                procedureName: current.procedureName,
                syncedAt: current.syncedAt,
                surgeryDateString: current.surgeryDateString,
                daysPostOp: current.daysPostOp,
                weeksPostOp: current.weeksPostOp,
                pillars: current.pillars,
                gaitMetrics: current.gaitMetrics,
                latestSteadinessPct: current.latestSteadinessPct,
                latestSteadinessDate: current.latestSteadinessDate,
                cadenceLabel: current.cadenceLabel,
                isSyncDue: current.isSyncDue,
                recentCheckIns: Array(updated.prefix(5)),
                usesImperial: current.usesImperial
            )
            saveSnapshot(current)
        }

        guard WCSession.isSupported(), let data = try? Self.encoder.encode(entry) else { return }
        let s = WCSession.default
        let payload: [String: Any] = ["checkIn": data]
        if s.isReachable {
            s.sendMessage(payload, replyHandler: { _ in
                Task { @MainActor in
                    self.statusMessage = "Check-in sent to iPhone."
                }
            }, errorHandler: { _ in
                s.transferUserInfo(payload)
                Task { @MainActor in
                    self.statusMessage = "Queued check-in for iPhone."
                }
            })
        } else {
            s.transferUserInfo(payload)
            statusMessage = "Queued check-in for iPhone."
        }
    }

    func requestPhoneSync() {
        guard WCSession.isSupported(), WCSession.default.isReachable else {
            statusMessage = "Open PostSurgery on iPhone to sync."
            return
        }
        statusMessage = "Requesting HealthKit sync on iPhone..."
        WCSession.default.sendMessage(["command": "requestSync"], replyHandler: { _ in
            Task { @MainActor in
                self.statusMessage = "Sync started on iPhone."
            }
        }, errorHandler: { err in
            Task { @MainActor in
                self.statusMessage = "Could not reach iPhone: \(err.localizedDescription)"
            }
        })
    }

    // MARK: - WCSessionDelegate (watchOS)

    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        let context = session.receivedApplicationContext
        let reachable = session.isReachable
        Task { @MainActor in
            self.isReachable = reachable
            self.applyContext(context)
            self.requestSnapshotFromPhone()
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor in
            self.isReachable = reachable
            if reachable {
                self.requestSnapshotFromPhone()
            }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in
            self.applyContext(applicationContext)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        Task { @MainActor in
            self.applyContext(message)
        }
    }

    private func applyContext(_ context: [String: Any]) {
        guard let data = context["snapshot"] as? Data,
              let snap = try? Self.decoder.decode(WatchRecoverySnapshot.self, from: data) else {
            return
        }
        saveSnapshot(snap)
        statusMessage = "Snapshot updated."
    }
}
