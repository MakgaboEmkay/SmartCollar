using UnityEngine;
using UnityEngine.UI;

namespace SmartCollar
{
    /// <summary>
    /// Presents simulated component information in the on-screen explorer panel.
    /// </summary>
    public sealed class ComponentExplorerPanel : MonoBehaviour
    {
        [SerializeField] private RectTransform panelRect;
        [SerializeField] private Canvas rootCanvas;
        [SerializeField] private Text componentNameText;
        [SerializeField] private Text categoryText;
        [SerializeField] private Text purposeText;
        [SerializeField] private Text monitoringContributionText;
        [SerializeField] private Text statusText;

        public string DisplayedComponentName => componentNameText != null ? componentNameText.text : string.Empty;
        public string DisplayedCategory => categoryText != null ? categoryText.text : string.Empty;
        public string DisplayedPurpose => purposeText != null ? purposeText.text : string.Empty;
        public string DisplayedMonitoringContribution =>
            monitoringContributionText != null ? monitoringContributionText.text : string.Empty;
        public string DisplayedStatus => statusText != null ? statusText.text : string.Empty;
        public Canvas RootCanvas => rootCanvas;
        public RectTransform PanelRect => panelRect;
        public bool HasRequiredLabels =>
            componentNameText != null &&
            categoryText != null &&
            purposeText != null &&
            monitoringContributionText != null &&
            statusText != null;
        public bool IsVisible =>
            isActiveAndEnabled &&
            panelRect != null &&
            panelRect.gameObject.activeInHierarchy &&
            panelRect.rect.width > 0f &&
            panelRect.rect.height > 0f &&
            rootCanvas != null &&
            rootCanvas.isActiveAndEnabled &&
            componentNameText != null &&
            componentNameText.isActiveAndEnabled &&
            categoryText != null &&
            categoryText.isActiveAndEnabled &&
            purposeText != null &&
            purposeText.isActiveAndEnabled &&
            monitoringContributionText != null &&
            monitoringContributionText.isActiveAndEnabled &&
            statusText != null &&
            statusText.isActiveAndEnabled;

        public void Configure(
            RectTransform panel,
            Canvas canvas,
            Text componentName,
            Text category,
            Text purpose,
            Text monitoringContribution,
            Text status)
        {
            panelRect = panel;
            rootCanvas = canvas;
            componentNameText = componentName;
            categoryText = category;
            purposeText = purpose;
            monitoringContributionText = monitoringContribution;
            statusText = status;

            if (!HasRequiredLabels || panelRect == null || rootCanvas == null)
                throw new System.ArgumentException("The component explorer panel references are incomplete.");

            ClearSelection();
        }

        public void ShowComponent(SelectableComponent component)
        {
            if (component == null)
                throw new System.ArgumentNullException(nameof(component));
            if (!HasRequiredLabels)
                throw new System.InvalidOperationException("The component explorer panel is not configured.");

            componentNameText.text = component.DisplayName;
            categoryText.text = component.Category;
            purposeText.text = component.Purpose;
            monitoringContributionText.text = component.MonitoringContribution;
            statusText.text = "SIMULATED HARDWARE PROTOTYPE  |  NO LIVE SENSOR DATA";
        }

        public void ClearSelection()
        {
            if (!HasRequiredLabels)
                return;

            componentNameText.text = "Select a component";
            categoryText.text = "INTERACTIVE COMPONENT EXPLORER";
            purposeText.text = "Click an internal electronics component to learn what it is designed to do.";
            monitoringContributionText.text =
                "Explore the simulated sensor, processing, power and communication modules. This prototype does not produce live livestock readings.";
            statusText.text = "SIMULATED HARDWARE PROTOTYPE  |  NO LIVE SENSOR DATA";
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
    }
}
