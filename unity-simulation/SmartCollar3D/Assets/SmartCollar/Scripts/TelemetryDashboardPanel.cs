using System;
using System.Globalization;
using UnityEngine;
using UnityEngine.UI;

namespace SmartCollar
{
    /// <summary>
    /// Displays explicitly simulated SmartCollar readings and controls their playback.
    /// </summary>
    public sealed class TelemetryDashboardPanel : MonoBehaviour
    {
        private const int SensorCount = 6;

        private static readonly Color NormalColor = new Color(0.18f, 0.84f, 0.62f, 1f);
        private static readonly Color WarningColor = new Color(0.98f, 0.69f, 0.20f, 1f);
        private static readonly Color CriticalColor = new Color(0.94f, 0.29f, 0.31f, 1f);
        private static readonly Color PausedColor = new Color(0.62f, 0.69f, 0.74f, 1f);

        [SerializeField] private RectTransform panelRect;
        [SerializeField] private Canvas rootCanvas;
        [SerializeField] private CollarTelemetrySimulation telemetrySimulation;
        [SerializeField] private Button pauseButton;
        [SerializeField] private Text pauseButtonLabel;
        [SerializeField] private Text liveStatusText;
        [SerializeField] private Image liveStatusIndicator;
        [SerializeField] private Text lastUpdateText;
        [SerializeField] private Text disclaimerText;
        [SerializeField] private Text backendStatusText;
        [SerializeField] private Text[] sensorNameTexts = new Text[SensorCount];
        [SerializeField] private Text[] readingTexts = new Text[SensorCount];
        [SerializeField] private Text[] statusTexts = new Text[SensorCount];
        [SerializeField] private Image[] statusIndicators = new Image[SensorCount];

        private readonly TelemetrySeverity[] displayedSeverities = new TelemetrySeverity[SensorCount];
        private float lastSnapshotTime;
        private float nextAgeRefreshTime;
        private string backendStatusTextValue = string.Empty;
        private string localDemoFlags = "none";

        public RectTransform PanelRect => panelRect;
        public Canvas RootCanvas => rootCanvas;
        public CollarTelemetrySimulation Simulation => telemetrySimulation;
        public Button PauseButton => pauseButton;
        public string DisplayedLiveStatus => liveStatusText != null ? liveStatusText.text : string.Empty;
        public string DisplayedLastUpdate => lastUpdateText != null ? lastUpdateText.text : string.Empty;
        public string DisplayedDisclaimer => disclaimerText != null ? disclaimerText.text : string.Empty;
        public string DisplayedBackendStatus => backendStatusText != null ? backendStatusText.text : string.Empty;
        public string PauseButtonLabel => pauseButtonLabel != null ? pauseButtonLabel.text : string.Empty;
        public bool IsPaused => telemetrySimulation != null && telemetrySimulation.IsPaused;
        public bool HasRequiredReferences =>
            panelRect != null &&
            rootCanvas != null &&
            telemetrySimulation != null &&
            pauseButton != null &&
            pauseButtonLabel != null &&
            liveStatusText != null &&
            liveStatusIndicator != null &&
            lastUpdateText != null &&
            disclaimerText != null &&
            backendStatusText != null &&
            HasValidRows();
        public bool IsVisible =>
            isActiveAndEnabled &&
            panelRect != null &&
            panelRect.gameObject.activeInHierarchy &&
            panelRect.rect.width > 0f &&
            panelRect.rect.height > 0f &&
            rootCanvas != null &&
            rootCanvas.isActiveAndEnabled &&
            HasRequiredReferences;

