using System;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text;
using UnityEngine;

namespace SmartCollar
{
    [DisallowMultipleComponent]
    public sealed class TelemetryBackendIntegration : MonoBehaviour
    {
        private const int MaximumBatchSize = 100;
        private const float InitialRetryDelaySeconds = 5f;
        private const float MaximumRetryDelaySeconds = 60f;
        private const float IdlePollDelaySeconds = 1f;
        private const float MissingConfigurationPollDelaySeconds = 10f;
        private const string TelemetryPath = "/api/device/v1/telemetry/batches";
        private const string SimulatorHealthPath = "/api/device/v1/simulator/health";
        private const float SimulatorHealthReportIntervalSeconds = 30f;

        [SerializeField] private CollarTelemetrySimulation simulation;
        [SerializeField] private TelemetryDashboardPanel dashboard;
        [SerializeField] private string backendBaseUrl = "http://localhost:8080";

        [NonSerialized] private TelemetryUploadQueue uploadQueue;
        [NonSerialized] private ITelemetryHttpTransport httpTransport;
        [NonSerialized] private string credentialId;
        [NonSerialized] private string credentialSecret;
        [NonSerialized] private bool configurationIsValid;
        [NonSerialized] private string configurationError;
        [NonSerialized] private string connectionState = "NOT CONFIGURED";
        [NonSerialized] private string authenticationState = "NOT CONFIGURED";
        [NonSerialized] private string lastSuccessfulUpload = "Never";
        [NonSerialized] private string lastUploadError = "Configure device credentials locally.";
        [NonSerialized] private int pendingCount;
        [NonSerialized] private int acceptedCount;
        [NonSerialized] private int duplicateCount;
        [NonSerialized] private int rejectedCount;
        [NonSerialized] private int lastObservedSimulationUpdateCount;
        [NonSerialized] private float retryDelaySeconds = InitialRetryDelaySeconds;
        [NonSerialized] private bool isInitialized;

        public string ConnectionState => connectionState;
        public string AuthenticationState => authenticationState;
        public string LastSuccessfulUpload => lastSuccessfulUpload;
        public string LastUploadError => lastUploadError;
        public int PendingCount => pendingCount;
        public int AcceptedCount => acceptedCount;
        public int DuplicateCount => duplicateCount;
        public int RejectedCount => rejectedCount;
        public bool IsConfigured => configurationIsValid;
        public string QueueFilePath => uploadQueue != null ? uploadQueue.FilePath : string.Empty;

        public void Configure(
            CollarTelemetrySimulation telemetrySimulation,
            TelemetryDashboardPanel telemetryDashboard,
            TelemetryUploadQueue queueOverride = null,
            ITelemetryHttpTransport transportOverride = null,
            string baseUrlOverride = null,
            string credentialIdOverride = null,
            string credentialSecretOverride = null)
        {
            simulation = telemetrySimulation;
            dashboard = telemetryDashboard;
            if (queueOverride != null)
                uploadQueue = queueOverride;
            if (transportOverride != null)
                httpTransport = transportOverride;
            if (baseUrlOverride != null)
                backendBaseUrl = baseUrlOverride;
            if (credentialIdOverride != null)
                credentialId = credentialIdOverride;
            if (credentialSecretOverride != null)
                credentialSecret = credentialSecretOverride;

            if (queueOverride != null || transportOverride != null ||
                baseUrlOverride != null || credentialIdOverride != null ||
                credentialSecretOverride != null)
                isInitialized = true;

            if (isInitialized)
                ValidateConfiguration();
            PublishDashboardStatus();
        }

        public static string BuildDeviceAuthorizationHeader(string id, string secret)
        {
            if (string.IsNullOrWhiteSpace(id))
                throw new ArgumentException("A device credential ID is required.", nameof(id));
            if (string.IsNullOrWhiteSpace(secret))
                throw new ArgumentException("A device credential secret is required.", nameof(secret));
            return "Device " + id + "." + secret;
        }

