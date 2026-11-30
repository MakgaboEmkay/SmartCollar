using System;
using UnityEngine;

namespace SmartCollar
{
    public enum TelemetrySeverity
    {
        Normal,
        Warning,
        Critical
    }

    /// <summary>
    /// One locally generated demonstration sample. It is not hardware or veterinary data.
    /// </summary>
    public sealed class SimulatedTelemetrySnapshot
    {
        public float LatitudeDegrees { get; private set; }
        public float LongitudeDegrees { get; private set; }
        public bool HasGpsFix { get; private set; }
        public TelemetrySeverity GpsSeverity { get; private set; }
        public float ActivityPercent { get; private set; }
        public string MovementState { get; private set; }
        public TelemetrySeverity MovementSeverity { get; private set; }
        public float TemperatureCelsius { get; private set; }
        public string TemperatureCondition { get; private set; }
        public TelemetrySeverity TemperatureSeverity { get; private set; }
        public float BatteryPercent { get; private set; }
        public string BatteryCondition { get; private set; }
        public TelemetrySeverity BatterySeverity { get; private set; }
        public float LoRaSignalPercent { get; private set; }
        public string LoRaStatus { get; private set; }
        public TelemetrySeverity LoRaSeverity { get; private set; }
        public bool Esp32Operational { get; private set; }
        public TelemetrySeverity Esp32Severity { get; private set; }

        internal SimulatedTelemetrySnapshot(
            float latitudeDegrees,
            float longitudeDegrees,
            bool hasGpsFix,
            TelemetrySeverity gpsSeverity,
            float activityPercent,
            string movementState,
            TelemetrySeverity movementSeverity,
            float temperatureCelsius,
            string temperatureCondition,
            TelemetrySeverity temperatureSeverity,
            float batteryPercent,
            string batteryCondition,
            TelemetrySeverity batterySeverity,
            float loRaSignalPercent,
            string loRaStatus,
            TelemetrySeverity loRaSeverity,
            bool esp32Operational,
            TelemetrySeverity esp32Severity)
        {
            LatitudeDegrees = latitudeDegrees;
            LongitudeDegrees = longitudeDegrees;
            HasGpsFix = hasGpsFix;
            GpsSeverity = gpsSeverity;
            ActivityPercent = activityPercent;
            MovementState = movementState;
            MovementSeverity = movementSeverity;
            TemperatureCelsius = temperatureCelsius;
            TemperatureCondition = temperatureCondition;
            TemperatureSeverity = temperatureSeverity;
            BatteryPercent = batteryPercent;
            BatteryCondition = batteryCondition;
            BatterySeverity = batterySeverity;
            LoRaSignalPercent = loRaSignalPercent;
            LoRaStatus = loRaStatus;
            LoRaSeverity = loRaSeverity;
            Esp32Operational = esp32Operational;
            Esp32Severity = esp32Severity;
        }
    }

    /// <summary>
    /// Generates smooth, configurable demonstration telemetry without reading hardware.
    /// </summary>
    [DisallowMultipleComponent]
    public sealed class CollarTelemetrySimulation : MonoBehaviour
    {
        [Header("Demonstration starting values")]
        [SerializeField] private Vector2 gpsCoordinates = new Vector2(-25.7479f, 28.2293f);
        [SerializeField] private bool simulatedGpsFix = true;
        [SerializeField, Range(0f, 100f)] private float activityBaselinePercent = 38f;
        [SerializeField, Range(0f, 40f)] private float activitySwingPercent = 24f;
        [SerializeField] private float temperatureBaselineCelsius = 29.4f;
        [SerializeField, Range(0f, 5f)] private float temperatureSwingCelsius = 0.8f;
        [SerializeField, Range(0f, 100f)] private float batteryStartingPercent = 86f;
        [SerializeField, Min(0f)] private float batteryDrainPerHour = 0.15f;
        [SerializeField, Range(0f, 100f)] private float loRaSignalBaselinePercent = 76f;
        [SerializeField, Range(0f, 20f)] private float loRaSignalSwingPercent = 8f;
        [SerializeField] private bool simulatedEsp32Operational = true;

