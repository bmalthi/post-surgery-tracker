import Foundation
import WatchConnectivity

@MainActor
final class PhoneWatchSessionManager: NSObject, ObservableObject, WCSessionDelegate {
    @Published var isPaired = false
    @Published var isWatchAppInstalled = false
    @Published var isReachable = false
    @Published var lastPushDate: Date?
    @Published var statusText = "Checking Apple Watch..."

    var onCheckInReceived: ((CheckInEntry) -> Void)?
    var onSyncRequested: (() -> Void)?

    private var latestSnapshot: WatchRecoverySnapshot?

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
        if WCSession.isSupported() {
            let session = WCSession.default
            session.delegate = self
            session.activate()
        } else {
            statusText = "WatchConnectivity unavailable."
        }
    }

    func refreshState() {
        guard WCSession.isSupported() else { return }
        let s = WCSession.default
        isPaired = s.isPaired
        isWatchAppInstalled = s.isWatchAppInstalled
        isReachable = s.isReachable

        if !s.isPaired {
            statusText = "No Apple Watch paired."
        } else if !s.isWatchAppInstalled {
            statusText = "Install Recovery companion from the Watch app or Xcode."
        } else if s.isReachable {
            statusText = "Watch companion reachable."
        } else {
            statusText = "Watch paired; snapshot updates automatically in background."
        }
    }

    func pushSnapshot(_ snapshot: WatchRecoverySnapshot) {
        latestSnapshot = snapshot
        flushLatestSnapshot()
    }

    private func flushLatestSnapshot() {
        guard let snapshot = latestSnapshot, WCSession.isSupported() else { return }
        let s = WCSession.default
        guard s.activationState == .activated else { return }
        do {
            let data = try Self.encoder.encode(snapshot)
            try s.updateApplicationContext(["snapshot": data])
            if s.isReachable {
                s.sendMessage(["snapshot": data], replyHandler: nil, errorHandler: nil)
            }
            lastPushDate = Date()
        } catch {
            print("Failed to push watch snapshot: \(error)")
        }
    }

    private func handleIncomingPayload(_ dict: [String: Any]) {
        if let checkInData = dict["checkIn"] as? Data,
           let entry = try? Self.decoder.decode(CheckInEntry.self, from: checkInData) {
            Task { @MainActor in
                self.onCheckInReceived?(entry)
            }
        }
        if let cmd = dict["command"] as? String, cmd == "requestSync" {
            Task { @MainActor in
                self.onSyncRequested?()
            }
        }
    }

    // MARK: - WCSessionDelegate

    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        Task { @MainActor in
            self.refreshState()
            self.flushLatestSnapshot()
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in
            self.refreshState()
            self.flushLatestSnapshot()
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in
            self.refreshState()
            self.flushLatestSnapshot()
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        Task { @MainActor in
            self.handleIncomingPayload(message)
        }
    }

    nonisolated func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        if let cmd = message["command"] as? String, cmd == "requestSnapshot" {
            Task { @MainActor in
                if let snap = self.latestSnapshot, let data = try? Self.encoder.encode(snap) {
                    replyHandler(["snapshot": data])
                } else {
                    replyHandler(["status": "empty"])
                }
            }
            return
        }
        Task { @MainActor in
            self.handleIncomingPayload(message)
        }
        replyHandler(["status": "ok"])
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        Task { @MainActor in
            self.handleIncomingPayload(userInfo)
        }
    }
}