        public IEnumerator UploadPendingBatch()
        {
            if (uploadQueue == null || !configurationIsValid)
                yield break;

            List<TelemetryQueueEntry> batch = uploadQueue.GetNextBatch(MaximumBatchSize);
            if (batch.Count == 0)
                yield break;

            string body = BuildBatchJson(batch);
            TelemetryHttpResponse response = null;
            string url = backendBaseUrl.TrimEnd('/') + TelemetryPath;
            string authorization = BuildDeviceAuthorizationHeader(credentialId, credentialSecret);
            yield return httpTransport.SendAsync(
                url,
                authorization,
                body,
                result => response = result);

            if (response == null || response.HasNetworkError)
            {
                connectionState = "OFFLINE";
                authenticationState = "UNKNOWN";
                lastUploadError = "Backend unavailable; readings remain queued for retry.";
                IncreaseRetryDelay();
                RefreshPendingCount();
                PublishDashboardStatus();
                yield break;
            }

            connectionState = "CONNECTED";
            if (response.StatusCode == 401 || response.StatusCode == 403)
            {
                authenticationState = "REJECTED";
                lastUploadError = "Device authentication was rejected; check local provisioning and collar status.";
                IncreaseRetryDelay();
                PublishDashboardStatus();
                yield break;
            }

            if (response.StatusCode < 200 || response.StatusCode >= 300)
            {
                authenticationState = "UNKNOWN";
                if (response.StatusCode == 408 || response.StatusCode == 429 || response.StatusCode >= 500)
                {
                    lastUploadError = "Backend temporarily unavailable (HTTP " +
                                      response.StatusCode.ToString(CultureInfo.InvariantCulture) +
                                      "); readings remain queued for retry.";
                    IncreaseRetryDelay();
                }
                else
                {
                    RejectBatch(batch, "Backend rejected the telemetry batch (HTTP " +
                        response.StatusCode.ToString(CultureInfo.InvariantCulture) + ").");
                }

                RefreshPendingCount();
                PublishDashboardStatus();
                yield break;
            }

            TelemetryBatchResponsePayload parsedResponse;
            try
            {
                parsedResponse = JsonUtility.FromJson<TelemetryBatchResponsePayload>(response.Body);
            }
            catch (ArgumentException)
            {
                authenticationState = "UNKNOWN";
                lastUploadError = "Backend response could not be read; readings remain queued for retry.";
                IncreaseRetryDelay();
                PublishDashboardStatus();
                yield break;
            }

            if (parsedResponse == null || parsedResponse.results == null)
            {
                authenticationState = "UNKNOWN";
                lastUploadError = "Backend response was incomplete; readings remain queued for retry.";
                IncreaseRetryDelay();
                PublishDashboardStatus();
                yield break;
            }

            TelemetryUploadSummary summary;
            try
            {
                SanitizeReasons(parsedResponse);
                summary = uploadQueue.ApplyResponse(batch, parsedResponse);
            }
            catch (ArgumentException)
            {
                authenticationState = "UNKNOWN";
                lastUploadError = "Backend response did not match the telemetry batch; readings remain queued.";
                IncreaseRetryDelay();
                PublishDashboardStatus();
                yield break;
            }
            catch (IOException)
            {
                authenticationState = "UNKNOWN";
                lastUploadError = "Local queue could not be updated; readings remain available for retry.";
                IncreaseRetryDelay();
                PublishDashboardStatus();
                yield break;
            }
            catch (UnauthorizedAccessException)
            {
                authenticationState = "UNKNOWN";
                lastUploadError = "Local queue could not be updated; readings remain available for retry.";
                IncreaseRetryDelay();
                PublishDashboardStatus();
                yield break;
            }

            authenticationState = "AUTHENTICATED";
            acceptedCount = summary.AcceptedCount;
            duplicateCount = summary.DuplicateCount;
            rejectedCount = summary.RejectedCount;
            lastUploadError = summary.FirstRejectionReason ?? string.Empty;
            if (acceptedCount > 0 || duplicateCount > 0)
                lastSuccessfulUpload = DateTime.UtcNow.ToString(
                    "yyyy-MM-dd HH:mm:ss 'UTC'", CultureInfo.InvariantCulture);

            retryDelaySeconds = InitialRetryDelaySeconds;
            RefreshPendingCount();
            PublishDashboardStatus();
        }

        public IEnumerator ReportSimulatorHealth()
        {
            if (uploadQueue == null || !configurationIsValid)
                yield break;

            string body = "{\"queuedTelemetryCount\":" +
                          uploadQueue.Count.ToString(CultureInfo.InvariantCulture) +
                          ",\"rejectedTelemetryCount\":" +
                          uploadQueue.RejectedCount.ToString(CultureInfo.InvariantCulture) + "}";
            TelemetryHttpResponse response = null;
            string url = backendBaseUrl.TrimEnd('/') + SimulatorHealthPath;
            string authorization = BuildDeviceAuthorizationHeader(credentialId, credentialSecret);
            yield return httpTransport.SendAsync(
                url,
                authorization,
                body,
                result => response = result);

            if (response == null || response.HasNetworkError)
            {
                connectionState = "OFFLINE";
                authenticationState = "UNKNOWN";
                lastUploadError = "Simulator status could not reach the backend; live connectivity is unknown.";
                IncreaseRetryDelay();
                RefreshPendingCount();
                PublishDashboardStatus();
                yield break;
            }

            if (response.StatusCode == 401 || response.StatusCode == 403)
            {
                connectionState = "CONNECTED";
                authenticationState = "REJECTED";
                lastUploadError = "Simulator status authentication was rejected; check local device provisioning.";
                IncreaseRetryDelay();
                PublishDashboardStatus();
                yield break;
            }

            if (response.StatusCode < 200 || response.StatusCode >= 300)
            {
                connectionState = "CONNECTED";
                authenticationState = "UNKNOWN";
                lastUploadError = "Simulator status was not accepted (HTTP " +
                                  response.StatusCode.ToString(CultureInfo.InvariantCulture) + ").";
                if (response.StatusCode == 408 ||
                    response.StatusCode == 429 ||
                    response.StatusCode >= 500)
                    IncreaseRetryDelay();
                PublishDashboardStatus();
                yield break;
            }

            connectionState = "CONNECTED";
            authenticationState = "AUTHENTICATED";
            retryDelaySeconds = InitialRetryDelaySeconds;
            RefreshPendingCount();
            PublishDashboardStatus();
        }

