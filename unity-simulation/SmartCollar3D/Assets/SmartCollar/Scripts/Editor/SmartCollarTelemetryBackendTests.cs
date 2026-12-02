using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using SmartCollar;
using UnityEditor;
using UnityEngine;

namespace SmartCollar.Editor
{
    public static class SmartCollarTelemetryBackendTests
    {
        private const string PrefabPath = "Assets/SmartCollar/Prefabs/SmartCollarPrototype.prefab";
        private const string TestCredentialId = "test-credential-id";
        private const string TestCredentialSecret = "test-only-secret";

        private sealed class MockTelemetryTransport : ITelemetryHttpTransport
        {
            public readonly List<string> RequestBodies = new List<string>();
            public readonly List<string> AuthorizationHeaders = new List<string>();
            public readonly List<string> RequestUrls = new List<string>();
            public TelemetryHttpResponse NextResponse;

            public IEnumerator SendAsync(
                string url,
                string authorizationHeader,
                string requestBody,
                Action<TelemetryHttpResponse> completed)
            {
                RequestUrls.Add(url);
                AuthorizationHeaders.Add(authorizationHeader);
                RequestBodies.Add(requestBody);
                completed(NextResponse);
                yield break;
            }
        }

        [MenuItem("SmartCollar/Backend/Run Integration Tests")]
        public static void RunAll()
        {
            string temporaryDirectory = Path.Combine(
                Path.GetTempPath(), "SmartCollarBackendTests-" + Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(temporaryDirectory);
            GameObject simulationObject = null;
            try
            {
                simulationObject = new GameObject("SmartCollarTelemetryTestSimulation");
                CollarTelemetrySimulation simulation =
                    simulationObject.AddComponent<CollarTelemetrySimulation>();
                simulation.InitializeDemonstration();
                SimulatedTelemetrySnapshot snapshot = simulation.CurrentSnapshot;

                int passed = 0;
                RunTest("JSON serialization", () => TestSerialization(snapshot));
                passed++;
                RunTest("device authorization", TestAuthorizationHeader);
                passed++;
                RunTest("queue persistence and stable IDs", () =>
                    TestQueuePersistence(snapshot, temporaryDirectory));
                passed++;
                RunTest("accepted and duplicate responses", () =>
                    TestAcceptedAndDuplicate(snapshot, temporaryDirectory));
                passed++;
                RunTest("partial acceptance and rejected diagnostics", () =>
                    TestPartialBatch(snapshot, temporaryDirectory));
                passed++;
                RunTest("offline retry and missing credentials", () =>
                    TestOfflineRetryAndMissingCredentials(snapshot, temporaryDirectory));
                passed++;
                RunTest("authenticated simulator health reporting", () =>
                    TestSimulatorHealthReporting(snapshot, temporaryDirectory));
                passed++;
                RunTest("batch limit and empty queue", () =>
                    TestBatchLimit(snapshot, temporaryDirectory));
                passed++;
                RunTest("dashboard backend status", TestDashboardStatus);
                passed++;
                RunTest("simulated local alert response", TestLocalSmartResponseSimulation);
                passed++;

                Debug.Log("SmartCollar telemetry backend tests passed: " + passed + "/10.");
            }
            finally
            {
                if (simulationObject != null)
                    UnityEngine.Object.DestroyImmediate(simulationObject);
                if (Directory.Exists(temporaryDirectory))
                    Directory.Delete(temporaryDirectory, true);
            }
        }

        public static void RunAllInBatchMode()
        {
            RunAll();
        }

        private static void TestSerialization(SimulatedTelemetrySnapshot snapshot)
        {
            string eventUuid = Guid.NewGuid().ToString("D");
            DateTime measuredAt = new DateTime(2026, 2, 1, 12, 30, 45, DateTimeKind.Utc);
            TelemetryReadingPayload payload =
                TelemetryReadingPayload.FromSnapshot(snapshot, eventUuid, measuredAt);
            string json = payload.ToJson();

            Require(json.Contains("\"eventUuid\":\"" + eventUuid + "\""),
                "The event UUID is not serialized.");
            Require(json.Contains("\"measuredAt\":\"2026-02-01T12:30:45.000Z\""),
                "The measurement timestamp is not serialized in UTC.");
            Require(json.Contains("\"gpsFixStatus\":\"FIX_3D\"") &&
                    json.Contains("\"loraCommunicationStatus\"") &&
                    json.Contains("\"loraRssiDbm\"") &&
                    json.Contains("\"esp32Status\"") &&
                    json.Contains("\"schemaVersion\":1"),
                "The serialized reading does not match the backend telemetry schema.");
            Require(!json.Contains("dataOrigin") &&
                    !json.Contains("collarId") &&
                    !json.Contains("farmId") &&
                    !json.Contains("hasGpsFix"),
                "The payload includes server-controlled or simulator-only fields.");
            Require(json.Contains("\"movementState\":\"") &&
                    json.Contains("\"batteryCondition\":\""),
                "Movement and battery values were not mapped to backend status fields.");
        }

        private static void TestAuthorizationHeader()
        {
            string header = TelemetryBackendIntegration.BuildDeviceAuthorizationHeader(
                TestCredentialId, TestCredentialSecret);
            Require(header == "Device " + TestCredentialId + "." + TestCredentialSecret,
                "Device authorization does not follow the existing backend scheme.");
        }

        private static void TestQueuePersistence(
            SimulatedTelemetrySnapshot snapshot,
            string temporaryDirectory)
        {
            string path = Path.Combine(temporaryDirectory, "persistent-queue.json");
            string eventUuid = Guid.NewGuid().ToString("D");
            TelemetryReadingPayload reading =
                TelemetryReadingPayload.FromSnapshot(snapshot, eventUuid, DateTime.UtcNow);
            TelemetryUploadQueue firstQueue = new TelemetryUploadQueue(path);
            TelemetryQueueEntry firstEntry = firstQueue.Enqueue(reading);
            TelemetryQueueEntry sameEvent = firstQueue.Enqueue(reading);
            Require(firstQueue.Count == 1 && sameEvent.eventUuid == eventUuid,
                "Enqueuing the same event twice created a duplicate.");

            TelemetryUploadQueue reloadedQueue = new TelemetryUploadQueue(path);
            Require(reloadedQueue.Count == 1 &&
                    reloadedQueue.GetNextBatch(100)[0].eventUuid == firstEntry.eventUuid &&
                    reloadedQueue.GetNextBatch(100)[0].readingJson == firstEntry.readingJson,
                "The persisted event ID or payload changed after reload.");
            string protectedFile = File.ReadAllText(path);
            Require(HasQueueProtectionHeader(path) &&
                    !protectedFile.Contains(eventUuid) &&
                    !protectedFile.Contains(firstEntry.readingJson),
                "The persisted queue is not protected from plaintext inspection.");

            string legacyPath = Path.Combine(temporaryDirectory, "legacy-queue.json");
            File.WriteAllText(
                legacyPath,
                JsonUtility.ToJson(new TelemetryQueueFile
                {
                    readings = new List<TelemetryQueueEntry>
                    {
                        new TelemetryQueueEntry
                        {
                            eventUuid = eventUuid,
                            readingJson = reading.ToJson(),
                            rejectionReason = string.Empty
                        }
                    }
                }));
            TelemetryUploadQueue migratedQueue = new TelemetryUploadQueue(legacyPath);
            Require(migratedQueue.Count == 1 &&
                    HasQueueProtectionHeader(legacyPath) &&
                    !File.ReadAllText(legacyPath).Contains(eventUuid),
                "A legacy plaintext queue was not migrated to protected storage.");
        }

        private static void TestAcceptedAndDuplicate(
            SimulatedTelemetrySnapshot snapshot,
            string temporaryDirectory)
        {
            TelemetryUploadQueue queue = CreateQueue(temporaryDirectory, "successful-queue.json");
            MockTelemetryTransport transport = new MockTelemetryTransport();
            TelemetryBackendIntegration integration = CreateIntegration(
                queue, transport, TestCredentialId, TestCredentialSecret);
            try
            {
                TelemetryQueueEntry accepted = queue.Enqueue(CreateReading(snapshot));
                transport.NextResponse = Response(
                    200,
                    Result(accepted.eventUuid, "ACCEPTED", null));
                RunCoroutine(integration.UploadPendingBatch());
                Require(queue.Count == 0 && integration.AcceptedCount == 1,
                    "An accepted reading was not removed from the queue.");
                Require(transport.RequestUrls[0] ==
                        "http://localhost:8080/api/device/v1/telemetry/batches",
                    "The upload used the wrong telemetry endpoint.");
                Require(transport.AuthorizationHeaders[0] ==
                        "Device " + TestCredentialId + "." + TestCredentialSecret,
                    "The existing device authorization scheme was not sent.");
                Require(transport.RequestBodies[0].StartsWith("{\"readings\":[", StringComparison.Ordinal),
                    "Telemetry was not sent as a batch readings payload.");

                TelemetryQueueEntry duplicate = queue.Enqueue(CreateReading(snapshot));
                transport.NextResponse = Response(
                    200,
                    Result(duplicate.eventUuid, "DUPLICATE", "Event UUID was already received"));
                RunCoroutine(integration.UploadPendingBatch());
                Require(queue.Count == 0 && integration.DuplicateCount == 1,
                    "A duplicate event was not removed from the retry queue.");
            }
            finally
            {
                UnityEngine.Object.DestroyImmediate(integration.gameObject);
            }
        }

        private static void TestPartialBatch(
            SimulatedTelemetrySnapshot snapshot,
            string temporaryDirectory)
        {
            TelemetryUploadQueue queue = CreateQueue(temporaryDirectory, "partial-queue.json");
            MockTelemetryTransport transport = new MockTelemetryTransport();
            TelemetryBackendIntegration integration = CreateIntegration(
                queue, transport, TestCredentialId, TestCredentialSecret);
            try
            {
                TelemetryQueueEntry accepted = queue.Enqueue(CreateReading(snapshot));
                TelemetryQueueEntry duplicate = queue.Enqueue(CreateReading(snapshot));
                TelemetryQueueEntry rejected = queue.Enqueue(CreateReading(snapshot));
                transport.NextResponse = Response(
                    200,
                    Result(accepted.eventUuid, "ACCEPTED", null),
                    Result(duplicate.eventUuid, "DUPLICATE", null),
                    Result(rejected.eventUuid, "REJECTED", "invalid value " + TestCredentialSecret));

                RunCoroutine(integration.UploadPendingBatch());
                Require(queue.Count == 1 &&
                        integration.AcceptedCount == 1 &&
                        integration.DuplicateCount == 1 &&
                        integration.RejectedCount == 1,
                    "Mixed batch outcomes were not handled independently.");
                TelemetryQueueEntry retained = queue.GetNextBatch(100).Count == 0
                    ? GetQueuedEntry(queue, rejected.eventUuid)
                    : null;
                Require(retained != null &&
                        retained.rejectionReason.Contains("[redacted]") &&
                        !retained.rejectionReason.Contains(TestCredentialSecret),
                    "A rejected reading was not retained with a safe diagnostic.");
            }
            finally
            {
                UnityEngine.Object.DestroyImmediate(integration.gameObject);
            }
        }

        private static void TestOfflineRetryAndMissingCredentials(
            SimulatedTelemetrySnapshot snapshot,
            string temporaryDirectory)
        {
            TelemetryUploadQueue queue = CreateQueue(temporaryDirectory, "retry-queue.json");
            MockTelemetryTransport transport = new MockTelemetryTransport();
            TelemetryBackendIntegration integration = CreateIntegration(
                queue, transport, TestCredentialId, TestCredentialSecret);
            try
            {
                TelemetryQueueEntry queued = queue.Enqueue(CreateReading(snapshot));
                transport.NextResponse = new TelemetryHttpResponse(0, string.Empty, true);
                RunCoroutine(integration.UploadPendingBatch());
                Require(queue.Count == 1 &&
                        integration.ConnectionState == "OFFLINE" &&
                        !integration.LastUploadError.Contains(TestCredentialSecret),
                    "An offline response lost queued data or exposed a credential.");
                string firstAttemptBody = transport.RequestBodies[0];

                transport.NextResponse = Response(
                    200,
                    Result(queued.eventUuid, "ACCEPTED", null));
                RunCoroutine(integration.UploadPendingBatch());
                Require(queue.Count == 0 &&
                        transport.RequestBodies[1] == firstAttemptBody &&
                        transport.RequestBodies[1].Contains(queued.eventUuid),
                    "A retry did not retain the exact event UUID and body.");

                TelemetryQueueEntry waitingForCredentials = queue.Enqueue(CreateReading(snapshot));
                int requestCount = transport.RequestBodies.Count;
                integration.Configure(
                    null,
                    null,
                    queue,
                    transport,
                    "http://localhost:8080",
                    string.Empty,
                    string.Empty);
                RunCoroutine(integration.UploadPendingBatch());
                Require(queue.Count == 1 &&
                        transport.RequestBodies.Count == requestCount &&
                        !integration.IsConfigured &&
                        integration.LastUploadError.Contains("not configured"),
                    "Missing credentials did not fail safely without sending a request.");
                Require(GetQueuedEntry(queue, waitingForCredentials.eventUuid) != null,
                    "The reading was not retained while credentials were missing.");
            }
            finally
            {
                UnityEngine.Object.DestroyImmediate(integration.gameObject);
            }
        }

        private static void TestBatchLimit(
            SimulatedTelemetrySnapshot snapshot,
            string temporaryDirectory)
        {
            TelemetryUploadQueue queue = CreateQueue(temporaryDirectory, "batch-limit-queue.json");
            MockTelemetryTransport transport = new MockTelemetryTransport();
            TelemetryBackendIntegration integration = CreateIntegration(
                queue, transport, TestCredentialId, TestCredentialSecret);
            try
            {
                for (int i = 0; i < 101; i++)
                    queue.Enqueue(CreateReading(snapshot));

                List<TelemetryQueueEntry> firstBatch = queue.GetNextBatch(100);
                Require(firstBatch.Count == 100, "The client did not cap upload batches at 100.");
                TelemetryReadingResultPayload[] results = new TelemetryReadingResultPayload[100];
                for (int i = 0; i < firstBatch.Count; i++)
                    results[i] = Result(firstBatch[i].eventUuid, "ACCEPTED", null);

                transport.NextResponse = Response(200, results);
                RunCoroutine(integration.UploadPendingBatch());
                Require(queue.Count == 1 && transport.RequestBodies.Count == 1,
                    "The first upload did not process exactly one capped batch.");
                TelemetryQueueEntry remaining = queue.GetNextBatch(100)[0];
                transport.NextResponse = Response(
                    200,
                    Result(remaining.eventUuid, "ACCEPTED", null));
                RunCoroutine(integration.UploadPendingBatch());
                Require(transport.RequestBodies.Count == 2 && queue.Count == 0,
                    "The remaining queued reading was not sent in a second batch.");
                RunCoroutine(integration.UploadPendingBatch());
                Require(transport.RequestBodies.Count == 2,
                    "An empty queue unexpectedly sent another request.");
            }
            finally
            {
                UnityEngine.Object.DestroyImmediate(integration.gameObject);
            }
        }

        private static void TestSimulatorHealthReporting(
            SimulatedTelemetrySnapshot snapshot,
            string temporaryDirectory)
        {
            TelemetryUploadQueue queue = CreateQueue(temporaryDirectory, "health-queue.json");
            TelemetryQueueEntry rejected = queue.Enqueue(CreateReading(snapshot));
            queue.ApplyResponse(
                new List<TelemetryQueueEntry> { rejected },
                new TelemetryBatchResponsePayload
                {
                    results = new[]
                    {
                        Result(rejected.eventUuid, "REJECTED", "Validation failed")
                    }
                });
            Require(queue.Count == 1 && queue.RejectedCount == 1,
                "A rejected item was not retained in the simulator queue.");

            MockTelemetryTransport transport = new MockTelemetryTransport
            {
                NextResponse = new TelemetryHttpResponse(200, "{}", false)
            };
            TelemetryBackendIntegration integration = CreateIntegration(
                queue, transport, TestCredentialId, TestCredentialSecret);
            try
            {
                RunCoroutine(integration.ReportSimulatorHealth());
                Require(transport.RequestUrls.Count == 1 &&
                        transport.RequestUrls[0] ==
                            "http://localhost:8080/api/device/v1/simulator/health" &&
                        transport.AuthorizationHeaders[0] ==
                            "Device " + TestCredentialId + "." + TestCredentialSecret &&
                        transport.RequestBodies[0] ==
                            "{\"queuedTelemetryCount\":1,\"rejectedTelemetryCount\":1}",
                    "Simulator health did not report authenticated queue state.");
                Require(integration.ConnectionState == "CONNECTED" &&
                        integration.AuthenticationState == "AUTHENTICATED",
                    "A successful simulator health report did not update connection state.");
            }
            finally
            {
                UnityEngine.Object.DestroyImmediate(integration.gameObject);
            }
        }

        private static void TestDashboardStatus()
        {
            GameObject prefab = AssetDatabase.LoadAssetAtPath<GameObject>(PrefabPath);
            Require(prefab != null, "The simulator prefab must be built before dashboard tests run.");
            GameObject instance = PrefabUtility.InstantiatePrefab(prefab) as GameObject;
            Require(instance != null, "The simulator prefab could not be instantiated for dashboard tests.");
            try
            {
                TelemetryDashboardPanel dashboard =
                    instance.GetComponentInChildren<TelemetryDashboardPanel>(true);
                Require(dashboard != null, "The telemetry dashboard is missing from the prefab.");
                dashboard.UpdateBackendStatus(
                    "CONNECTED", "AUTHENTICATED", "2026-02-01 12:30:45 UTC",
                    3, 5, 2, 1, "safe diagnostic");
                Require(dashboard.DisplayedBackendStatus.Contains("CONNECTED") &&
                        dashboard.DisplayedBackendStatus.Contains("AUTHENTICATED") &&
                        dashboard.DisplayedBackendStatus.Contains("3 pending") &&
                        dashboard.DisplayedBackendStatus.Contains("safe diagnostic") &&
                        dashboard.DisplayedBackendStatus.Contains("LOCAL SIMULATED FLAGS") &&
                        dashboard.DisplayedBackendStatus.Contains("demo only"),
                    "The dashboard did not render backend upload state.");
            }
            finally
            {
                UnityEngine.Object.DestroyImmediate(instance);
            }
        }

        private static void TestLocalSmartResponseSimulation()
        {
            GameObject gameObject = new GameObject("LocalSmartResponseTest");
            LocalSmartResponseSimulator simulator =
                gameObject.AddComponent<LocalSmartResponseSimulator>();
            try
            {
                var firstCommand = new LocalResponseAlertCommand
                {
                    alertId = 42,
                    severity = "HIGH",
                    idempotencyKey = "42:farmer-1:SMS:1"
                };
                Require(simulator.OperationMode == "SIMULATED" &&
                        simulator.ApplyAlert(firstCommand) &&
                        !simulator.ApplyAlert(firstCommand) &&
                        simulator.IsActive,
                    "A repeated local alert command was not handled idempotently.");
                Require(simulator.StatusMessage.Contains("SIMULATED") &&
                        simulator.StatusMessage.Contains("No physical siren is connected"),
                    "The local response simulator did not distinguish simulated from physical operation.");

                simulator.ApplyAlert(new LocalResponseAlertCommand
                {
                    alertId = 43,
                    severity = "MODERATE",
                    idempotencyKey = "43:farmer-1:SMS:1"
                });
                Require(simulator.ResolveAlert(42) && simulator.IsActive,
                    "Resolving one alert incorrectly cleared another active local response.");
                Require(simulator.ResolveAlert(43) && !simulator.IsActive,
                    "Resolving the last active alert did not clear the simulated response.");
            }
            finally
            {
                UnityEngine.Object.DestroyImmediate(gameObject);
            }
        }

        private static TelemetryBackendIntegration CreateIntegration(
            TelemetryUploadQueue queue,
            MockTelemetryTransport transport,
            string id,
            string secret)
        {
            GameObject gameObject = new GameObject("SmartCollarTelemetryBackendTest");
            TelemetryBackendIntegration integration =
                gameObject.AddComponent<TelemetryBackendIntegration>();
            integration.Configure(
                null,
                null,
                queue,
                transport,
                "http://localhost:8080",
                id,
                secret);
            Require(integration.IsConfigured, "The mock integration configuration is invalid.");
            return integration;
        }

        private static TelemetryUploadQueue CreateQueue(string directory, string fileName)
        {
            return new TelemetryUploadQueue(Path.Combine(directory, fileName));
        }

        private static TelemetryReadingPayload CreateReading(SimulatedTelemetrySnapshot snapshot)
        {
            return TelemetryReadingPayload.FromSnapshot(
                snapshot, Guid.NewGuid().ToString("D"), DateTime.UtcNow);
        }

        private static TelemetryHttpResponse Response(
            long statusCode,
            params TelemetryReadingResultPayload[] results)
        {
            TelemetryBatchResponsePayload response = new TelemetryBatchResponsePayload
            {
                results = results
            };
            return new TelemetryHttpResponse(statusCode, JsonUtility.ToJson(response), false);
        }

        private static TelemetryReadingResultPayload Result(string eventUuid, string status, string reason)
        {
            return new TelemetryReadingResultPayload
            {
                eventUuid = eventUuid,
                status = status,
                reason = reason
            };
        }

        private static TelemetryQueueEntry GetQueuedEntry(TelemetryUploadQueue queue, string eventUuid)
        {
            return queue.FindByEventUuid(eventUuid);
        }

        private static bool HasQueueProtectionHeader(string path)
        {
            byte[] data = File.ReadAllBytes(path);
            return data.Length >= 4 &&
                   data[0] == (byte)'S' &&
                   data[1] == (byte)'C' &&
                   data[2] == (byte)'Q' &&
                   data[3] == (byte)'1';
        }

        private static void RunCoroutine(IEnumerator coroutine)
        {
            while (coroutine.MoveNext())
            {
                IEnumerator nested = coroutine.Current as IEnumerator;
                if (nested != null)
                    RunCoroutine(nested);
            }
        }

        private static void RunTest(string name, Action test)
        {
            try
            {
                test();
            }
            catch (Exception exception)
            {
                throw new InvalidOperationException(
                    "SmartCollar telemetry backend test failed: " + name + ".", exception);
            }
        }

        private static void Require(bool condition, string message)
        {
            if (!condition)
                throw new InvalidOperationException(message);
        }
    }
}
