# expo-watch-health-kit

Demo project for Expo x Apple Watch x HealthKit.

Launch a live workout on Apple Watch from the iPhone app using `@kingstinct/react-native-healthkit` (`startWatchApp`) and a native watchOS companion built with `@bacons/apple-targets`.

## Stack

- **iPhone**: Expo 57 + `@kingstinct/react-native-healthkit` → `startWatchApp()`
- **Watch**: SwiftUI + `HKWorkoutSession` via `WKExtensionDelegate.handle(_:)`
- **Messaging**: `@plevo/expo-watch-connectivity` (optional ping/status)

## Get started

1. Install dependencies

   ```bash
   npm install
   ```

2. Generate native projects (required — HealthKit does not work in Expo Go)

   ```bash
   npx expo prebuild -p ios --clean
   ```

3. Build and run on a physical iPhone + paired Apple Watch

   ```bash
   npx expo run:ios
   ```

   In Xcode, also build/run the **watch** scheme onto the paired Watch.

## Usage

1. Open the **Workout** tab on iPhone
2. Tap **Authorize HealthKit**
3. Tap **Start on Apple Watch**
4. The watch companion receives the `HKWorkoutConfiguration` and starts an `HKWorkoutSession`
5. End the session from the Watch UI

## Notes

- Requires a real device (HealthKit is not available in Simulator for workouts)
- Apple Developer account with **HealthKit** capability enabled
- The watch app must be installed on the paired Watch before `startWatchApp` succeeds
