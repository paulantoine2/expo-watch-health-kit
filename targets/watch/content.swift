/**
 * Example watchOS App Implementation
 *
 * Handles workouts launched from the iPhone via HealthKit startWatchApp,
 * plus WatchConnectivity messaging with the paired iPhone app.
 */

import SwiftUI
import WatchConnectivity

// MARK: - Watch Connectivity Manager

@MainActor
class WatchConnectivityManager: NSObject, ObservableObject {
    static let shared = WatchConnectivityManager()

    @Published var isReachable = false
    @Published var receivedMessage: [String: Any]?
    @Published var applicationContext: [String: Any] = [:]

    private var session: WCSession?

    override init() {
        super.init()

        if WCSession.isSupported() {
            session = WCSession.default
            session?.delegate = self
            session?.activate()
        }
    }

    func sendMessage(_ message: [String: Any]) async throws -> [String: Any] {
        guard let session = session, session.isReachable else {
            throw WatchConnectivityError.notReachable
        }

        return try await withCheckedThrowingContinuation { continuation in
            session.sendMessage(message, replyHandler: { reply in
                continuation.resume(returning: reply)
            }, errorHandler: { error in
                continuation.resume(throwing: error)
            })
        }
    }

    func updateApplicationContext(_ context: [String: Any]) throws {
        try session?.updateApplicationContext(context)
    }

    func transferUserInfo(_ userInfo: [String: Any]) {
        session?.transferUserInfo(userInfo)
    }
}

extension WatchConnectivityManager: WCSessionDelegate {
    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        Task { @MainActor in
            self.isReachable = session.isReachable
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in
            self.isReachable = session.isReachable
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        Task { @MainActor in
            self.receivedMessage = message
            self.handleMessage(message)
        }
    }

    nonisolated func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        Task { @MainActor in
            self.receivedMessage = message
            let reply = self.handleMessageWithReply(message)
            replyHandler(reply)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in
            self.applicationContext = applicationContext
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        Task { @MainActor in
            self.handleUserInfo(userInfo)
        }
    }

    @MainActor
    private func handleMessage(_ message: [String: Any]) {
        print("Received message: \(message)")
    }

    @MainActor
    private func handleMessageWithReply(_ message: [String: Any]) -> [String: Any] {
        if let action = message["action"] as? String {
            switch action {
            case "ping":
                return ["status": "pong", "timestamp": Date().timeIntervalSince1970]
            case "getData":
                return ["data": "Hello from Watch!"]
            default:
                return ["status": "unknown_action"]
            }
        }
        return ["status": "ok"]
    }

    @MainActor
    private func handleUserInfo(_ userInfo: [String: Any]) {
        print("Received user info: \(userInfo)")
    }
}

enum WatchConnectivityError: Error, LocalizedError {
    case notReachable
    case notSupported

    var errorDescription: String? {
        switch self {
        case .notReachable:
            return "iPhone is not reachable"
        case .notSupported:
            return "WatchConnectivity is not supported"
        }
    }
}

// MARK: - SwiftUI View

struct ContentView: View {
    @StateObject private var connectivity = WatchConnectivityManager.shared
    @StateObject private var workout = WorkoutManager.shared
    @State private var lastReply = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    Circle()
                        .fill(workout.isActive ? Color.green : Color.orange)
                        .frame(width: 10, height: 10)
                    Text(workout.isActive ? "Workout active" : "Waiting for iPhone")
                        .font(.caption)
                }

                VStack(spacing: 4) {
                    Text(workout.activityLabel)
                        .font(.headline)
                    Text(formatElapsed(workout.elapsedSeconds))
                        .font(.title3.monospacedDigit())
                    if workout.heartRate > 0 {
                        Text("\(workout.heartRate) bpm")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Text(workout.statusMessage)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                if workout.isActive {
                    Button("End workout") {
                        Task {
                            await workout.endWorkout()
                        }
                    }
                    .tint(.red)
                }

                Divider()

                HStack {
                    Circle()
                        .fill(connectivity.isReachable ? Color.green : Color.red)
                        .frame(width: 10, height: 10)
                    Text(connectivity.isReachable ? "iPhone connected" : "iPhone offline")
                        .font(.caption2)
                }

                Button("Ping iPhone") {
                    Task {
                        do {
                            let reply = try await connectivity.sendMessage(["action": "ping"])
                            lastReply = String(describing: reply)
                        } catch {
                            lastReply = "Error: \(error.localizedDescription)"
                        }
                    }
                }
                .disabled(!connectivity.isReachable)

                if !lastReply.isEmpty {
                    Text(lastReply)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding()
        }
    }

    private func formatElapsed(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let remainder = seconds % 60
        return String(format: "%02d:%02d", minutes, remainder)
    }
}
