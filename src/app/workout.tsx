import { useWatchConnectivity } from "@/app/useWatchConnectivity";
import {
  isHealthDataAvailable,
  requestAuthorization,
  startWatchApp,
  WorkoutActivityType,
  WorkoutSessionLocationType,
} from "@kingstinct/react-native-healthkit";
import { useCallback, useState } from "react";
import {
  ActivityIndicator,
  Alert,
  Platform,
  ScrollView,
  StyleSheet,
  Text,
  TouchableOpacity,
  View,
} from "react-native";

type ActivityOption = {
  label: string;
  activityType: WorkoutActivityType;
  locationType: WorkoutSessionLocationType;
};

const ACTIVITY_OPTIONS: ActivityOption[] = [
  {
    label: "Functional Strength",
    activityType: WorkoutActivityType.functionalStrengthTraining,
    locationType: WorkoutSessionLocationType.indoor,
  },
  {
    label: "HIIT",
    activityType: WorkoutActivityType.highIntensityIntervalTraining,
    locationType: WorkoutSessionLocationType.indoor,
  },
  {
    label: "Traditional Strength",
    activityType: WorkoutActivityType.traditionalStrengthTraining,
    locationType: WorkoutSessionLocationType.indoor,
  },
  {
    label: "Outdoor Run",
    activityType: WorkoutActivityType.running,
    locationType: WorkoutSessionLocationType.outdoor,
  },
];

export default function WorkoutScreen() {
  const [selectedIndex, setSelectedIndex] = useState(0);
  const [isAuthorizing, setIsAuthorizing] = useState(false);
  const [isStarting, setIsStarting] = useState(false);
  const [isAuthorized, setIsAuthorized] = useState(false);
  const [log, setLog] = useState<string[]>([]);

  const { isWatchAppInstalled, isPaired, isActivated } = useWatchConnectivity();

  const addLog = useCallback((message: string) => {
    setLog((prev) => [
      `[${new Date().toLocaleTimeString()}] ${message}`,
      ...prev.slice(0, 19),
    ]);
  }, []);

  const handleAuthorize = async () => {
    setIsAuthorizing(true);
    try {
      const success = await requestAuthorization({
        toRead: [
          "HKQuantityTypeIdentifierHeartRate",
          "HKQuantityTypeIdentifierActiveEnergyBurned",
        ],
        toShare: ["HKWorkoutTypeIdentifier"],
      });
      setIsAuthorized(success);
      addLog(success ? "HealthKit authorized" : "HealthKit authorization declined");
    } catch (error) {
      addLog(
        `Authorization failed: ${error instanceof Error ? error.message : String(error)}`,
      );
    } finally {
      setIsAuthorizing(false);
    }
  };

  const handleStartWatchWorkout = async () => {
    const selected = ACTIVITY_OPTIONS[selectedIndex];

    if (!isPaired) {
      Alert.alert("Apple Watch required", "Pair an Apple Watch with this iPhone.");
      return;
    }

    if (!isWatchAppInstalled) {
      Alert.alert(
        "Watch app missing",
        "Install the watchOS companion app on your Apple Watch first.",
      );
      return;
    }

    setIsStarting(true);
    try {
      if (!isAuthorized) {
        setIsAuthorizing(true);
        const success = await requestAuthorization({
          toRead: [
            "HKQuantityTypeIdentifierHeartRate",
            "HKQuantityTypeIdentifierActiveEnergyBurned",
          ],
          toShare: ["HKWorkoutTypeIdentifier"],
        });
        setIsAuthorized(success);
        setIsAuthorizing(false);

        if (!success) {
          addLog("HealthKit authorization is required to start a workout.");
          return;
        }
      }

      addLog(`Launching ${selected.label} on Apple Watch...`);
      const launched = await startWatchApp({
        activityType: selected.activityType,
        locationType: selected.locationType,
      });

      addLog(
        launched
          ? "Watch app launched. Session should start on the Watch."
          : "startWatchApp returned false.",
      );
    } catch (error) {
      addLog(
        `Start failed: ${error instanceof Error ? error.message : String(error)}`,
      );
    } finally {
      setIsStarting(false);
    }
  };

  if (Platform.OS !== "ios") {
    return (
      <View style={styles.container}>
        <Text style={styles.title}>Watch Workout</Text>
        <Text style={styles.unsupported}>
          HealthKit and startWatchApp are only available on iOS.
        </Text>
      </View>
    );
  }

  return (
    <ScrollView style={styles.container} contentContainerStyle={styles.content}>
      <Text style={styles.title}>Watch Workout</Text>
      <Text style={styles.subtitle}>
        Uses @kingstinct/react-native-healthkit startWatchApp to launch a
        HealthKit session on your Apple Watch companion app.
      </Text>

      <View style={styles.section}>
        <Text style={styles.sectionTitle}>Status</Text>
        <StatusRow label="HealthKit" value={isHealthDataAvailable()} />
        <StatusRow label="Authorized" value={isAuthorized} />
        <StatusRow label="Watch paired" value={isPaired} />
        <StatusRow label="Watch app installed" value={isWatchAppInstalled} />
        <StatusRow label="WC activated" value={isActivated} />
      </View>

      <View style={styles.section}>
        <Text style={styles.sectionTitle}>Activity</Text>
        <View style={styles.chipRow}>
          {ACTIVITY_OPTIONS.map((option, index) => {
            const selected = index === selectedIndex;
            return (
              <TouchableOpacity
                key={option.label}
                style={[styles.chip, selected && styles.chipSelected]}
                onPress={() => setSelectedIndex(index)}
              >
                <Text style={[styles.chipText, selected && styles.chipTextSelected]}>
                  {option.label}
                </Text>
              </TouchableOpacity>
            );
          })}
        </View>
      </View>

      <View style={styles.section}>
        <TouchableOpacity
          style={[styles.primaryButton, isAuthorizing && styles.buttonDisabled]}
          onPress={handleAuthorize}
          disabled={isAuthorizing}
        >
          {isAuthorizing ? (
            <ActivityIndicator color="#fff" />
          ) : (
            <Text style={styles.primaryButtonText}>Authorize HealthKit</Text>
          )}
        </TouchableOpacity>

        <TouchableOpacity
          style={[
            styles.primaryButton,
            styles.startButton,
            (isStarting || !isWatchAppInstalled) && styles.buttonDisabled,
          ]}
          onPress={handleStartWatchWorkout}
          disabled={isStarting || !isWatchAppInstalled}
        >
          {isStarting ? (
            <ActivityIndicator color="#fff" />
          ) : (
            <Text style={styles.primaryButtonText}>Start on Apple Watch</Text>
          )}
        </TouchableOpacity>
      </View>

      <View style={styles.section}>
        <Text style={styles.sectionTitle}>Log</Text>
        {log.length === 0 ? (
          <Text style={styles.logEmpty}>No events yet</Text>
        ) : (
          log.map((entry, index) => (
            <Text key={`${entry}-${index}`} style={styles.logItem}>
              {entry}
            </Text>
          ))
        )}
      </View>
    </ScrollView>
  );
}

