using System;
using UnityEngine;
using UnityEngine.InputSystem;

namespace SmartCollar
{
    /// <summary>
    /// Selects internal components from scene clicks and controls their visual highlight.
    /// </summary>
    public sealed class ComponentExplorerController : MonoBehaviour
    {
        private static readonly int BaseColorId = Shader.PropertyToID("_BaseColor");
        private static readonly int ColorId = Shader.PropertyToID("_Color");
        private static readonly Color HighlightColor = new Color(0.28f, 0.96f, 0.72f, 1f);
        private const float HighlightBlend = 0.68f;

        [SerializeField] private ComponentExplorerPanel informationPanel;
        [SerializeField] private Camera selectionCamera;
        [SerializeField] private CameraControlPanel cameraControlPanel;
        [SerializeField] private TelemetryDashboardPanel telemetryDashboard;

        private SelectableComponent selectedComponent;
        private Renderer[] highlightedRenderers = Array.Empty<Renderer>();
        private MaterialPropertyBlock[] originalPropertyBlocks = Array.Empty<MaterialPropertyBlock>();
        private bool pointerDown;
        private bool pointerDownOnUi;
        private Vector2 pointerDownPosition;

        private const float ClickMovementThreshold = 5f;

        public SelectableComponent SelectedComponent => selectedComponent;
        public ComponentExplorerPanel InformationPanel => informationPanel;
        public CameraControlPanel CameraControls => cameraControlPanel;
        public TelemetryDashboardPanel TelemetryDashboard => telemetryDashboard;

        public void Configure(
            ComponentExplorerPanel panel,
            Camera camera,
            CameraControlPanel controls,
            TelemetryDashboardPanel dashboard)
        {
            if (panel == null)
                throw new ArgumentNullException(nameof(panel));
            if (controls == null)
                throw new ArgumentNullException(nameof(controls));
            if (dashboard == null)
                throw new ArgumentNullException(nameof(dashboard));

            informationPanel = panel;
            selectionCamera = camera;
            cameraControlPanel = controls;
            telemetryDashboard = dashboard;
        }

        private void Awake()
        {
            if (informationPanel == null)
                informationPanel = GetComponentInChildren<ComponentExplorerPanel>(true);

            if (cameraControlPanel == null)
                cameraControlPanel = GetComponentInChildren<CameraControlPanel>(true);
            if (telemetryDashboard == null)
                telemetryDashboard = GetComponentInChildren<TelemetryDashboardPanel>(true);

            if (informationPanel == null)
                Debug.LogError("ComponentExplorerController: The information panel reference is missing.", this);
            if (cameraControlPanel == null)
                Debug.LogError("ComponentExplorerController: The camera controls reference is missing.", this);
            if (telemetryDashboard == null)
                Debug.LogError("ComponentExplorerController: The telemetry dashboard reference is missing.", this);
        }

        private void Update()
        {
            Mouse mouse = Mouse.current;
            if (mouse == null)
                return;

            ProcessPointerButtonFrame(
                mouse.leftButton.wasPressedThisFrame,
                mouse.leftButton.wasReleasedThisFrame,
                mouse.position.ReadValue(),
                mouse.delta.ReadValue());
        }

        /// <summary>
        /// Handles click transitions even when press and release arrive in the same input frame.
        /// </summary>
        public bool ProcessPointerButtonFrame(
            bool pressedThisFrame,
            bool releasedThisFrame,
            Vector2 screenPosition,
            Vector2 pointerDelta)
        {
            if (pressedThisFrame)
            {
                // Reconstruct the press location when a short click begins and ends in one frame.
                pointerDownPosition = releasedThisFrame
                    ? screenPosition - pointerDelta
                    : screenPosition;
                pointerDownOnUi = IsPointerOverUi(pointerDownPosition);
                pointerDown = true;
            }

            if (!releasedThisFrame || !pointerDown)
                return false;

            bool movedBeyondClick = (screenPosition - pointerDownPosition).sqrMagnitude >=
                                    ClickMovementThreshold * ClickMovementThreshold;
            bool shouldIgnoreClick = pointerDownOnUi || movedBeyondClick || IsPointerOverUi(screenPosition);
            pointerDown = false;
            pointerDownOnUi = false;

            if (shouldIgnoreClick)
                return false;

            if (selectionCamera == null)
                selectionCamera = Camera.main;
            if (selectionCamera == null)
            {
                Debug.LogError("ComponentExplorerController: No selection camera or MainCamera was found.", this);
                return false;
            }

            return SelectFromRay(selectionCamera.ScreenPointToRay(screenPosition));
        }

