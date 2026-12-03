using System;
using System.Collections.Generic;
using System.Globalization;
using System.Text;
using UnityEngine;

namespace SmartCollar
{
    [Serializable]
    public sealed class TelemetryReadingPayload
    {
        public string eventUuid;
        public string measuredAt;
        public bool hasGpsFix;
        public float gpsLatitude;
        public float gpsLongitude;
        public string gpsFixStatus;
        public float activityPercent;
        public string movementState;
        public float temperatureC;
        public float batteryPercent;
        public string batteryCondition;
        public string loraCommunicationStatus;
        public int loraRssiDbm;
        public string esp32Status;
        public int schemaVersion;

        public static TelemetryReadingPayload FromSnapshot(
            SimulatedTelemetrySnapshot snapshot,
            string eventUuid,
            DateTime measuredAtUtc)
        {
            if (snapshot == null)
                throw new ArgumentNullException(nameof(snapshot));
            if (string.IsNullOrWhiteSpace(eventUuid))
                throw new ArgumentException("A stable event UUID is required.", nameof(eventUuid));
            if (!IsFinite(snapshot.LatitudeDegrees) ||
                !IsFinite(snapshot.LongitudeDegrees) ||
                !IsFinite(snapshot.ActivityPercent) ||
                !IsFinite(snapshot.TemperatureCelsius) ||
                !IsFinite(snapshot.BatteryPercent) ||
                !IsFinite(snapshot.LoRaSignalPercent))
                throw new ArgumentException("Telemetry values must be finite.", nameof(snapshot));
            if (snapshot.LatitudeDegrees < -90f || snapshot.LatitudeDegrees > 90f ||
                snapshot.LongitudeDegrees < -180f || snapshot.LongitudeDegrees > 180f ||
                snapshot.ActivityPercent < 0f || snapshot.ActivityPercent > 100f ||
                snapshot.TemperatureCelsius < -40f || snapshot.TemperatureCelsius > 80f ||
                snapshot.BatteryPercent < 0f || snapshot.BatteryPercent > 100f ||
                snapshot.LoRaSignalPercent < 0f || snapshot.LoRaSignalPercent > 100f)
                throw new ArgumentException("Telemetry values are outside supported ranges.", nameof(snapshot));

            return new TelemetryReadingPayload
            {
                eventUuid = eventUuid,
                measuredAt = measuredAtUtc.ToUniversalTime().ToString(
                    "yyyy-MM-dd'T'HH:mm:ss.fff'Z'", CultureInfo.InvariantCulture),
                hasGpsFix = snapshot.HasGpsFix,
                gpsLatitude = snapshot.LatitudeDegrees,
                gpsLongitude = snapshot.LongitudeDegrees,
                gpsFixStatus = snapshot.HasGpsFix ? "FIX_3D" : "NO_FIX",
                activityPercent = snapshot.ActivityPercent,
                movementState = ToMovementState(snapshot.MovementState),
                temperatureC = snapshot.TemperatureCelsius,
                batteryPercent = snapshot.BatteryPercent,
                batteryCondition = ToBatteryCondition(snapshot.BatterySeverity),
                loraCommunicationStatus = ToLoRaStatus(snapshot.LoRaSeverity),
                loraRssiDbm = Mathf.RoundToInt(-120f + Mathf.Clamp(snapshot.LoRaSignalPercent, 0f, 100f) * 0.9f),
                esp32Status = snapshot.Esp32Operational ? "OK" : "OFFLINE",
                schemaVersion = 1
            };
        }

        public string ToJson()
        {
            List<string> fields = new List<string>
            {
                StringProperty("eventUuid", eventUuid),
                StringProperty("measuredAt", measuredAt)
            };

            if (hasGpsFix)
            {
                fields.Add(NumberProperty("gpsLatitude", gpsLatitude, 6));
                fields.Add(NumberProperty("gpsLongitude", gpsLongitude, 6));
            }

            fields.Add(StringProperty("gpsFixStatus", gpsFixStatus));
            fields.Add(NumberProperty("activityPercent", activityPercent, 2));
            fields.Add(StringProperty("movementState", movementState));
            fields.Add(NumberProperty("temperatureC", temperatureC, 2));
            fields.Add(NumberProperty("batteryPercent", batteryPercent, 2));
            fields.Add(StringProperty("batteryCondition", batteryCondition));
            fields.Add(StringProperty("loraCommunicationStatus", loraCommunicationStatus));
            fields.Add("\"loraRssiDbm\":" + loraRssiDbm.ToString(CultureInfo.InvariantCulture));
            fields.Add(StringProperty("esp32Status", esp32Status));
            fields.Add("\"schemaVersion\":" + schemaVersion.ToString(CultureInfo.InvariantCulture));
            return "{" + string.Join(",", fields) + "}";
        }

        private static string StringProperty(string name, string value)
        {
            return Quote(name) + ":" + Quote(value ?? string.Empty);
        }

        private static string NumberProperty(string name, float value, int decimals)
        {
            return Quote(name) + ":" + value.ToString("F" + decimals, CultureInfo.InvariantCulture);
        }

