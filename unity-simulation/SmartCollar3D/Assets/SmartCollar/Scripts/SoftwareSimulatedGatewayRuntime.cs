using System;
using System.Collections.Generic;
using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using UnityEngine;

namespace SmartCollar
{
    public interface ISimulatedGatewayResponse
    {
        bool IsActive { get; }
        bool ActivateTestOnlyEvent(string eventUuid);
        bool Acknowledge(string eventUuid);
    }

    public sealed class SimulatedGatewayLocalResponse : MonoBehaviour, ISimulatedGatewayResponse
    {
        private TelemetryUploadQueue queue;

        public bool IsActive
        {
            get
            {
                if (queue == null)
                    return false;
                foreach (TelemetryLocalEventEntry item in queue.GetLocalEventHistory())
                {
                    if (item.responseStatus == "ACTIVE")
                        return true;
                }
                return false;
            }
        }

        public string OperationMode => "SOFTWARE_SIMULATED";
        public string StatusMessage { get; private set; } =
            "Local response is software simulated; no physical siren is connected.";

        public void Configure(TelemetryUploadQueue telemetryQueue)
        {
            queue = telemetryQueue ??
                throw new ArgumentNullException(nameof(telemetryQueue));
        }

        public bool ActivateTestOnlyEvent(string eventUuid)
        {
            EnsureConfigured();
            bool activated = queue.SetLocalEventResponseStatus(eventUuid, "ACTIVE");
            if (activated)
                StatusMessage = "Test-only local response active. No physical siren is connected.";
            return activated;
        }

        public void RecoverPendingResponses()
        {
            EnsureConfigured();
            foreach (TelemetryLocalEventEntry item in queue.GetLocalEventHistory())
            {
                if (item.responseStatus == "PENDING")
                    ActivateTestOnlyEvent(item.eventUuid);
            }
        }

        public bool Acknowledge(string eventUuid)
        {
            EnsureConfigured();
            bool acknowledged = queue.SetLocalEventResponseStatus(
                eventUuid, "ACKNOWLEDGED");
            if (acknowledged)
                StatusMessage = IsActive
                    ? "Another simulated local response remains active. No physical siren is connected."
                    : "Simulated local response acknowledged. No physical siren is connected.";
            return acknowledged;
        }

        private void EnsureConfigured()
        {
            if (queue == null)
                throw new InvalidOperationException(
                    "The local response has not been connected to a durable event store.");
        }
    }

    public static class SimulatorLocalEventEvaluator
    {
        public static bool TryEvaluateTestOnly(
            bool enabled,
            SimulatedTelemetrySnapshot snapshot,
            string telemetryEventUuid,
            out string eventUuid)
        {
            eventUuid = null;
            if (!enabled ||
                snapshot == null ||
                string.IsNullOrWhiteSpace(telemetryEventUuid) ||
                (snapshot.TemperatureSeverity != TelemetrySeverity.Critical &&
                 snapshot.BatterySeverity != TelemetrySeverity.Critical &&
                 snapshot.Esp32Severity != TelemetrySeverity.Critical))
                return false;

            byte[] input = Encoding.UTF8.GetBytes(
                "SIMULATOR_TEST_ONLY:" + telemetryEventUuid);
            byte[] digest;
            using (SHA256 algorithm = SHA256.Create())
                digest = algorithm.ComputeHash(input);
            Array.Clear(input, 0, input.Length);
            byte[] uuidBytes = new byte[16];
            Array.Copy(digest, uuidBytes, uuidBytes.Length);
            Array.Clear(digest, 0, digest.Length);
            eventUuid = new Guid(uuidBytes).ToString("D");
            Array.Clear(uuidBytes, 0, uuidBytes.Length);
            return true;
        }
    }

    [DefaultExecutionOrder(-100)]
    [DisallowMultipleComponent]
    public sealed class SoftwareSimulatedGatewayRuntime : MonoBehaviour
    {
        private const int MaximumCollars = 100;
        private const string GatewayEnvironmentVariable =
            "SMARTCOLLAR_SIMULATED_GATEWAY_ID";

        [SerializeField] private TelemetryBackendIntegration[] collarConnections =
            new TelemetryBackendIntegration[0];

        public string GatewayId { get; private set; } = string.Empty;
        public int ConfiguredCollarCount => collarConnections == null
            ? 0
            : collarConnections.Length;
        public string GatewayType => "SOFTWARE_SIMULATED";

        private void Awake()
        {
            if (!Application.isPlaying)
                return;

            if (collarConnections == null || collarConnections.Length == 0)
                collarConnections = GetComponents<TelemetryBackendIntegration>();

            string gatewayId = Environment.GetEnvironmentVariable(
                GatewayEnvironmentVariable);
            if (string.IsNullOrWhiteSpace(gatewayId))
            {
                Debug.LogWarning(
                    "Software simulated gateway is not registered or configured locally.",
                    this);
                return;
            }

            try
            {
                ConfigureConnections(gatewayId, collarConnections);
            }
            catch (ArgumentException exception)
            {
                Debug.LogError(
                    "Software simulated gateway configuration is invalid: " +
                    exception.Message,
                    this);
            }
        }

        public void ConfigureConnections(
            string registeredGatewayId,
            IReadOnlyList<TelemetryBackendIntegration> connections)
        {
            if (!Guid.TryParse(registeredGatewayId, out Guid parsedGatewayId))
                throw new ArgumentException(
                    "A registered gateway UUID is required.",
                    nameof(registeredGatewayId));
            if (connections == null ||
                connections.Count < 1 ||
                connections.Count > MaximumCollars)
                throw new ArgumentOutOfRangeException(
                    nameof(connections),
                    "Configure between one and 100 simulated collar connections.");

            HashSet<TelemetryBackendIntegration> unique =
                new HashSet<TelemetryBackendIntegration>();
            for (int i = 0; i < connections.Count; i++)
            {
                TelemetryBackendIntegration connection = connections[i];
                if (connection == null || !unique.Add(connection))
                    throw new ArgumentException(
                        "Each collar connection must be assigned once and cannot be null.",
                        nameof(connections));
                connection.ConfigureSoftwareGateway(
                    parsedGatewayId.ToString("D"),
                    connections.Count == 1
                        ? string.Empty
                        : "COLLAR_" + (i + 1).ToString("D2", CultureInfo.InvariantCulture));
            }

            collarConnections = new TelemetryBackendIntegration[connections.Count];
            for (int i = 0; i < connections.Count; i++)
                collarConnections[i] = connections[i];
            GatewayId = parsedGatewayId.ToString("D");
        }
    }
}