        public void Configure(
            RectTransform panel,
            Canvas canvas,
            CollarTelemetrySimulation simulation,
            Button pause,
            Text pauseLabel,
            Text liveStatus,
            Image liveIndicator,
            Text lastUpdate,
            Text disclaimer,
            Text backendStatus,
            Text[] sensorNames,
            Text[] readings,
            Text[] statuses,
            Image[] indicators)
        {
            UnbindSimulation();
            UnbindPauseButton();

            panelRect = panel;
            rootCanvas = canvas;
            telemetrySimulation = simulation;
            pauseButton = pause;
            pauseButtonLabel = pauseLabel;
            liveStatusText = liveStatus;
            liveStatusIndicator = liveIndicator;
            lastUpdateText = lastUpdate;
            disclaimerText = disclaimer;
            backendStatusText = backendStatus;
            sensorNameTexts = sensorNames;
            readingTexts = readings;
            statusTexts = statuses;
            statusIndicators = indicators;

            if (!HasRequiredReferences)
                throw new ArgumentException("The telemetry dashboard references are incomplete.");

            backendStatusText.supportRichText = false;
            Initialize();
        }

        public void UpdateBackendStatus(
            string connection,
            string authentication,
            string lastSuccessfulUpload,
            int pending,
            int accepted,
            int duplicates,
            int rejected,
            string lastError,
            string oldestPendingAtUtc = "unknown",
            string gatewayId = null,
            int localEventCount = 0,
            int synchronizationFailureCount = 0)
        {
            if (backendStatusText == null)
                return;

            string safeError = string.IsNullOrWhiteSpace(lastError)
                ? "none"
                : lastError.Replace("\r", " ").Replace("\n", " ");
            if (safeError.Length > 92)
                safeError = safeError.Substring(0, 92);

            backendStatusTextValue =
                "BACKEND  •  " + (connection ?? "UNKNOWN") +
                "\nDEVICE AUTH  •  " + (authentication ?? "UNKNOWN") +
                "\nLAST UPLOAD  •  " + (lastSuccessfulUpload ?? "Never") +
                "\nQUEUE  •  " + pending + " pending  |  +" + accepted +
                " accepted  /  " + duplicates + " duplicate  /  " + rejected + " rejected" +
                "\nOLDEST PENDING  •  " + (oldestPendingAtUtc ?? "unknown") +
                "\nLAST ERROR  •  " + safeError;
            if (!string.IsNullOrWhiteSpace(gatewayId))
                backendStatusTextValue += "\nGATEWAY  •  SOFTWARE SIMULATED  |  " + gatewayId;
            if (localEventCount > 0 || synchronizationFailureCount > 0)
                backendStatusTextValue +=
                    "\nLOCAL TEST EVENTS  •  " + localEventCount +
                    "  |  SYNC FAILURES  •  " + synchronizationFailureCount;
            RenderBackendStatus();
        }

        public void Initialize()
        {
            if (!HasRequiredReferences)
                throw new InvalidOperationException("The telemetry dashboard is not fully configured.");

            BindSimulation();
            BindPauseButton();
            RenderSnapshot(telemetrySimulation.CurrentSnapshot, true);
            RenderPlaybackState();
        }

        public bool ContainsScreenPoint(Vector2 screenPoint)
        {
            return panelRect != null &&
                   rootCanvas != null &&
                   RectTransformUtility.RectangleContainsScreenPoint(
                       panelRect,
                       screenPoint,
                       rootCanvas.renderMode == RenderMode.ScreenSpaceOverlay ? null : rootCanvas.worldCamera);
        }

        public string GetDisplayedSensorName(int index)
        {
            return sensorNameTexts[ValidateIndex(index)].text;
        }

        public string GetDisplayedReading(int index)
        {
            return readingTexts[ValidateIndex(index)].text;
        }

        public string GetDisplayedSensorStatus(int index)
        {
            return statusTexts[ValidateIndex(index)].text;
        }

        public TelemetrySeverity GetDisplayedSeverity(int index)
        {
            return displayedSeverities[ValidateIndex(index)];
        }

        public Color GetDisplayedIndicatorColor(int index)
        {
            return statusIndicators[ValidateIndex(index)].color;
        }

        public static Color GetSeverityColor(TelemetrySeverity severity)
        {
            switch (severity)
            {
                case TelemetrySeverity.Warning:
                    return WarningColor;
                case TelemetrySeverity.Critical:
                    return CriticalColor;
                default:
                    return NormalColor;
            }
        }

        private void Awake()
        {
            if (HasRequiredReferences)
                Initialize();
        }

        private void OnEnable()
        {
            if (HasRequiredReferences)
                Initialize();
        }

