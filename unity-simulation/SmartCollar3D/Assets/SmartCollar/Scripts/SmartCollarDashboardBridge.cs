using System;
using System.Runtime.InteropServices;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace SmartCollar
{
    [DisallowMultipleComponent]
    public sealed class SmartCollarDashboardBridge : MonoBehaviour
    {
        [Serializable]
        private sealed class DashboardMessage
        {
            public int version;
            public string type;
            public string command;
            public DashboardPayload payload;
        }

        [Serializable]
        private sealed class DashboardPayload
        {
            public string mode;
            public string action;
            public bool visible;
            public bool enabled;
            public bool paused;
            public float speed;
            public int animalId;
            public int collarId;
            public string dataOrigin;
            public DashboardTelemetry reading;
        }

        [Serializable]
        private sealed class DashboardTelemetry
        {
            public string eventUuid;
            public string measuredAt;
            public float temperatureC;
            public float activityPercent;
            public string movementState;
        }

        [Serializable]
        private sealed class DashboardEvent
        {
            public int version = 1;
            public string type;
            public string displayName;
            public string dataOrigin;
            public string message;
        }

#if (UNITY_WEBGL || UNITY_IOS) && !UNITY_EDITOR
        [DllImport("__Internal")]
        private static extern void SmartCollarPostMessage(string message);
#endif

        private static SmartCollarDashboardBridge instance;

        private ComponentExplorerController componentExplorer;
        private ComponentExplorerPanel componentPanel;
        private SmartCollarCameraOrbitController cameraController;
        private ElectronicsViewState viewState;
        private CollarTelemetrySimulation telemetrySimulation;
        private TelemetryBackendIntegration telemetryBackendIntegration;
        private bool embedded;
        private int selectedAnimalId;
        private int selectedCollarId;
        private string currentDataOrigin;

        public int SelectedAnimalId => selectedAnimalId;
        public int SelectedCollarId => selectedCollarId;
        public string CurrentDataOrigin => currentDataOrigin;

        [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
        private static void CreateBridge()
        {
            if (instance != null)
                return;

            GameObject bridgeObject = new GameObject("SmartCollarDashboardBridge");
            instance = bridgeObject.AddComponent<SmartCollarDashboardBridge>();
            DontDestroyOnLoad(bridgeObject);
            SceneManager.sceneLoaded += instance.OnSceneLoaded;
        }

        private void Awake()
        {
            if (instance != null && instance != this)
            {
                Destroy(gameObject);
                return;
            }

            instance = this;
            BindScene();
        }

        private void OnDestroy()
        {
            if (instance != this)
                return;

            SceneManager.sceneLoaded -= OnSceneLoaded;
            if (componentExplorer != null)
                componentExplorer.ComponentSelected -= HandleComponentSelected;
            instance = null;
        }

        private void OnSceneLoaded(Scene scene, LoadSceneMode mode)
        {
            BindScene();
        }

        private void BindScene()
        {
            if (componentExplorer != null)
                componentExplorer.ComponentSelected -= HandleComponentSelected;

            componentExplorer = FindAnyObjectByType<ComponentExplorerController>();
            componentPanel = FindAnyObjectByType<ComponentExplorerPanel>();
            cameraController = FindAnyObjectByType<SmartCollarCameraOrbitController>();
            viewState = FindAnyObjectByType<ElectronicsViewState>();
            telemetrySimulation = FindAnyObjectByType<CollarTelemetrySimulation>();
            telemetryBackendIntegration = FindAnyObjectByType<TelemetryBackendIntegration>();

            if (componentExplorer != null)
                componentExplorer.ComponentSelected += HandleComponentSelected;

            if (componentExplorer == null || viewState == null || cameraController == null)
            {
                Emit(new DashboardEvent
                {
                    type = "error",
                    message = "The SmartCollar simulator scene is missing required model components."
                });
                return;
            }

            Emit(new DashboardEvent { type = "ready" });
        }

        public void OnFlutterMessage(string serializedMessage)
        {
            DashboardMessage message;
            try
            {
                message = JsonUtility.FromJson<DashboardMessage>(serializedMessage);
            }
            catch (ArgumentException)
            {
                EmitError("The dashboard sent an invalid Unity message.");
                return;
            }

            if (message == null || message.version != 1 ||
                !string.Equals(message.type, "command", StringComparison.Ordinal) ||
                message.payload == null)
            {
                EmitError("The dashboard message does not match the supported protocol.");
                return;
            }

            try
            {
                ApplyCommand(message.command, message.payload);
            }
            catch (ArgumentException)
            {
                EmitError("The dashboard command contains an invalid value.");
            }
            catch (InvalidOperationException exception)
            {
                EmitError(exception.Message);
            }
        }

        private void ApplyCommand(string command, DashboardPayload payload)
        {
            switch (command)
            {
                case "initialize":
                    EnableEmbeddedMode();
                    break;
                case "viewMode":
                    SetViewMode(payload.mode);
                    break;
                case "labels":
                    RequireComponent(componentPanel, "The component labels are unavailable.")
                        .SetVisible(payload.visible);
                    break;
                case "autoRotate":
                    RequireComponent(cameraController, "The camera controller is unavailable.")
                        .SetAutoRotate(payload.enabled);
                    break;
                case "simulationPause":
                    RequireComponent(telemetrySimulation, "The simulation controller is unavailable.")
                        .SetPaused(payload.paused);
                    break;
                case "simulationSpeed":
                    RequireComponent(telemetrySimulation, "The simulation controller is unavailable.")
                        .SetPlaybackSpeed(payload.speed);
                    break;
                case "selection":
                    EnableEmbeddedMode();
                    selectedAnimalId = payload.animalId;
                    selectedCollarId = payload.collarId;
                    Emit(new DashboardEvent { type = "selectionApplied" });
                    break;
                case "telemetry":
                    ApplyTelemetry(payload);
                    break;
                case "camera":
                    ApplyCameraCommand(payload.action);
                    break;
                default:
                    EmitError("The requested Unity dashboard command is not supported.");
                    break;
            }
        }

        private void EnableEmbeddedMode()
        {
            if (embedded)
                return;

            embedded = true;
            if (cameraController != null)
                cameraController.SetAutoRotate(true);
            if (telemetryBackendIntegration != null)
                telemetryBackendIntegration.enabled = false;
            if (cameraController != null && cameraController.TelemetryDashboard != null)
                cameraController.TelemetryDashboard.gameObject.SetActive(false);
            if (cameraController != null && cameraController.CameraControls != null)
                cameraController.CameraControls.gameObject.SetActive(false);
        }

        private void SetViewMode(string mode)
        {
            ElectronicsViewMode viewMode;
            switch (mode)
            {
                case "solid":
                    viewMode = ElectronicsViewMode.Solid;
                    break;
                case "transparent":
                    viewMode = ElectronicsViewMode.Transparent;
                    break;
                case "exploded":
                    viewMode = ElectronicsViewMode.Exploded;
                    break;
                default:
                    throw new ArgumentException("The selected model view is not supported.");
            }

            if (!RequireComponent(viewState, "The model view controller is unavailable.")
                    .SetViewMode(viewMode))
                throw new InvalidOperationException("The selected model view could not be applied.");
        }

        private void ApplyTelemetry(DashboardPayload payload)
        {
            if (payload.reading == null ||
                (payload.dataOrigin != "PHYSICAL" && payload.dataOrigin != "SIMULATED"))
            {
                throw new ArgumentException("The telemetry source or reading is invalid.");
            }

            EnableEmbeddedMode();
            selectedAnimalId = payload.animalId;
            selectedCollarId = payload.collarId;
            currentDataOrigin = payload.dataOrigin;
            Emit(new DashboardEvent
            {
                type = "telemetryApplied",
                dataOrigin = currentDataOrigin
            });
        }

        private void ApplyCameraCommand(string action)
        {
            SmartCollarCameraOrbitController controller =
                RequireComponent(cameraController, "The camera controller is unavailable.");
            switch (action)
            {
                case "zoomIn":
                    controller.ZoomBy(80f);
                    break;
                case "zoomOut":
                    controller.ZoomBy(-80f);
                    break;
                case "reset":
                    controller.ResetView();
                    break;
                default:
                    throw new ArgumentException("The requested camera action is not supported.");
            }
        }

        private void HandleComponentSelected(SelectableComponent component)
        {
            Emit(new DashboardEvent
            {
                type = "componentSelected",
                displayName = component.DisplayName
            });
        }

        private static T RequireComponent<T>(T component, string message)
            where T : UnityEngine.Object
        {
            if (component == null)
                throw new InvalidOperationException(message);
            return component;
        }

        private static void EmitError(string message)
        {
            Emit(new DashboardEvent { type = "error", message = message });
        }

        private static void Emit(DashboardEvent dashboardEvent)
        {
            string message = JsonUtility.ToJson(dashboardEvent);
#if UNITY_WEBGL && !UNITY_EDITOR
            SmartCollarPostMessage(message);
#elif UNITY_ANDROID && !UNITY_EDITOR
            try
            {
                using (AndroidJavaClass unityPlayer =
                       new AndroidJavaClass("com.unity3d.player.UnityPlayer"))
                using (AndroidJavaObject activity =
                       unityPlayer.GetStatic<AndroidJavaObject>("currentActivity"))
                {
                    activity.Call("onSmartCollarUnityMessage", message);
                }
            }
            catch (AndroidJavaException exception)
            {
                Debug.LogError("SmartCollar dashboard event could not reach the Android host: " +
                               exception.Message);
            }
#elif UNITY_IOS && !UNITY_EDITOR
            SmartCollarPostMessage(message);
#endif
        }
    }
}