        private void Start()
        {
            if (!Application.isPlaying)
                return;

            InitializeRuntime();
            if (simulation != null)
            {
                simulation.SnapshotUpdated += HandleSnapshotUpdated;
                lastObservedSimulationUpdateCount = simulation.UpdateCount;
                EnqueueSnapshot(simulation.CurrentSnapshot);
            }
            StartCoroutine(UploadLoop());
        }

        private void OnDestroy()
        {
            if (simulation != null)
                simulation.SnapshotUpdated -= HandleSnapshotUpdated;
        }

        private void InitializeRuntime()
        {
            if (isInitialized)
                return;

            string configuredBaseUrl = Environment.GetEnvironmentVariable("SMARTCOLLAR_API_BASE_URL");
            string configuredCredentialId =
                Environment.GetEnvironmentVariable("SMARTCOLLAR_DEVICE_CREDENTIAL_ID");
            string configuredSecret =
                Environment.GetEnvironmentVariable("SMARTCOLLAR_DEVICE_CREDENTIAL_SECRET");
            if (!string.IsNullOrWhiteSpace(configuredBaseUrl))
                backendBaseUrl = configuredBaseUrl.Trim();
            credentialId = configuredCredentialId;
            credentialSecret = configuredSecret;

            try
            {
                uploadQueue = new TelemetryUploadQueue();
                httpTransport = new UnityTelemetryHttpTransport();
                isInitialized = true;
                ValidateConfiguration();
            }
            catch (IOException)
            {
                configurationIsValid = false;
                configurationError = "The local telemetry queue could not be loaded.";
                connectionState = "QUEUE ERROR";
                lastUploadError = configurationError;
            }
            catch (UnauthorizedAccessException)
            {
                configurationIsValid = false;
                configurationError = "The local telemetry queue is not accessible.";
                connectionState = "QUEUE ERROR";
                lastUploadError = configurationError;
            }

            RefreshPendingCount();
            PublishDashboardStatus();
        }

        private void ValidateConfiguration()
        {
            Uri parsedUrl;
            bool validUrl = Uri.TryCreate(backendBaseUrl, UriKind.Absolute, out parsedUrl) &&
                            (parsedUrl.Scheme == Uri.UriSchemeHttps ||
                             (parsedUrl.Scheme == Uri.UriSchemeHttp && parsedUrl.IsLoopback));
            configurationIsValid =
                validUrl &&
                !string.IsNullOrWhiteSpace(credentialId) &&
                !string.IsNullOrWhiteSpace(credentialSecret) &&
                uploadQueue != null &&
                httpTransport != null;

            if (!validUrl)
                configurationError = "Use HTTPS for remote backends; HTTP is allowed only for localhost.";
            else if (string.IsNullOrWhiteSpace(credentialId) ||
                     string.IsNullOrWhiteSpace(credentialSecret))
                configurationError = "Device credentials are not configured in the local environment.";
            else
                configurationError = string.Empty;

            if (!configurationIsValid)
            {
                connectionState = validUrl ? "NOT CONFIGURED" : "INVALID URL";
                authenticationState = "NOT CONFIGURED";
                lastUploadError = configurationError;
            }
            else
            {
                connectionState = "WAITING";
                authenticationState = "NOT AUTHENTICATED";
                lastUploadError = string.Empty;
            }
        }