        [Header("Demonstration update rate")]
        [SerializeField, Min(0.1f)] private float sampleIntervalSeconds = 1f;

        [Header("Demonstration thresholds")]
        [SerializeField, Range(0f, 100f)] private float restingActivityThresholdPercent = 20f;
        [SerializeField, Range(0f, 100f)] private float activeMovementThresholdPercent = 60f;
        [SerializeField, Range(0f, 100f)] private float warningActivityThresholdPercent = 65f;
        [SerializeField, Range(0f, 100f)] private float criticalActivityThresholdPercent = 90f;
        [SerializeField] private float criticalTemperatureLowCelsius = 5f;
        [SerializeField] private float warningTemperatureLowCelsius = 12f;
        [SerializeField] private float warningTemperatureHighCelsius = 37f;
        [SerializeField] private float criticalTemperatureHighCelsius = 44f;
        [SerializeField, Range(0f, 100f)] private float warningBatteryPercent = 30f;
        [SerializeField, Range(0f, 100f)] private float criticalBatteryPercent = 12f;
        [SerializeField, Range(0f, 100f)] private float warningSignalPercent = 62f;
        [SerializeField, Range(0f, 100f)] private float criticalSignalPercent = 30f;

        private SimulatedTelemetrySnapshot currentSnapshot;
        private float secondsSinceLastSample;
        private float simulationElapsedSeconds;
        private bool isPaused;
        private int updateCount;

        public event Action<SimulatedTelemetrySnapshot> SnapshotUpdated;
        public event Action<bool> PlaybackStateChanged;

        public SimulatedTelemetrySnapshot CurrentSnapshot
        {
            get
            {
                if (currentSnapshot == null)
                    InitializeDemonstration();
                return currentSnapshot;
            }
        }

        public bool IsPaused => isPaused;
        public int UpdateCount => updateCount;
        public float SampleIntervalSeconds => sampleIntervalSeconds;
        public float WarningActivityThresholdPercent => warningActivityThresholdPercent;
        public float CriticalActivityThresholdPercent => criticalActivityThresholdPercent;
        public float CriticalTemperatureLowCelsius => criticalTemperatureLowCelsius;
        public float WarningTemperatureLowCelsius => warningTemperatureLowCelsius;
        public float WarningTemperatureHighCelsius => warningTemperatureHighCelsius;
        public float CriticalTemperatureHighCelsius => criticalTemperatureHighCelsius;
        public float WarningBatteryPercent => warningBatteryPercent;
        public float CriticalBatteryPercent => criticalBatteryPercent;
        public float WarningSignalPercent => warningSignalPercent;
        public float CriticalSignalPercent => criticalSignalPercent;

        private void Awake()
        {
            InitializeDemonstration();
        }

        private void Update()
        {
            AdvanceSimulation(Time.unscaledDeltaTime);
        }

        public void InitializeDemonstration()
        {
            ValidateConfiguration();
            secondsSinceLastSample = 0f;
            simulationElapsedSeconds = 0f;
            updateCount = 0;
            isPaused = false;
            currentSnapshot = CreateSnapshot();
            SnapshotUpdated?.Invoke(currentSnapshot);
            PlaybackStateChanged?.Invoke(isPaused);
        }

        public void SetPaused(bool paused)
        {
            if (isPaused == paused)
                return;

            isPaused = paused;
            PlaybackStateChanged?.Invoke(isPaused);
        }

        public void AdvanceSimulation(float deltaTime)
        {
            if (float.IsNaN(deltaTime) || float.IsInfinity(deltaTime) || deltaTime < 0f)
                throw new ArgumentOutOfRangeException(nameof(deltaTime), "Elapsed time must be finite and non-negative.");
            if (deltaTime == 0f || isPaused)
                return;

            if (currentSnapshot == null)
                InitializeDemonstration();

            simulationElapsedSeconds += deltaTime;
            secondsSinceLastSample += deltaTime;
            if (secondsSinceLastSample < sampleIntervalSeconds)
                return;

            int elapsedSamples = Mathf.FloorToInt(secondsSinceLastSample / sampleIntervalSeconds);
            secondsSinceLastSample -= elapsedSamples * sampleIntervalSeconds;
            updateCount += elapsedSamples;
            currentSnapshot = CreateSnapshot();
            SnapshotUpdated?.Invoke(currentSnapshot);
        }

