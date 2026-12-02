using System;
using System.Collections.Generic;
using UnityEngine;

namespace SmartCollar
{
    [Serializable]
    public sealed class LocalResponseAlertCommand
    {
        public long alertId;
        public string severity;
        public string idempotencyKey;
    }

    public interface ILocalSirenActuator
    {
        bool IsActive { get; }
        bool ApplyAlert(LocalResponseAlertCommand command);
        bool ResolveAlert(long alertId);
    }

    public sealed class LocalSmartResponseSimulator : MonoBehaviour, ILocalSirenActuator
    {
        private readonly HashSet<string> _processedCommandKeys = new HashSet<string>();
        private readonly HashSet<long> _activeAlertIds = new HashSet<long>();

        public bool IsActive => _activeAlertIds.Count > 0;
        public string OperationMode => "SIMULATED";
        public string StatusMessage { get; private set; } =
            "Local siren response is simulated; no physical siren is connected.";

        public bool ApplyAlert(LocalResponseAlertCommand command)
        {
            if (command == null)
                throw new ArgumentNullException(nameof(command));
            if (command.alertId <= 0)
                throw new ArgumentOutOfRangeException(nameof(command.alertId));
            if (string.IsNullOrWhiteSpace(command.severity))
                throw new ArgumentException("Alert severity is required.", nameof(command));
            if (string.IsNullOrWhiteSpace(command.idempotencyKey))
                throw new ArgumentException("An idempotency key is required.", nameof(command));

            if (!_processedCommandKeys.Add(command.idempotencyKey))
                return false;

            _activeAlertIds.Add(command.alertId);
            StatusMessage = "SIMULATED local siren active for alert #" + command.alertId +
                            " (" + command.severity + "). No physical siren is connected.";
            return true;
        }

        public bool ResolveAlert(long alertId)
        {
            if (alertId <= 0)
                throw new ArgumentOutOfRangeException(nameof(alertId));

            if (!_activeAlertIds.Remove(alertId))
                return false;

            StatusMessage = IsActive
                ? "SIMULATED local siren remains active for another unresolved alert. No physical siren is connected."
                : "SIMULATED local siren response cleared for alert #" + alertId +
                  ". No physical siren is connected.";
            return true;
        }
    }
}
