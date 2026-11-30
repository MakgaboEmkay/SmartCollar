using System;
using UnityEngine;

namespace SmartCollar
{
    /// <summary>
    /// Identifies one illustrative electronics group in the SmartCollar explorer.
    /// </summary>
    public sealed class SelectableComponent : MonoBehaviour
    {
        [SerializeField] private string displayName;
        [SerializeField] private string category;
        [TextArea(2, 4)]
        [SerializeField] private string purpose;
        [TextArea(2, 4)]
        [SerializeField] private string monitoringContribution;

        public string DisplayName => displayName;
        public string Category => category;
        public string Purpose => purpose;
        public string MonitoringContribution => monitoringContribution;

        public void Configure(
            string componentDisplayName,
            string componentCategory,
            string componentPurpose,
            string componentMonitoringContribution)
        {
            if (string.IsNullOrWhiteSpace(componentDisplayName))
                throw new ArgumentException("A component display name is required.", nameof(componentDisplayName));
            if (string.IsNullOrWhiteSpace(componentCategory))
                throw new ArgumentException("A component category is required.", nameof(componentCategory));
            if (string.IsNullOrWhiteSpace(componentPurpose))
                throw new ArgumentException("A component purpose is required.", nameof(componentPurpose));
            if (string.IsNullOrWhiteSpace(componentMonitoringContribution))
                throw new ArgumentException(
                    "A livestock monitoring contribution is required.",
                    nameof(componentMonitoringContribution));

            displayName = componentDisplayName;
            category = componentCategory;
            purpose = componentPurpose;
            monitoringContribution = componentMonitoringContribution;
        }
    }
}