        private static string Quote(string value)
        {
            StringBuilder result = new StringBuilder(value.Length + 2);
            result.Append('"');
            for (int i = 0; i < value.Length; i++)
            {
                char character = value[i];
                switch (character)
                {
                    case '"':
                        result.Append("\\\"");
                        break;
                    case '\\':
                        result.Append("\\\\");
                        break;
                    case '\b':
                        result.Append("\\b");
                        break;
                    case '\f':
                        result.Append("\\f");
                        break;
                    case '\n':
                        result.Append("\\n");
                        break;
                    case '\r':
                        result.Append("\\r");
                        break;
                    case '\t':
                        result.Append("\\t");
                        break;
                    default:
                        if (character < 0x20)
                            result.Append("\\u").Append(((int)character).ToString("x4", CultureInfo.InvariantCulture));
                        else
                            result.Append(character);
                        break;
                }
            }
            result.Append('"');
            return result.ToString();
        }

        private static string ToMovementState(string movementState)
        {
            if (string.Equals(movementState, "Resting", StringComparison.OrdinalIgnoreCase))
                return "RESTING";
            if (string.Equals(movementState, "Walking", StringComparison.OrdinalIgnoreCase))
                return "WALKING";
            if (string.Equals(movementState, "Active", StringComparison.OrdinalIgnoreCase))
                return "ACTIVE";
            return "UNKNOWN";
        }

        private static string ToBatteryCondition(TelemetrySeverity severity)
        {
            switch (severity)
            {
                case TelemetrySeverity.Warning:
                    return "LOW";
                case TelemetrySeverity.Critical:
                    return "CRITICAL";
                default:
                    return "NORMAL";
            }
        }

        private static string ToLoRaStatus(TelemetrySeverity severity)
        {
            switch (severity)
            {
                case TelemetrySeverity.Warning:
                    return "DEGRADED";
                case TelemetrySeverity.Critical:
                    return "DISCONNECTED";
                default:
                    return "CONNECTED";
            }
        }

        private static bool IsFinite(float value)
        {
            return !float.IsNaN(value) && !float.IsInfinity(value);
        }
    }

    [Serializable]
    public sealed class TelemetryQueueEntry
    {
        public string eventUuid;
        public string readingJson;
        public string rejectionReason;
    }

    [Serializable]
    public sealed class TelemetryLocalEventEntry
    {
        public string eventUuid;
        public string occurredAtUtc;
        public string eventType;
        public string backendSyncStatus;
        public string responseStatus;
    }

    [Serializable]
    public sealed class TelemetryQueueFile
    {
        public List<TelemetryQueueEntry> readings = new List<TelemetryQueueEntry>();
        public List<TelemetryLocalEventEntry> localEvents = new List<TelemetryLocalEventEntry>();
        public List<string> appliedRetryCommandIds = new List<string>();
        public string lastSuccessfulSyncAtUtc;
        public long revision;
        public int synchronizationFailureCount;
    }

    [Serializable]
    public sealed class TelemetryBatchResponsePayload
    {
        public int acceptedCount;
        public int duplicateCount;
        public int rejectedCount;
        public TelemetryReadingResultPayload[] results;
    }

    [Serializable]
    public sealed class TelemetryReadingResultPayload
    {
        public string eventUuid;
        public string status;
        public string reason;
        public long readingId;
        public string receivedAt;
    }

    [Serializable]
    public sealed class SimulatorRejectedReadingReportPayload
    {
        public string eventUuid;
        public string reasonCode;
    }

    [Serializable]
    public sealed class SimulatorRetryCommandPayload
    {
        public string commandId;
        public string eventUuid;
        public string status;
        public string requestedAt;
    }

    [Serializable]
    public sealed class SimulatorGatewayHealthResponsePayload
    {
        public SimulatorRetryCommandPayload[] pendingRetryCommands;
    }

    [Serializable]
    public sealed class SimulatorHealthRequestPayload
    {
        public int queuedTelemetryCount;
        public int rejectedTelemetryCount;
        public string oldestPendingAt;
        public string lastSuccessfulSyncAt;
        public string gatewayId;
        public int localEventCount;
        public int synchronizationFailureCount;
        public SimulatorRejectedReadingReportPayload[] rejectedReadings;
        public bool rejectedReadingsComplete;
        public string[] appliedRetryCommandIds;
    }

    [Serializable]
    public sealed class SimulatorLocalEventBatchPayload
    {
        public string gatewayId;
        public SimulatorLocalEventPayload[] events;
    }

    [Serializable]
    public sealed class SimulatorLocalEventPayload
    {
        public string eventUuid;
        public string occurredAt;
        public string eventType;
    }

    [Serializable]
    public sealed class SimulatorLocalEventBatchResponsePayload
    {
        public SimulatorLocalEventResultPayload[] results;
    }

    [Serializable]
    public sealed class SimulatorLocalEventResultPayload
    {
        public string eventUuid;
        public string status;
    }

    public sealed class TelemetryHttpResponse
    {
        public long StatusCode { get; private set; }
        public string Body { get; private set; }
        public bool HasNetworkError { get; private set; }

        public TelemetryHttpResponse(long statusCode, string body, bool hasNetworkError)
        {
            StatusCode = statusCode;
            Body = body ?? string.Empty;
            HasNetworkError = hasNetworkError;
        }
    }

    public sealed class TelemetryUploadSummary
    {
        public int AcceptedCount { get; private set; }
        public int DuplicateCount { get; private set; }
        public int RejectedCount { get; private set; }
        public string FirstRejectionReason { get; private set; }

        public TelemetryUploadSummary(
            int acceptedCount, int duplicateCount, int rejectedCount, string firstRejectionReason)
        {
            AcceptedCount = acceptedCount;
            DuplicateCount = duplicateCount;
            RejectedCount = rejectedCount;
            FirstRejectionReason = firstRejectionReason;
        }
    }
}