        public TelemetrySeverity GetGpsSeverity(bool hasFix)
        {
            return hasFix ? TelemetrySeverity.Normal : TelemetrySeverity.Warning;
        }

        public TelemetrySeverity GetActivitySeverity(float activityPercent)
        {
            if (activityPercent >= criticalActivityThresholdPercent)
                return TelemetrySeverity.Critical;
            return activityPercent >= warningActivityThresholdPercent
                ? TelemetrySeverity.Warning
                : TelemetrySeverity.Normal;
        }

        public TelemetrySeverity GetTemperatureSeverity(float temperatureCelsius)
        {
            if (temperatureCelsius <= criticalTemperatureLowCelsius ||
                temperatureCelsius >= criticalTemperatureHighCelsius)
                return TelemetrySeverity.Critical;
            if (temperatureCelsius < warningTemperatureLowCelsius ||
                temperatureCelsius > warningTemperatureHighCelsius)
                return TelemetrySeverity.Warning;
            return TelemetrySeverity.Normal;
        }

        public TelemetrySeverity GetBatterySeverity(float batteryPercent)
        {
            if (batteryPercent <= criticalBatteryPercent)
                return TelemetrySeverity.Critical;
            return batteryPercent <= warningBatteryPercent
                ? TelemetrySeverity.Warning
                : TelemetrySeverity.Normal;
        }

        public TelemetrySeverity GetSignalSeverity(float signalPercent)
        {
            if (signalPercent <= criticalSignalPercent)
                return TelemetrySeverity.Critical;
            return signalPercent <= warningSignalPercent
                ? TelemetrySeverity.Warning
                : TelemetrySeverity.Normal;
        }

        private SimulatedTelemetrySnapshot CreateSnapshot()
        {
            float phase = simulationElapsedSeconds;
            float latitude = gpsCoordinates.x + Mathf.Sin(phase * 0.025f) * 0.00008f;
            float longitude = gpsCoordinates.y + Mathf.Cos(phase * 0.02f) * 0.0001f;
            float activity = Mathf.Clamp(
                activityBaselinePercent + Mathf.Sin(phase * 0.075f) * activitySwingPercent,
                0f,
                100f);
            float temperature = temperatureBaselineCelsius +
                                Mathf.Sin(phase * 0.035f) * temperatureSwingCelsius;
            float battery = Mathf.Clamp(
                batteryStartingPercent - phase * batteryDrainPerHour / 3600f,
                0f,
                100f);
            float signal = Mathf.Clamp(
                loRaSignalBaselinePercent + Mathf.Sin(phase * 0.11f) * loRaSignalSwingPercent,
                0f,
                100f);

            TelemetrySeverity activitySeverity = GetActivitySeverity(activity);
            TelemetrySeverity temperatureSeverity = GetTemperatureSeverity(temperature);
            TelemetrySeverity batterySeverity = GetBatterySeverity(battery);
            TelemetrySeverity signalSeverity = GetSignalSeverity(signal);

            return new SimulatedTelemetrySnapshot(
                latitude,
                longitude,
                simulatedGpsFix,
                GetGpsSeverity(simulatedGpsFix),
                activity,
                activity < restingActivityThresholdPercent
                    ? "Resting"
                    : activity < activeMovementThresholdPercent
                        ? "Walking"
                        : "Active",
                activitySeverity,
                temperature,
                GetTemperatureCondition(temperatureSeverity),
                temperatureSeverity,
                battery,
                GetBatteryCondition(batterySeverity),
                batterySeverity,
                signal,
                GetLoRaStatus(signalSeverity),
                signalSeverity,
                simulatedEsp32Operational,
                simulatedEsp32Operational ? TelemetrySeverity.Normal : TelemetrySeverity.Critical);
        }

        private string GetTemperatureCondition(TelemetrySeverity severity)
        {
            switch (severity)
            {
                case TelemetrySeverity.Warning:
                    return "DEMO RANGE WARNING";
                case TelemetrySeverity.Critical:
                    return "DEMO CRITICAL THRESHOLD";
                default:
                    return "DEMO RANGE OK";
            }
        }

