using UnityEngine;
using UnityEngine.UI;

namespace SmartCollar
{
    /// <summary>
    /// Provides on-screen camera instructions and a reset-view action.
    /// </summary>
    public sealed class CameraControlPanel : MonoBehaviour
    {
        [SerializeField] private RectTransform panelRect;
        [SerializeField] private Canvas rootCanvas;
        [SerializeField] private Button resetViewButton;

        public RectTransform PanelRect => panelRect;
        public Button ResetViewButton => resetViewButton;
        public bool HasRequiredReferences =>
            panelRect != null && rootCanvas != null && resetViewButton != null;

        public void Configure(RectTransform panel, Canvas canvas, Button resetButton)
        {
            panelRect = panel;
            rootCanvas = canvas;
            resetViewButton = resetButton;

            if (!HasRequiredReferences)
                throw new System.ArgumentException("The camera control panel references are incomplete.");
        }

        private void OnEnable()
        {
            if (resetViewButton == null)
            {
                Debug.LogError("CameraControlPanel: The Reset View button reference is missing.", this);
                return;
            }

            resetViewButton.onClick.AddListener(ResetCameraView);
        }

        private void OnDisable()
        {
            if (resetViewButton != null)
                resetViewButton.onClick.RemoveListener(ResetCameraView);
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

        private void ResetCameraView()
        {
            Camera mainCamera = Camera.main;
            if (mainCamera == null)
            {
                Debug.LogError("CameraControlPanel: No MainCamera was found for Reset View.", this);
                return;
            }

            SmartCollarCameraOrbitController cameraController =
                mainCamera.GetComponent<SmartCollarCameraOrbitController>();
            if (cameraController == null)
            {
                Debug.LogError("CameraControlPanel: The MainCamera has no SmartCollar orbit controller.", this);
                return;
            }

            cameraController.ResetView();
        }
    }
}
