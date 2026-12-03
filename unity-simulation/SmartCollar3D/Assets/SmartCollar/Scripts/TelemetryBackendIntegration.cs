using System;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Security.Cryptography;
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
        private const string SimulatorLocalEventsPath = "/api/device/v1/simulator/local-events";
        private const float SimulatorHealthReportIntervalSeconds = 30f;

        [SerializeField] private CollarTelemetrySimulation simulation;
        [SerializeField] private TelemetryDashboardPanel dashboard;
        [SerializeField] private SimulatedGatewayLocalResponse localResponse;
        [SerializeField] private bool enableTestOnlyLocalEventGeneration;
        [SerializeField] private string backendBaseUrl = "http://localhost:8080";
        [SerializeField] private string credentialEnvironmentSuffix;

        [NonSerialized] private TelemetryUploadQueue uploadQueue;
        [NonSerialized] private ITelemetryHttpTransport httpTransport;
        [NonSerialized] private string credentialId;
        [NonSerialized] private string credentialSecret;
        [NonSerialized] private string gatewayId;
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
        [NonSerialized] private System.Random retryRandom = new System.Random();
        [NonSerialized] private bool isUploading;
        [NonSerialized] private bool isReportingSimulatorHealth;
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
        public string GatewayId => gatewayId ?? string.Empty;
        public string CredentialEnvironmentSuffix => credentialEnvironmentSuffix ?? string.Empty;
        public int LocalEventCount => uploadQueue != null ? uploadQueue.LocalEventCount : 0;
        public int SynchronizationFailureCount =>
            uploadQueue != null ? uploadQueue.SynchronizationFailureCount : 0;
        public DateTime? OldestPendingMeasuredAtUtc =>
            uploadQueue != null ? uploadQueue.OldestPendingMeasuredAtUtc : null;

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

        public void ConfigureSoftwareGateway(string registeredGatewayId, string credentialSuffix)
        {
            if (credentialSuffix == null)
                throw new ArgumentNullException(nameof(credentialSuffix));
            if (!Guid.TryParse(registeredGatewayId, out _))
                throw new ArgumentException("A registered gateway UUID is required.", nameof(registeredGatewayId));
            gatewayId = registeredGatewayId;
            credentialEnvironmentSuffix = credentialSuffix;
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
            if (isUploading)
                yield break;

            isUploading = true;
            try
            {
                yield return UploadPendingBatchCore();
            }
            finally
            {
                isUploading = false;
            }
        }

        private IEnumerator UploadPendingBatchCore()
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
                RecordSynchronizationFailure();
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
                RecordSynchronizationFailure();
                authenticationState = "REJECTED";
                lastUploadError = "Device authentication was rejected; check local provisioning and collar status.";
                IncreaseRetryDelay();
                PublishDashboardStatus();
                yield break;
            }

            if (response.StatusCode < 200 || response.StatusCode >= 300)
            {
                RecordSynchronizationFailure();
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
                RecordSynchronizationFailure();
                authenticationState = "UNKNOWN";
                lastUploadError = "Backend response could not be read; readings remain queued for retry.";
                IncreaseRetryDelay();
                PublishDashboardStatus();
                yield break;
            }

            if (parsedResponse == null || parsedResponse.results == null)
            {
                RecordSynchronizationFailure();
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
                summary = uploadQueue.ApplyResponse(batch, parsedResponse, DateTime.UtcNow);
            }
            catch (ArgumentException)
            {
                RecordSynchronizationFailure();
                authenticationState = "UNKNOWN";
                lastUploadError = "Backend response did not match the telemetry batch; readings remain queued.";
                IncreaseRetryDelay();
                PublishDashboardStatus();
                yield break;
            }
            catch (IOException)
            {
                RecordSynchronizationFailure();
                authenticationState = "UNKNOWN";
                lastUploadError = "Local queue could not be updated; readings remain available for retry.";
                IncreaseRetryDelay();
                PublishDashboardStatus();
                yield break;
            }
            catch (UnauthorizedAccessException)
            {
                RecordSynchronizationFailure();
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
                lastSuccessfulUpload = FormatUtc(uploadQueue.LastSuccessfulSyncAtUtc);

            retryDelaySeconds = InitialRetryDelaySeconds;
            RefreshPendingCount();
            PublishDashboardStatus();
        }

        public IEnumerator ReportSimulatorHealth()
        {
            if (isReportingSimulatorHealth)
                yield break;

            if (uploadQueue == null || !configurationIsValid)
                yield break;

            string body = BuildSimulatorHealthJson();
            TelemetryHttpResponse response = null;
            string url = backendBaseUrl.TrimEnd('/') + SimulatorHealthPath;
            string authorization = BuildDeviceAuthorizationHeader(credentialId, credentialSecret);
            isReportingSimulatorHealth = true;
            try
            {
                yield return httpTransport.SendAsync(
                    url,
                    authorization,
                    body,
                    result => response = result);
            }
            finally
            {
                isReportingSimulatorHealth = false;
            }

            if (response == null || response.HasNetworkError)
            {
                RecordSynchronizationFailure();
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
                RecordSynchronizationFailure();
                connectionState = "CONNECTED";
                authenticationState = "REJECTED";
                lastUploadError = "Simulator status authentication was rejected; check local device provisioning.";
                IncreaseRetryDelay();
                PublishDashboardStatus();
                yield break;
            }

            if (response.StatusCode < 200 || response.StatusCode >= 300)
            {
                RecordSynchronizationFailure();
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
            try
            {
                uploadQueue.AcknowledgeAppliedRetryCommands();
                ApplyPendingRetryCommands(response.Body);
            }
            catch (ArgumentException)
            {
                lastUploadError = "A gateway command response could not be read.";
                RecordSynchronizationFailure();
            }
            catch (IOException)
            {
                lastUploadError = "A gateway command could not be saved locally.";
                RecordSynchronizationFailure();
            }
            catch (UnauthorizedAccessException)
            {
                lastUploadError = "A gateway command could not be saved locally.";
                RecordSynchronizationFailure();
            }
            RefreshPendingCount();
            PublishDashboardStatus();
            yield return UploadPendingLocalEvents();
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
            string credentialVariableSuffix = string.IsNullOrWhiteSpace(credentialEnvironmentSuffix)
                ? string.Empty
                : "_" + credentialEnvironmentSuffix;
            string configuredCredentialId = Environment.GetEnvironmentVariable(
                "SMARTCOLLAR_DEVICE_CREDENTIAL_ID" + credentialVariableSuffix);
            string configuredSecret = Environment.GetEnvironmentVariable(
                "SMARTCOLLAR_DEVICE_CREDENTIAL_SECRET" + credentialVariableSuffix);
            if (string.IsNullOrWhiteSpace(credentialEnvironmentSuffix))
                gatewayId = Environment.GetEnvironmentVariable("SMARTCOLLAR_SIMULATED_GATEWAY_ID");
            if (!string.IsNullOrWhiteSpace(configuredBaseUrl))
                backendBaseUrl = configuredBaseUrl.Trim();
            credentialId = configuredCredentialId;
            credentialSecret = configuredSecret;

            try
            {
                uploadQueue = new TelemetryUploadQueue(GetQueueFilePath());
                lastSuccessfulUpload = FormatUtc(uploadQueue.LastSuccessfulSyncAtUtc);
                httpTransport = new UnityTelemetryHttpTransport();
                if (localResponse == null)
                    localResponse = GetComponent<SimulatedGatewayLocalResponse>();
                if (localResponse != null)
                {
                    localResponse.Configure(uploadQueue);
                    localResponse.RecoverPendingResponses();
                }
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
                        yield return new WaitForSecondsRealtime(NextRetryWaitSeconds());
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
                                : NextRetryWaitSeconds());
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

            DateTime measuredAtUtc = default(DateTime);
            TelemetryQueueEntry entry = null;
            try
            {
                measuredAtUtc = DateTime.UtcNow;
                TelemetryReadingPayload reading = TelemetryReadingPayload.FromSnapshot(
                    snapshot,
                    Guid.NewGuid().ToString("D"),
                    measuredAtUtc);
                entry = uploadQueue.Enqueue(reading);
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
            catch (InvalidOperationException)
            {
                lastUploadError = "The local telemetry queue is full; this new reading was not retained.";
            }

            if (entry == null)
            {
                RefreshPendingCount();
                PublishDashboardStatus();
                return;
            }

            try
            {
                EvaluateTestOnlyLocalEvent(snapshot, entry, measuredAtUtc);
            }
            catch (IOException)
            {
                lastUploadError = "The test-only local event could not be saved; telemetry remains queued.";
            }
            catch (UnauthorizedAccessException)
            {
                lastUploadError = "The test-only local event could not be saved; telemetry remains queued.";
            }
            catch (InvalidOperationException)
            {
                lastUploadError = "The local event history is full; telemetry remains queued.";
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

        private IEnumerator UploadPendingLocalEvents()
        {
            if (uploadQueue == null ||
                !configurationIsValid ||
                !Guid.TryParse(gatewayId, out _))
                yield break;

            List<TelemetryLocalEventEntry> events = uploadQueue.GetPendingLocalEvents(
                MaximumBatchSize);
            if (events.Count == 0)
                yield break;

            SimulatorLocalEventPayload[] payloadEvents =
                new SimulatorLocalEventPayload[events.Count];
            for (int i = 0; i < events.Count; i++)
            {
                payloadEvents[i] = new SimulatorLocalEventPayload
                {
                    eventUuid = events[i].eventUuid,
                    occurredAt = events[i].occurredAtUtc,
                    eventType = events[i].eventType
                };
            }

            string body = JsonUtility.ToJson(new SimulatorLocalEventBatchPayload
            {
                gatewayId = gatewayId,
                events = payloadEvents
            });
            TelemetryHttpResponse response = null;
            yield return httpTransport.SendAsync(
                backendBaseUrl.TrimEnd('/') + SimulatorLocalEventsPath,
                BuildDeviceAuthorizationHeader(credentialId, credentialSecret),
                body,
                result => response = result);

            if (response == null || response.HasNetworkError ||
                response.StatusCode < 200 || response.StatusCode >= 300)
            {
                RecordSynchronizationFailure();
                yield break;
            }

            SimulatorLocalEventBatchResponsePayload parsed;
            try
            {
                parsed = JsonUtility.FromJson<SimulatorLocalEventBatchResponsePayload>(
                    response.Body);
            }
            catch (ArgumentException)
            {
                RecordSynchronizationFailure();
                yield break;
            }

            if (parsed == null || parsed.results == null)
            {
                RecordSynchronizationFailure();
                yield break;
            }

            HashSet<string> confirmed = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            HashSet<string> rejected = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (SimulatorLocalEventResultPayload result in parsed.results)
            {
                if (result != null &&
                    !string.IsNullOrWhiteSpace(result.eventUuid) &&
                    (string.Equals(result.status, "ACCEPTED", StringComparison.OrdinalIgnoreCase) ||
                     string.Equals(result.status, "DUPLICATE", StringComparison.OrdinalIgnoreCase)))
                    confirmed.Add(result.eventUuid);
                else if (result != null &&
                         !string.IsNullOrWhiteSpace(result.eventUuid) &&
                         string.Equals(result.status, "REJECTED", StringComparison.OrdinalIgnoreCase))
                    rejected.Add(result.eventUuid);
            }

            try
            {
                uploadQueue.MarkLocalEventsSynchronized(confirmed);
                uploadQueue.MarkLocalEventsRejected(rejected);
                if (rejected.Count > 0)
                    RecordSynchronizationFailure();
            }
            catch (IOException)
            {
                RecordSynchronizationFailure();
            }
            catch (UnauthorizedAccessException)
            {
                RecordSynchronizationFailure();
            }
            PublishDashboardStatus();
        }

        private void ApplyPendingRetryCommands(string responseBody)
        {
            if (string.IsNullOrWhiteSpace(responseBody))
                return;

            SimulatorGatewayHealthResponsePayload response =
                JsonUtility.FromJson<SimulatorGatewayHealthResponsePayload>(responseBody);
            if (response == null || response.pendingRetryCommands == null)
                return;

            int appliedCommandCount = uploadQueue.AppliedRetryCommandIds.Length;
            foreach (SimulatorRetryCommandPayload command in response.pendingRetryCommands)
            {
                if (appliedCommandCount >= 1000)
                    break;
                if (command == null ||
                    !string.Equals(command.status, "PENDING", StringComparison.OrdinalIgnoreCase) ||
                    string.IsNullOrWhiteSpace(command.commandId) ||
                    string.IsNullOrWhiteSpace(command.eventUuid))
                    continue;
                if (uploadQueue.ApplyRetryCommand(command.commandId, command.eventUuid))
                    appliedCommandCount++;
            }
        }

        private string BuildSimulatorHealthJson()
        {
            SimulatorHealthRequestPayload payload = new SimulatorHealthRequestPayload
            {
                queuedTelemetryCount = uploadQueue.Count,
                rejectedTelemetryCount = uploadQueue.RejectedCount,
                oldestPendingAt = FormatUtcIso(uploadQueue.OldestPendingMeasuredAtUtc),
                lastSuccessfulSyncAt = FormatUtcIso(uploadQueue.LastSuccessfulSyncAtUtc),
                gatewayId = Guid.TryParse(gatewayId, out _) ? gatewayId : null,
                localEventCount = uploadQueue.LocalEventCount,
                synchronizationFailureCount = uploadQueue.SynchronizationFailureCount,
                rejectedReadings = uploadQueue.GetRejectedReports().ToArray(),
                rejectedReadingsComplete = uploadQueue.RejectedCount <= 1000,
                appliedRetryCommandIds = uploadQueue.AppliedRetryCommandIds
            };
            string json = JsonUtility.ToJson(payload);
            json = PreserveNullJsonString(json, "oldestPendingAt", payload.oldestPendingAt);
            json = PreserveNullJsonString(json, "lastSuccessfulSyncAt", payload.lastSuccessfulSyncAt);
            json = PreserveNullJsonString(json, "gatewayId", payload.gatewayId);
            return json;
        }

        private static string PreserveNullJsonString(string json, string fieldName, string value)
        {
            if (value != null)
                return json;

            return json.Replace("\"" + fieldName + "\":\"\"", "\"" + fieldName + "\":null");
        }

        private void EvaluateTestOnlyLocalEvent(
            SimulatedTelemetrySnapshot snapshot,
            TelemetryQueueEntry telemetryEntry,
            DateTime occurredAtUtc)
        {
            if (localResponse == null ||
                snapshot == null ||
                telemetryEntry == null ||
                !Guid.TryParse(gatewayId, out _))
                return;

            string eventUuid;
            if (!SimulatorLocalEventEvaluator.TryEvaluateTestOnly(
                enableTestOnlyLocalEventGeneration,
                snapshot,
                telemetryEntry.eventUuid,
                out eventUuid))
                return;
            bool recorded = uploadQueue.RecordLocalEvent(
                eventUuid, occurredAtUtc, "SIMULATOR_TEST_ONLY");
            if (recorded)
                localResponse.ActivateTestOnlyEvent(eventUuid);
        }

        private void RecordSynchronizationFailure()
        {
            if (uploadQueue == null)
                return;
            try
            {
                uploadQueue.RecordSynchronizationFailure();
            }
            catch (IOException)
            {
                lastUploadError = "Synchronization failed and its local counter could not be saved.";
            }
            catch (UnauthorizedAccessException)
            {
                lastUploadError = "Synchronization failed and its local counter could not be saved.";
            }
        }

        private string GetQueueFilePath()
        {
            if (string.IsNullOrWhiteSpace(credentialEnvironmentSuffix))
                return null;

            byte[] input = Encoding.UTF8.GetBytes(credentialEnvironmentSuffix);
            byte[] digest;
            using (SHA256 algorithm = SHA256.Create())
                digest = algorithm.ComputeHash(input);
            Array.Clear(input, 0, input.Length);
            StringBuilder name = new StringBuilder("smartcollar-gateway-collar-");
            for (int i = 0; i < 8; i++)
                name.Append(digest[i].ToString("x2", CultureInfo.InvariantCulture));
            Array.Clear(digest, 0, digest.Length);
            name.Append("-queue.json");
            return Path.Combine(Application.persistentDataPath, name.ToString());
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
                    lastUploadError,
                    uploadQueue != null
                        ? FormatUtc(uploadQueue.OldestPendingMeasuredAtUtc)
                        : "unknown",
                    gatewayId,
                    uploadQueue != null ? uploadQueue.LocalEventCount : 0,
                    uploadQueue != null ? uploadQueue.SynchronizationFailureCount : 0);
            }
        }

        private void IncreaseRetryDelay()
        {
            retryDelaySeconds = Mathf.Min(retryDelaySeconds * 2f, MaximumRetryDelaySeconds);
        }

        private float NextRetryWaitSeconds()
        {
            if (retryRandom == null)
                retryRandom = new System.Random();
            double jitteredDelay = retryDelaySeconds * (0.5d + retryRandom.NextDouble() * 0.5d);
            return (float)jitteredDelay;
        }

        private static string FormatUtc(DateTime? value)
        {
            return value.HasValue
                ? value.Value.ToString("yyyy-MM-dd HH:mm:ss 'UTC'", CultureInfo.InvariantCulture)
                : "Never";
        }

        private static string FormatUtcIso(DateTime? value)
        {
            return value.HasValue
                ? value.Value.ToUniversalTime().ToString("o", CultureInfo.InvariantCulture)
                : null;
        }

        private static string JsonStringOrNull(string value)
        {
            if (value == null)
                return "null";
            return "\"" + value.Replace("\\", "\\\\").Replace("\"", "\\\"") + "\"";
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