        private IEnumerator UploadLoop()
        {
            float nextHealthReportTime = 0f;
            while (true)
            {
                if (uploadQueue != null && uploadQueue.GetNextBatch(MaximumBatchSize).Count > 0)
                {
                    if (configurationIsValid)
                    {
                        yield return UploadPendingBatch();
                        if (connectionState == "CONNECTED" &&
                            authenticationState == "AUTHENTICATED")
                        {
                            yield return ReportSimulatorHealth();
                            nextHealthReportTime = Time.realtimeSinceStartup +
                                (authenticationState == "AUTHENTICATED"
                                    ? SimulatorHealthReportIntervalSeconds
                                    : retryDelaySeconds);
                        }
                        yield return new WaitForSecondsRealtime(retryDelaySeconds);
                    }
                    else
                    {
                        yield return new WaitForSecondsRealtime(MissingConfigurationPollDelaySeconds);
                    }
                }
                else
                {
                    if (configurationIsValid &&
                        Time.realtimeSinceStartup >= nextHealthReportTime)
                    {
                        yield return ReportSimulatorHealth();
                        nextHealthReportTime = Time.realtimeSinceStartup +
                            (authenticationState == "AUTHENTICATED"
                                ? SimulatorHealthReportIntervalSeconds
                                : retryDelaySeconds);
                    }
                    yield return new WaitForSecondsRealtime(IdlePollDelaySeconds);
                }
            }
        }

        private void HandleSnapshotUpdated(SimulatedTelemetrySnapshot snapshot)
        {
            if (simulation == null || simulation.UpdateCount == lastObservedSimulationUpdateCount)
                return;

            lastObservedSimulationUpdateCount = simulation.UpdateCount;
            EnqueueSnapshot(snapshot);
        }

        private void EnqueueSnapshot(SimulatedTelemetrySnapshot snapshot)
        {
            if (uploadQueue == null)
                return;

            try
            {
                TelemetryReadingPayload reading = TelemetryReadingPayload.FromSnapshot(
                    snapshot,
                    Guid.NewGuid().ToString("D"),
                    DateTime.UtcNow);
                uploadQueue.Enqueue(reading);
            }
            catch (ArgumentException)
            {
                lastUploadError = "An invalid simulated reading could not be queued.";
            }
            catch (IOException)
            {
                lastUploadError = "The local telemetry queue could not be saved.";
            }
            catch (UnauthorizedAccessException)
            {
                lastUploadError = "The local telemetry queue is not writable.";
            }

            RefreshPendingCount();
            PublishDashboardStatus();
        }

        private void RejectBatch(IList<TelemetryQueueEntry> batch, string reason)
        {
            TelemetryReadingResultPayload[] results = new TelemetryReadingResultPayload[batch.Count];
            for (int i = 0; i < batch.Count; i++)
            {
                results[i] = new TelemetryReadingResultPayload
                {
                    eventUuid = batch[i].eventUuid,
                    status = "REJECTED",
                    reason = reason
                };
            }

            TelemetryBatchResponsePayload response = new TelemetryBatchResponsePayload
            {
                rejectedCount = results.Length,
                results = results
            };
            try
            {
                TelemetryUploadSummary summary = uploadQueue.ApplyResponse(batch, response);
                acceptedCount = summary.AcceptedCount;
                duplicateCount = summary.DuplicateCount;
                rejectedCount = summary.RejectedCount;
                lastUploadError = summary.FirstRejectionReason ?? reason;
            }
            catch (IOException)
            {
                lastUploadError = "The local telemetry queue could not be updated.";
            }
            catch (UnauthorizedAccessException)
            {
                lastUploadError = "The local telemetry queue could not be updated.";
            }
        }

        private void SanitizeReasons(TelemetryBatchResponsePayload response)
        {
            if (response.results == null)
                return;

            foreach (TelemetryReadingResultPayload result in response.results)
            {
                if (result == null || string.IsNullOrEmpty(result.reason))
                    continue;

                string safeReason = result.reason;
                if (!string.IsNullOrEmpty(credentialSecret))
                    safeReason = safeReason.Replace(credentialSecret, "[redacted]");
                if (!string.IsNullOrEmpty(credentialId))
                    safeReason = safeReason.Replace(credentialId, "[redacted]");
                result.reason = safeReason;
            }
        }

        private void RefreshPendingCount()
        {
            pendingCount = uploadQueue != null ? uploadQueue.Count : 0;
        }

        private void PublishDashboardStatus()
        {
            if (dashboard != null)
            {
                dashboard.UpdateBackendStatus(
                    connectionState,
                    authenticationState,
                    lastSuccessfulUpload,
                    pendingCount,
                    acceptedCount,
                    duplicateCount,
                    rejectedCount,
                    lastUploadError);
            }
        }

        private void IncreaseRetryDelay()
        {
            retryDelaySeconds = Mathf.Min(retryDelaySeconds * 2f, MaximumRetryDelaySeconds);
        }

        private static string BuildBatchJson(IList<TelemetryQueueEntry> batch)
        {
            StringBuilder body = new StringBuilder("{\"readings\":[");
            for (int i = 0; i < batch.Count; i++)
            {
                if (i > 0)
                    body.Append(',');
                body.Append(batch[i].readingJson);
            }
            return body.Append("]}").ToString();
        }
    }
}