        private void OnDisable()
        {
            UnbindSimulation();
            UnbindPauseButton();
        }

        private void Update()
        {
            if (telemetrySimulation == null || lastUpdateText == null)
                return;

            if (Time.unscaledTime < nextAgeRefreshTime)
                return;

            nextAgeRefreshTime = Time.unscaledTime + 0.5f;
            RefreshLastUpdateText();
        }

        private void BindSimulation()
        {
            if (telemetrySimulation == null)
                return;

            telemetrySimulation.SnapshotUpdated -= HandleSnapshotUpdated;
            telemetrySimulation.SnapshotUpdated += HandleSnapshotUpdated;
            telemetrySimulation.PlaybackStateChanged -= HandlePlaybackStateChanged;
            telemetrySimulation.PlaybackStateChanged += HandlePlaybackStateChanged;
        }

        private void UnbindSimulation()
        {
            if (telemetrySimulation == null)
                return;

            telemetrySimulation.SnapshotUpdated -= HandleSnapshotUpdated;
            telemetrySimulation.PlaybackStateChanged -= HandlePlaybackStateChanged;
        }

        private void BindPauseButton()
        {
            if (pauseButton == null)
                return;

            pauseButton.onClick.RemoveListener(TogglePause);
            pauseButton.onClick.AddListener(TogglePause);
        }

        private void UnbindPauseButton()
        {
            if (pauseButton != null)
                pauseButton.onClick.RemoveListener(TogglePause);
        }

        private void HandleSnapshotUpdated(SimulatedTelemetrySnapshot snapshot)
        {
            RenderSnapshot(snapshot, true);
        }

        private void HandlePlaybackStateChanged(bool paused)
        {
            RenderPlaybackState();
        }

        private void TogglePause()
        {
            if (telemetrySimulation == null)
            {
                Debug.LogError("TelemetryDashboardPanel: The simulation reference is missing.", this);
                return;
            }

            telemetrySimulation.SetPaused(!telemetrySimulation.IsPaused);
        }

        private void RenderSnapshot(SimulatedTelemetrySnapshot snapshot, bool resetLastUpdateTime)
        {
            if (snapshot == null || !HasValidRows())
            {
                Debug.LogError("TelemetryDashboardPanel: Cannot render incomplete telemetry data.", this);
                return;
            }

            SetRow(
                0,
                string.Format(
                    CultureInfo.InvariantCulture,
                    "{0:F4}°, {1:F4}°",
                    snapshot.LatitudeDegrees,
                    snapshot.LongitudeDegrees),
                snapshot.HasGpsFix ? "FIX ACQUIRED" : "NO GPS FIX",
                snapshot.GpsSeverity);
            SetRow(
                1,
                string.Format(
                    CultureInfo.InvariantCulture,
                    "{0:F0}%  |  {1}",
                    snapshot.ActivityPercent,
                    snapshot.MovementState),
                GetActivityStatus(snapshot.MovementSeverity),
                snapshot.MovementSeverity);
            SetRow(
                2,
                string.Format(CultureInfo.InvariantCulture, "{0:F1} °C", snapshot.TemperatureCelsius),
                snapshot.TemperatureCondition,
                snapshot.TemperatureSeverity);
            SetRow(
                3,
                string.Format(CultureInfo.InvariantCulture, "{0:F0}%", snapshot.BatteryPercent),
                snapshot.BatteryCondition,
                snapshot.BatterySeverity);
            SetRow(
                4,
                string.Format(CultureInfo.InvariantCulture, "{0:F0}% signal", snapshot.LoRaSignalPercent),
                snapshot.LoRaStatus,
                snapshot.LoRaSeverity);
            SetRow(
                5,
                snapshot.Esp32Operational ? "Control processor active" : "Control processor unavailable",
                snapshot.Esp32Operational ? "SIMULATED • RUNNING" : "SIMULATED • OFFLINE",
                snapshot.Esp32Severity);
            UpdateLocalDemoFlags(snapshot);

            if (resetLastUpdateTime)
            {
                lastSnapshotTime = Time.unscaledTime;
                nextAgeRefreshTime = 0f;
            }

            RenderPlaybackState();
            RefreshLastUpdateText();
        }