function StatusRow({ label, value }: { label: string; value: boolean }) {
  return (
    <View style={styles.statusRow}>
      <View
        style={[
          styles.statusDot,
          value ? styles.statusDotActive : styles.statusDotInactive,
        ]}
      />
      <Text style={styles.statusLabel}>{label}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
    backgroundColor: "#0a0a0a",
  },
  content: {
    padding: 16,
    paddingBottom: 40,
  },
  title: {
    fontSize: 28,
    fontWeight: "700",
    color: "#fff",
    marginBottom: 8,
    textAlign: "center",
  },
  subtitle: {
    color: "#aaa",
    textAlign: "center",
    marginBottom: 24,
    lineHeight: 20,
  },
  unsupported: {
    color: "#888",
    textAlign: "center",
    paddingHorizontal: 24,
  },
  section: {
    marginBottom: 20,
    backgroundColor: "#1a1a1a",
    borderRadius: 12,
    padding: 16,
    gap: 10,
  },
  sectionTitle: {
    fontSize: 16,
    fontWeight: "600",
    color: "#fff",
    marginBottom: 4,
  },
  statusRow: {
    flexDirection: "row",
    alignItems: "center",
    gap: 8,
  },
  statusDot: {
    width: 10,
    height: 10,
    borderRadius: 5,
  },
  statusDotActive: {
    backgroundColor: "#4ade80",
  },
  statusDotInactive: {
    backgroundColor: "#666",
  },
  statusLabel: {
    color: "#ccc",
    fontSize: 14,
  },
  chipRow: {
    flexDirection: "row",
    flexWrap: "wrap",
    gap: 8,
  },
  chip: {
    backgroundColor: "#2a2a2a",
    borderRadius: 999,
    paddingHorizontal: 12,
    paddingVertical: 8,
  },
  chipSelected: {
    backgroundColor: "#2563eb",
  },
  chipText: {
    color: "#ddd",
    fontSize: 13,
  },
  chipTextSelected: {
    color: "#fff",
    fontWeight: "600",
  },
  primaryButton: {
    backgroundColor: "#334155",
    borderRadius: 10,
    paddingVertical: 14,
    alignItems: "center",
  },
  startButton: {
    backgroundColor: "#2563eb",
  },
  buttonDisabled: {
    opacity: 0.5,
  },
  primaryButtonText: {
    color: "#fff",
    fontWeight: "600",
  },
  logEmpty: {
    color: "#666",
    fontStyle: "italic",
  },
  logItem: {
    color: "#aaa",
    fontSize: 12,
    fontFamily: Platform.OS === "ios" ? "Menlo" : "monospace",
    marginBottom: 4,
  },
});
