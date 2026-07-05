import HealthKit
import WatchKit

final class ExtensionDelegate: NSObject, WKExtensionDelegate {
    func handle(_ workoutConfiguration: HKWorkoutConfiguration) {
        Task { @MainActor in
            await WorkoutManager.shared.startWorkout(from: workoutConfiguration)
        }
    }
}