        private void SetRow(int index, string reading, string status, TelemetrySeverity severity)
        {
            readingTexts[index].text = reading;
            statusTexts[index].text = status;
            statusIndicators[index].color = GetSeverityColor(severity);
            displayedSeverities[index] = severity;
        }

        private void RenderPlaybackState()
        {
            if (telemetrySimulation == null)
                return;

            bool paused = telemetrySimulation.IsPaused;
            if (liveStatusText != null)
                liveStatusText.text = paused ? "SIMULATED FEED  /  PAUSED" : "SIMULATED FEED  /  LIVE";
            if (liveStatusIndicator != null)
                liveStatusIndicator.color = paused ? PausedColor : NormalColor;
            if (pauseButtonLabel != null)
                pauseButtonLabel.text = paused ? "Resume telemetry" : "Pause telemetry";
        }

        private void RefreshLastUpdateText()
        {
            if (lastUpdateText == null)
                return;

            int ageSeconds = Mathf.FloorToInt(Mathf.Max(0f, Time.unscaledTime - lastSnapshotTime));
            lastUpdateText.text = "LAST UPDATE  •  " +
                                  (ageSeconds == 0 ? "just now" : ageSeconds + "s ago");
        }

        private void UpdateLocalDemoFlags(SimulatedTelemetrySnapshot snapshot)
        {
            System.Collections.Generic.List<string> flags =
                new System.Collections.Generic.List<string>();
            AddDemoFlag(flags, "GPS", snapshot.GpsSeverity);
            AddDemoFlag(flags, "activity", snapshot.MovementSeverity);
            AddDemoFlag(flags, "temperature", snapshot.TemperatureSeverity);
            AddDemoFlag(flags, "battery", snapshot.BatterySeverity);
            AddDemoFlag(flags, "simulated link", snapshot.LoRaSeverity);
            AddDemoFlag(flags, "simulated processor", snapshot.Esp32Severity);
            localDemoFlags = flags.Count == 0 ? "none" : string.Join(", ", flags.ToArray());
            RenderBackendStatus();
        }

        private static void AddDemoFlag(
            System.Collections.Generic.List<string> flags,
            string component,
            TelemetrySeverity severity)
        {
            if (severity != TelemetrySeverity.Normal)
                flags.Add(component + " " + severity.ToString().ToLowerInvariant());
        }

        private void RenderBackendStatus()
        {
            if (backendStatusText == null)
                return;
            string simulatedFlags = "LOCAL SIMULATED FLAGS  •  " + localDemoFlags +
                                    " (demo only; not veterinary or hardware alerts)";
            backendStatusText.text = string.IsNullOrEmpty(backendStatusTextValue)
                ? simulatedFlags
                : backendStatusTextValue + "\n" + simulatedFlags;
        }

        private static string GetActivityStatus(TelemetrySeverity severity)
        {
            switch (severity)
            {
                case TelemetrySeverity.Warning:
                    return "HIGH ACTIVITY • DEMO";
                case TelemetrySeverity.Critical:
                    return "CRITICAL ACTIVITY • DEMO";
                default:
                    return "NORMAL ACTIVITY • DEMO";
            }
        }

        private bool HasValidRows()
        {
            if (sensorNameTexts == null || readingTexts == null ||
                statusTexts == null || statusIndicators == null ||
                sensorNameTexts.Length != SensorCount ||
                readingTexts.Length != SensorCount ||
                statusTexts.Length != SensorCount ||
                statusIndicators.Length != SensorCount)
                return false;

            for (int i = 0; i < SensorCount; i++)
            {
                if (sensorNameTexts[i] == null ||
                    readingTexts[i] == null ||
                    statusTexts[i] == null ||
                    statusIndicators[i] == null)
                    return false;
            }

            return true;
        }

        private static int ValidateIndex(int index)
        {
            if (index < 0 || index >= SensorCount)
                throw new ArgumentOutOfRangeException(nameof(index));
            return index;
        }
    }
}