        private bool IsPointerOverUi(Vector2 screenPosition)
        {
            return (informationPanel != null && informationPanel.ContainsScreenPoint(screenPosition)) ||
                   (cameraControlPanel != null && cameraControlPanel.ContainsScreenPoint(screenPosition)) ||
                   (telemetryDashboard != null && telemetryDashboard.ContainsScreenPoint(screenPosition));
        }

        public bool SelectFromRay(Ray ray)
        {
            Physics.SyncTransforms();
            RaycastHit[] hits = Physics.RaycastAll(ray, Mathf.Infinity, Physics.DefaultRaycastLayers);
            SelectableComponent nearestComponent = null;
            float nearestDistance = float.PositiveInfinity;

            for (int i = 0; i < hits.Length; i++)
            {
                SelectableComponent candidate = hits[i].collider != null
                    ? hits[i].collider.GetComponentInParent<SelectableComponent>()
                    : null;
                if (candidate == null || hits[i].distance >= nearestDistance)
                    continue;

                nearestComponent = candidate;
                nearestDistance = hits[i].distance;
            }

            if (nearestComponent == null)
            {
                ClearSelection();
                return false;
            }

            SelectComponent(nearestComponent);
            return true;
        }

        public void SelectComponent(SelectableComponent component)
        {
            if (component == null)
                throw new ArgumentNullException(nameof(component));

            RestoreHighlight();
            selectedComponent = component;
            ApplyHighlight(component);

            if (informationPanel == null)
            {
                Debug.LogError("ComponentExplorerController: Cannot display the selected component without a panel.", this);
                return;
            }

            informationPanel.ShowComponent(component);
        }

        public void ClearSelection()
        {
            RestoreHighlight();
            selectedComponent = null;
            if (informationPanel != null)
                informationPanel.ClearSelection();
        }

        private void ApplyHighlight(SelectableComponent component)
        {
            highlightedRenderers = component.GetComponentsInChildren<Renderer>(true);
            originalPropertyBlocks = new MaterialPropertyBlock[highlightedRenderers.Length];

            for (int i = 0; i < highlightedRenderers.Length; i++)
            {
                Renderer targetRenderer = highlightedRenderers[i];
                MaterialPropertyBlock originalBlock = new MaterialPropertyBlock();
                targetRenderer.GetPropertyBlock(originalBlock);
                originalPropertyBlocks[i] = originalBlock;

                MaterialPropertyBlock highlightedBlock = new MaterialPropertyBlock();
                targetRenderer.GetPropertyBlock(highlightedBlock);
                Material material = targetRenderer.sharedMaterial;
                if (material == null)
                    continue;

                int colorProperty = material.HasProperty(BaseColorId) ? BaseColorId : ColorId;
                if (!material.HasProperty(colorProperty))
                    continue;

                Color baseColor = material.GetColor(colorProperty);
                highlightedBlock.SetColor(
                    colorProperty,
                    Color.Lerp(baseColor, HighlightColor, HighlightBlend));
                targetRenderer.SetPropertyBlock(highlightedBlock);
            }
        }

        private void RestoreHighlight()
        {
            for (int i = 0; i < highlightedRenderers.Length; i++)
            {
                if (highlightedRenderers[i] != null && originalPropertyBlocks[i] != null)
                    highlightedRenderers[i].SetPropertyBlock(originalPropertyBlocks[i]);
            }

            highlightedRenderers = Array.Empty<Renderer>();
            originalPropertyBlocks = Array.Empty<MaterialPropertyBlock>();
        }
    }
}
