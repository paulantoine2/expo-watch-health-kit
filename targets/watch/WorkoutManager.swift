import Foundation
import HealthKit

@MainActor
final class WorkoutManager: NSObject, ObservableObject {
    static let shared = WorkoutManager()

    @Published private(set) var isActive = false
    @Published private(set) var activityLabel = "No workout"
    @Published private(set) var heartRate: Int = 0
    @Published private(set) var elapsedSeconds: Int = 0
    @Published private(set) var statusMessage = "Ready"

    private let healthStore = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var timer: Timer?

    private override init() {
        super.init()
    }

    func requestAuthorization() async throws {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw WorkoutError.healthDataUnavailable
        }

        let typesToShare: Set<HKSampleType> = [HKObjectType.workoutType()]
        let typesToRead: Set<HKObjectType> = [
            HKObjectType.workoutType(),
            HKObjectType.quantityType(forIdentifier: .heartRate)!,
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
        ]

        try await healthStore.requestAuthorization(toShare: typesToShare, read: typesToRead)
    }

    func startWorkout(from configuration: HKWorkoutConfiguration) async {
        do {
            if !HKHealthStore.isHealthDataAvailable() {
                throw WorkoutError.healthDataUnavailable
            }

            try await requestAuthorization()

            let session = try HKWorkoutSession(healthStore: healthStore, configuration: configuration)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(
                healthStore: healthStore,
                workoutConfiguration: configuration
            )

            session.delegate = self
            builder.delegate = self

            self.session = session
            self.builder = builder

            let startDate = Date()
            session.startActivity(with: startDate)
            try await builder.beginCollection(at: startDate)

            isActive = true
            elapsedSeconds = 0
            heartRate = 0
            activityLabel = Self.label(for: configuration.activityType)
            statusMessage = "Workout started"
            startTimer(from: startDate)
        } catch {
            statusMessage = "Failed: \(error.localizedDescription)"
            resetSessionState()
        }
    }

    func endWorkout() async {
        guard let session, let builder else { return }

        do {
            let endDate = Date()
            session.end()
            try await builder.endCollection(at: endDate)
            try await builder.finishWorkout()

            statusMessage = "Workout saved"
        } catch {
            statusMessage = "End failed: \(error.localizedDescription)"
        }

        stopTimer()
        resetSessionState()
    }

    private func resetSessionState() {
        isActive = false
        session = nil
        builder = nil
    }

    private func startTimer(from startDate: Date) {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.elapsedSeconds = max(0, Int(Date().timeIntervalSince(startDate)))
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private static func label(for activityType: HKWorkoutActivityType) -> String {
        switch activityType {
        case .functionalStrengthTraining:
            return "Functional Strength"
        case .highIntensityIntervalTraining:
            return "HIIT"
        case .traditionalStrengthTraining:
            return "Strength"
        case .running:
            return "Running"
        case .cycling:
            return "Cycling"
        default:
            return "Workout"
        }
    }
}

extension WorkoutManager: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState,
        date: Date
    ) {
        Task { @MainActor in
            switch toState {
            case .running:
                statusMessage = "Running"
            case .ended:
                statusMessage = "Ended"
                isActive = false
                stopTimer()
            case .paused:
                statusMessage = "Paused"
            default:
                break
            }
        }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        Task { @MainActor in
            statusMessage = "Session error: \(error.localizedDescription)"
        }
    }
}

extension WorkoutManager: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    nonisolated func workoutBuilder(
        _ workoutBuilder: HKLiveWorkoutBuilder,
        didCollectDataOf collectedTypes: Set<HKSampleType>
    ) {
        guard collectedTypes.contains(HKObjectType.quantityType(forIdentifier: .heartRate)!) else {
            return
        }

        Task { @MainActor in
            guard let statistics = workoutBuilder.statistics(for: HKQuantityType(.heartRate)),
                  let quantity = statistics.mostRecentQuantity()
            else {
                return
            }

            heartRate = Int(quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute())))
        }
    }
}

enum WorkoutError: LocalizedError {
    case healthDataUnavailable

    var errorDescription: String? {
        switch self {
        case .healthDataUnavailable:
            return "Health data is not available on this device."
        }
    }
}