        private string GetBatteryCondition(TelemetrySeverity severity)
        {
            switch (severity)
            {
                case TelemetrySeverity.Warning:
                    return "LOW DEMO CHARGE";
                case TelemetrySeverity.Critical:
                    return "CRITICAL DEMO CHARGE";
                default:
                    return "GOOD DEMO CHARGE";
            }
        }

        private string GetLoRaStatus(TelemetrySeverity severity)
        {
            switch (severity)
            {
                case TelemetrySeverity.Warning:
                    return "DEMO LINK WEAK";
                case TelemetrySeverity.Critical:
                    return "DEMO LINK DEGRADED";
                default:
                    return "DEMO LINK READY";
            }
        }

        private void ValidateConfiguration()
        {
            if (!IsFinite(sampleIntervalSeconds) ||
                !IsFinite(gpsCoordinates.x) ||
                !IsFinite(gpsCoordinates.y) ||
                !IsFinite(activityBaselinePercent) ||
                !IsFinite(activitySwingPercent) ||
                !IsFinite(temperatureBaselineCelsius) ||
                !IsFinite(temperatureSwingCelsius) ||
                !IsFinite(batteryStartingPercent) ||
                !IsFinite(batteryDrainPerHour) ||
                !IsFinite(loRaSignalBaselinePercent) ||
                !IsFinite(loRaSignalSwingPercent) ||
                !IsFinite(restingActivityThresholdPercent) ||
                !IsFinite(activeMovementThresholdPercent) ||
                !IsFinite(warningActivityThresholdPercent) ||
                !IsFinite(criticalActivityThresholdPercent) ||
                !IsFinite(criticalTemperatureLowCelsius) ||
                !IsFinite(warningTemperatureLowCelsius) ||
                !IsFinite(warningTemperatureHighCelsius) ||
                !IsFinite(criticalTemperatureHighCelsius) ||
                !IsFinite(warningBatteryPercent) ||
                !IsFinite(criticalBatteryPercent) ||
                !IsFinite(warningSignalPercent) ||
                !IsFinite(criticalSignalPercent) ||
                sampleIntervalSeconds <= 0f ||
                gpsCoordinates.x < -90f || gpsCoordinates.x > 90f ||
                gpsCoordinates.y < -180f || gpsCoordinates.y > 180f ||
                activityBaselinePercent < 0f || activityBaselinePercent > 100f ||
                activitySwingPercent < 0f ||
                temperatureBaselineCelsius < -40f || temperatureBaselineCelsius > 80f ||
                temperatureSwingCelsius < 0f ||
                batteryStartingPercent < 0f || batteryStartingPercent > 100f ||
                batteryDrainPerHour < 0f ||
                loRaSignalBaselinePercent < 0f || loRaSignalBaselinePercent > 100f ||
                loRaSignalSwingPercent < 0f ||
                restingActivityThresholdPercent < 0f ||
                activeMovementThresholdPercent < 0f ||
                restingActivityThresholdPercent >= activeMovementThresholdPercent ||
                activeMovementThresholdPercent > warningActivityThresholdPercent ||
                warningActivityThresholdPercent >= criticalActivityThresholdPercent ||
                criticalActivityThresholdPercent > 100f ||
                criticalTemperatureLowCelsius >= warningTemperatureLowCelsius ||
                warningTemperatureLowCelsius >= warningTemperatureHighCelsius ||
                warningTemperatureHighCelsius >= criticalTemperatureHighCelsius ||
                criticalBatteryPercent >= warningBatteryPercent ||
                warningBatteryPercent > 100f ||
                criticalBatteryPercent < 0f ||
                criticalSignalPercent < 0f ||
                criticalSignalPercent >= warningSignalPercent ||
                warningSignalPercent > 100f)
            {
                throw new InvalidOperationException(
                    "CollarTelemetrySimulation has invalid demonstration values or thresholds.");
            }
        }

        private static bool IsFinite(float value)
        {
            return !float.IsNaN(value) && !float.IsInfinity(value);
        }
    }
}
