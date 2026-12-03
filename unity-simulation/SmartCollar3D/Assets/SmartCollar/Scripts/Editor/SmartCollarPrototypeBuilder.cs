using System;
using System.Globalization;
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.InputSystem.UI;
using UnityEngine.Rendering.Universal;
using UnityEngine.SceneManagement;
using UnityEngine.UI;

namespace SmartCollar.Editor
{
    /// <summary>
    /// Builds the SmartCollar prototype and its interactive simulator views.
    /// </summary>
    public static class SmartCollarPrototypeBuilder
    {
        private const string ScenePath = "Assets/SmartCollar/Scenes/SmartCollarSimulator.unity";
        private const string PrefabPath = "Assets/SmartCollar/Prefabs/SmartCollarPrototype.prefab";
        private const string RootName = "SmartCollarPrototype";
        private const string StaleUrpCameraDataGuid = "a79441f8fcbe3a48d9e3c14f7d04c5f1";

        private const string MaterialDirectory = "Assets/SmartCollar/Materials";
        private const string NeckMaterialPath = MaterialDirectory + "/LivestockNeck.mat";
        private const string StrapMaterialPath = MaterialDirectory + "/CollarRubber.mat";
        private const string PolymerMaterialPath = MaterialDirectory + "/ElectronicsPolymer.mat";
        private const string MetalMaterialPath = MaterialDirectory + "/MountingMetal.mat";
        private const string AntennaMaterialPath = MaterialDirectory + "/AntennaPolymer.mat";
        private const string CircuitBoardMaterialPath = MaterialDirectory + "/CircuitBoard.mat";
        private const string ComponentMaterialPath = MaterialDirectory + "/ComponentPackage.mat";
        private const string BatteryMaterialPath = MaterialDirectory + "/BatteryCasing.mat";
        private const string ConnectorMaterialPath = MaterialDirectory + "/ElectricalConnector.mat";
        private const string RedWireMaterialPath = MaterialDirectory + "/WireRed.mat";
        private const string BlackWireMaterialPath = MaterialDirectory + "/WireBlack.mat";

        private sealed class ExplorerUiElements
        {
            public ComponentExplorerPanel InformationPanel;
            public CameraControlPanel CameraControls;
            public TelemetryDashboardPanel TelemetryDashboard;
        }

        [MenuItem("SmartCollar/Build Exterior Prototype")]
        public static void BuildExteriorPrototype()
        {
            Scene activeScene = SceneManager.GetActiveScene();
            if (!activeScene.IsValid())
            {
                EditorUtility.DisplayDialog(
                    "SmartCollar Prototype",
                    "Open the SmartCollarSimulator scene before building the prototype.",
                    "OK");
                return;
            }

            if (activeScene.path != ScenePath)
            {
                EditorUtility.DisplayDialog(
                    "SmartCollar Prototype",
                    "The active scene must be Assets/SmartCollar/Scenes/SmartCollarSimulator.unity.",
                    "OK");
                return;
            }

            BuildExteriorPrototypeCore(activeScene);
        }

        /// <summary>
        /// Batch entry point used to validate and generate the scene outside the interactive menu.
        /// </summary>
        public static void BuildExteriorPrototypeInBatchMode()
        {
            Scene activeScene = EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
            if (!activeScene.IsValid() || activeScene.path != ScenePath)
            {
                Debug.LogError("SmartCollarPrototypeBuilder: Could not open " + ScenePath);
                return;
            }

            BuildExteriorPrototypeCore(activeScene);
            ValidateElectronicsPrototypeInBatchMode();
            SmartCollarTelemetryBackendTests.RunAllInBatchMode();
        }

        /// <summary>
        /// Batch validation for the saved prefab, scene instance, and reversible view operations.
        /// </summary>
        public static void ValidateElectronicsPrototypeInBatchMode()
        {
            GameObject prefab = AssetDatabase.LoadAssetAtPath<GameObject>(PrefabPath);
            Require(prefab != null, "The SmartCollar prototype prefab could not be loaded.");

            Scene scene = EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
            GameObject sceneRoot = FindUniquePrototypeRoot(scene);
            Require(
                PrefabUtility.GetPrefabAssetPathOfNearestInstanceRoot(sceneRoot) == PrefabPath,
                "The simulator scene is not using the saved SmartCollar prototype prefab.");
            ValidateNoMissingScripts(sceneRoot);
            ValidateCameraControls(scene, sceneRoot);

            GameObject instance = PrefabUtility.InstantiatePrefab(prefab) as GameObject;
            Require(instance != null, "The prototype prefab could not be instantiated for validation.");

            try
            {
                ValidateNoMissingScripts(instance);
                Transform internals = instance.transform.Find(
                    "Exterior/ElectronicEnclosure/ElectronicsInternals");
                Require(internals != null, "ElectronicsInternals is missing from the prototype prefab.");

                string[] requiredParts =
                {
                    "MainCircuitBoard",
                    "ESP32MicrocontrollerBoard",
                    "GPS_GNSS_Module",
                    "LoRaCommunicationModule",
                    "AccelerometerGyroscopeModule",
                    "TemperatureSensor",
                    "RechargeableBattery",
                    "AntennaConnector",
                    "ElectricalConnectors",
                    "SimpleWiring"
                };
                for (int i = 0; i < requiredParts.Length; i++)
                    Require(internals.Find(requiredParts[i]) != null, requiredParts[i] + " is missing.");

                string[] requiredSelectableParts =
                {
                    "MainCircuitBoard",
                    "ESP32MicrocontrollerBoard",
                    "GPS_GNSS_Module",
                    "LoRaCommunicationModule",
                    "AccelerometerGyroscopeModule",
                    "TemperatureSensor",
                    "RechargeableBattery",
                    "AntennaConnector",
                    "ElectricalConnectors"
                };
                ElectronicsViewState state = internals.GetComponent<ElectronicsViewState>();
                Require(state != null, "ElectronicsViewState is missing from ElectronicsInternals.");

                SelectableComponent[] selectableComponents =
                    internals.GetComponentsInChildren<SelectableComponent>(true);
                Require(selectableComponents.Length == requiredSelectableParts.Length,
                    "Expected nine selectable electronics components.");
                for (int i = 0; i < requiredSelectableParts.Length; i++)
                {
                    Transform selectableRoot = internals.Find(requiredSelectableParts[i]);
                    Require(selectableRoot != null &&
                            selectableRoot.GetComponent<SelectableComponent>() != null,
                        requiredSelectableParts[i] + " is missing its SelectableComponent reference.");
                }

                for (int i = 0; i < selectableComponents.Length; i++)
                {
                    SelectableComponent component = selectableComponents[i];
                    Require(component != null, "A selectable component script is missing.");
                    Require(!string.IsNullOrWhiteSpace(component.DisplayName) &&
                            !string.IsNullOrWhiteSpace(component.Category) &&
                            !string.IsNullOrWhiteSpace(component.Purpose) &&
                            !string.IsNullOrWhiteSpace(component.MonitoringContribution),
                        component.name + " has incomplete explorer information.");

                    BoxCollider collider = component.GetComponent<BoxCollider>();
                    Require(collider != null && collider.enabled && !collider.isTrigger,
                        component.name + " does not have an enabled selection collider.");
                    Require(collider.size.x >= 0.09f &&
                            collider.size.y >= 0.05f &&
                            collider.size.z >= 0.09f,
                        component.name + " has a collider too small for reliable selection.");
                }

                ComponentExplorerController controller = instance.GetComponent<ComponentExplorerController>();
                ComponentExplorerPanel panel = instance.GetComponentInChildren<ComponentExplorerPanel>(true);
                Require(controller != null && panel != null,
                    "The component explorer controller or information panel is missing.");
                Require(controller.InformationPanel == panel &&
                        controller.CameraControls != null &&
                        controller.CameraControls.HasRequiredReferences,
                    "The component explorer has incomplete panel or camera-control references.");
                Require(panel.HasRequiredLabels && panel.IsVisible,
                    "The component explorer information panel is not enabled and visible.");
                Require(panel.RootCanvas != null &&
                        panel.RootCanvas.renderMode == RenderMode.ScreenSpaceOverlay &&
                        panel.RootCanvas.GetComponent<GraphicRaycaster>() != null &&
                        panel.RootCanvas.GetComponent<GraphicRaycaster>().enabled,
                    "The component explorer panel has no active screen-space UI canvas or raycaster.");
                Require(panel.DisplayedStatus.Contains("SIMULATED HARDWARE PROTOTYPE") &&
                        panel.DisplayedStatus.Contains("NO LIVE SENSOR DATA"),
                    "The information panel does not display its simulated-hardware disclaimer.");

                ValidateTelemetryDashboard(instance);

                GameObject[] sceneRootObjects = scene.GetRootGameObjects();
                for (int i = 0; i < sceneRootObjects.Length; i++)
                {
                    Transform[] sceneTransforms = sceneRootObjects[i].GetComponentsInChildren<Transform>(true);
                    for (int j = 0; j < sceneTransforms.Length; j++)
                        sceneTransforms[j].gameObject.layer = 2;
                }
                Transform[] instanceTransforms = instance.GetComponentsInChildren<Transform>(true);
                for (int i = 0; i < instanceTransforms.Length; i++)
                    instanceTransforms[i].gameObject.layer = 0;

                Transform[] children = new Transform[internals.childCount];
                Vector3[] originalPositions = new Vector3[internals.childCount];
                for (int i = 0; i < internals.childCount; i++)
                {
                    children[i] = internals.GetChild(i);
                    originalPositions[i] = children[i].localPosition;
                }

                Require(state.ToggleExplodedView() && state.IsExploded,
                    "Exploded view did not enable.");
                Require(state.ToggleExplodedView() && !state.IsExploded,
                    "Exploded view did not disable.");
                for (int i = 0; i < children.Length; i++)
                    Require(children[i].localPosition.Equals(originalPositions[i]),
                        children[i].name + " did not return to its exact original position.");

                Transform shell = internals.parent.Find("EnclosureShell");
                Transform lid = internals.parent.Find("EnclosureLid");
                Require(shell != null && lid != null, "The enclosure shell or separate lid is missing.");
                int shellChildCount = shell.GetComponentsInChildren<Transform>(true).Length;
                int lidChildCount = lid.GetComponentsInChildren<Transform>(true).Length;
                Require(state.ToggleEnclosureCutaway(), "Enclosure cutaway did not toggle.");
                Require(!shell.gameObject.activeSelf && !lid.gameObject.activeSelf,
                    "The cutaway did not hide both enclosure pieces.");
                Require(internals.gameObject.activeSelf, "The cutaway hid ElectronicsInternals.");
                Require(shell.GetComponentsInChildren<Transform>(true).Length == shellChildCount &&
                        lid.GetComponentsInChildren<Transform>(true).Length == lidChildCount,
                    "The cutaway changed the enclosure hierarchy.");
                Require(state.ToggleEnclosureCutaway(), "Enclosure cutaway did not restore.");
                Require(shell.gameObject.activeSelf && lid.gameObject.activeSelf,
                    "The cutaway did not restore the enclosure pieces.");

                Require(state.ToggleEnclosureCutaway(), "Enclosure cutaway did not reopen.");
                Camera selectionCamera = FindMainCamera(scene);
                ValidateComponentPointerSelection(
                    controller,
                    panel,
                    selectionCamera,
                    selectableComponents,
                    "cutaway view");
                Require(state.ToggleExplodedView() && state.IsExploded,
                    "Exploded view did not enable for selection validation.");
                ValidateComponentPointerSelection(
                    controller,
                    panel,
                    selectionCamera,
                    selectableComponents,
                    "exploded cutaway view");

                Vector3 panelCenterWorld = panel.PanelRect.TransformPoint(panel.PanelRect.rect.center);
                Vector2 panelCenter = RectTransformUtility.WorldToScreenPoint(
                    panel.RootCanvas.renderMode == RenderMode.ScreenSpaceOverlay
                        ? null
                        : panel.RootCanvas.worldCamera,
                    panelCenterWorld);
                SelectableComponent selectedBeforeUiClick = controller.SelectedComponent;
                Vector2 dragStart = selectionCamera.WorldToScreenPoint(
                    selectableComponents[0].GetComponent<BoxCollider>().bounds.center);
                controller.ProcessPointerButtonFrame(
                    true,
                    false,
                    dragStart,
                    Vector2.zero);
                Require(!controller.ProcessPointerButtonFrame(
                        false,
                        true,
                        dragStart + Vector2.right * 6f,
                        Vector2.right * 6f) &&
                        controller.SelectedComponent == selectedBeforeUiClick,
                    "A camera-orbit drag was mistaken for a component click.");
                Require(!controller.ProcessPointerButtonFrame(
                        true,
                        true,
                        panelCenter,
                        Vector2.zero) &&
                        controller.SelectedComponent == selectedBeforeUiClick,
                    "A click on the information panel changed component selection.");

                TelemetryDashboardPanel dashboard =
                    instance.GetComponentInChildren<TelemetryDashboardPanel>(true);
                Vector3 dashboardCenterWorld =
                    dashboard.PanelRect.TransformPoint(dashboard.PanelRect.rect.center);
                Vector2 dashboardCenter = RectTransformUtility.WorldToScreenPoint(
                    dashboard.RootCanvas.renderMode == RenderMode.ScreenSpaceOverlay
                        ? null
                        : dashboard.RootCanvas.worldCamera,
                    dashboardCenterWorld);
                Require(!controller.ProcessPointerButtonFrame(
                        true,
                        true,
                        dashboardCenter,
                        Vector2.zero) &&
                        controller.SelectedComponent == selectedBeforeUiClick,
                    "A click on the telemetry dashboard changed component selection.");

                Require(!controller.ProcessPointerButtonFrame(
                        true,
                        true,
                        new Vector2(1f, 1f),
                        Vector2.zero),
                    "An empty-space click unexpectedly selected an electronics component.");
                Require(controller.SelectedComponent == null,
                    "Click-empty-space selection clearing did not reset the selected component.");
                Require(panel.DisplayedComponentName == "Select a component",
                    "The information panel did not clear the selected component.");
                Require(panel.DisplayedPurpose.Contains("Click an internal electronics component"),
                    "The information panel did not restore its empty-selection instructions.");
            }
            finally
            {
                UnityEngine.Object.DestroyImmediate(instance);
            }

            Debug.Log("SmartCollar electronics validation passed.");
        }

        private static void ValidateComponentPointerSelection(
            ComponentExplorerController controller,
            ComponentExplorerPanel panel,
            Camera selectionCamera,
            SelectableComponent[] selectableComponents,
            string viewDescription)
        {
            for (int i = 0; i < selectableComponents.Length; i++)
            {
                SelectableComponent expectedComponent = selectableComponents[i];
                Vector2 pointerPosition;
                string lastHitName;
                Require(TryFindComponentPointerPosition(
                        controller,
                        panel,
                        selectionCamera,
                        expectedComponent,
                        out pointerPosition,
                        out lastHitName),
                    expectedComponent.name + " has no unobstructed click point in " + viewDescription +
                    "; last ray selected " + lastHitName + ".");
                Require(controller.ProcessPointerButtonFrame(
                        true,
                        true,
                        pointerPosition,
                        Vector2.zero),
                    expectedComponent.name + " was not selected from a same-frame click in " + viewDescription + ".");
                Require(controller.SelectedComponent == expectedComponent,
                    expectedComponent.name + " click selected " +
                    (controller.SelectedComponent != null
                        ? controller.SelectedComponent.name
                        : "<none>") +
                    " in " + viewDescription + ".");
                Require(panel.DisplayedComponentName == expectedComponent.DisplayName &&
                        panel.DisplayedCategory == expectedComponent.Category &&
                        panel.DisplayedPurpose == expectedComponent.Purpose &&
                        panel.DisplayedMonitoringContribution == expectedComponent.MonitoringContribution,
                    expectedComponent.name + " information was not displayed correctly in " + viewDescription + ".");

                Renderer renderer = expectedComponent.GetComponentInChildren<Renderer>(true);
                Require(renderer != null, expectedComponent.name + " has no renderable highlight target.");
                MaterialPropertyBlock highlightedBlock = new MaterialPropertyBlock();
                renderer.GetPropertyBlock(highlightedBlock);
                int colorId = Shader.PropertyToID("_BaseColor");
                Require(highlightedBlock.GetColor(colorId) != Color.clear,
                    expectedComponent.name + " did not receive a visual highlight.");
            }
        }

        private static void ValidateTelemetryDashboard(GameObject prototype)
        {
            CollarTelemetrySimulation simulation =
                prototype.GetComponent<CollarTelemetrySimulation>();
            TelemetryDashboardPanel dashboard =
                prototype.GetComponentInChildren<TelemetryDashboardPanel>(true);
            Require(simulation != null && dashboard != null,
                "The simulated telemetry source or dashboard is missing.");

            simulation.InitializeDemonstration();
            dashboard.Initialize();
            Require(dashboard.Simulation == simulation &&
                    dashboard.HasRequiredReferences &&
                    dashboard.IsVisible,
                "The telemetry dashboard is not configured and visible.");
            Require(dashboard.RootCanvas != null &&
                    dashboard.RootCanvas.renderMode == RenderMode.ScreenSpaceOverlay &&
                    dashboard.RootCanvas.GetComponent<GraphicRaycaster>() != null &&
                    dashboard.RootCanvas.GetComponent<GraphicRaycaster>().enabled,
                "The telemetry dashboard does not use an active screen-space canvas and raycaster.");
            Require(dashboard.PauseButton.interactable &&
                    dashboard.PauseButton.targetGraphic != null &&
                    dashboard.PauseButton.targetGraphic.raycastTarget,
                "The telemetry pause control cannot receive Unity UI pointer input.");
            EventSystem dashboardEventSystem =
                prototype.GetComponentInChildren<EventSystem>(true);
            Require(dashboardEventSystem != null &&
                    dashboardEventSystem.GetComponent<InputSystemUIInputModule>() != null,
                "The telemetry pause control has no Input System UI event module.");
            Require(dashboard.DisplayedDisclaimer.Contains("SIMULATED VALUES ONLY") &&
                    dashboard.DisplayedDisclaimer.Contains("NO LIVE HARDWARE") &&
                    dashboard.DisplayedDisclaimer.Contains("VETERINARY DIAGNOSIS"),
                "The telemetry dashboard is missing its simulation and veterinary disclaimer.");
            Require(dashboard.DisplayedLiveStatus.Contains("SIMULATED FEED") &&
                    dashboard.DisplayedLiveStatus.Contains("LIVE") &&
                    dashboard.DisplayedLastUpdate.Contains("LAST UPDATE"),
                "The telemetry dashboard is missing its live/update indicators.");
            Require(dashboard.DisplayedBackendStatus.Contains("BACKEND") &&
                    prototype.GetComponent<TelemetryBackendIntegration>() != null &&
                    prototype.GetComponent<SimulatedGatewayLocalResponse>() != null &&
                    prototype.GetComponent<SoftwareSimulatedGatewayRuntime>() != null,
                "The simulator backend integration status is missing from the dashboard.");

            string[] expectedSensorNames =
            {
                "GPS / GNSS",
                "Movement",
                "Temperature",
                "Battery",
                "LoRa",
                "ESP32"
            };
            for (int i = 0; i < expectedSensorNames.Length; i++)
            {
                Require(dashboard.GetDisplayedSensorName(i) == expectedSensorNames[i],
                    expectedSensorNames[i] + " is missing from the telemetry dashboard.");
                Require(!string.IsNullOrWhiteSpace(dashboard.GetDisplayedReading(i)) &&
                        !string.IsNullOrWhiteSpace(dashboard.GetDisplayedSensorStatus(i)),
                    expectedSensorNames[i] + " has no displayed reading or status.");
                Require(dashboard.GetDisplayedIndicatorColor(i) ==
                        TelemetryDashboardPanel.GetSeverityColor(dashboard.GetDisplayedSeverity(i)),
                    expectedSensorNames[i] + " has an incorrect telemetry status indicator.");
            }

            SimulatedTelemetrySnapshot initialSnapshot = simulation.CurrentSnapshot;
            string[] expectedSensorStatuses =
            {
                initialSnapshot.HasGpsFix ? "FIX ACQUIRED" : "NO GPS FIX",
                initialSnapshot.MovementSeverity == TelemetrySeverity.Warning
                    ? "HIGH ACTIVITY • DEMO"
                    : initialSnapshot.MovementSeverity == TelemetrySeverity.Critical
                        ? "CRITICAL ACTIVITY • DEMO"
                        : "NORMAL ACTIVITY • DEMO",
                initialSnapshot.TemperatureCondition,
                initialSnapshot.BatteryCondition,
                initialSnapshot.LoRaStatus,
                initialSnapshot.Esp32Operational ? "SIMULATED • RUNNING" : "SIMULATED • OFFLINE"
            };
            TelemetrySeverity[] expectedSeverities =
            {
                initialSnapshot.GpsSeverity,
                initialSnapshot.MovementSeverity,
                initialSnapshot.TemperatureSeverity,
                initialSnapshot.BatterySeverity,
                initialSnapshot.LoRaSeverity,
                initialSnapshot.Esp32Severity
            };
            for (int i = 0; i < expectedSensorNames.Length; i++)
            {
                Require(dashboard.GetDisplayedSensorStatus(i) == expectedSensorStatuses[i] &&
                        dashboard.GetDisplayedSeverity(i) == expectedSeverities[i],
                    expectedSensorNames[i] + " does not display its simulated status correctly.");
            }

            Require(initialSnapshot.HasGpsFix &&
                    initialSnapshot.LatitudeDegrees >= -90f &&
                    initialSnapshot.LatitudeDegrees <= 90f &&
                    initialSnapshot.LongitudeDegrees >= -180f &&
                    initialSnapshot.LongitudeDegrees <= 180f,
                "The initial simulated GPS coordinates or fix status are invalid.");
            Require(initialSnapshot.ActivityPercent >= 0f &&
                    initialSnapshot.ActivityPercent <= 100f &&
                    !string.IsNullOrWhiteSpace(initialSnapshot.MovementState),
                "The initial simulated movement reading is invalid.");
            Require(initialSnapshot.TemperatureCelsius > -50f &&
                    initialSnapshot.TemperatureCelsius < 80f &&
                    initialSnapshot.BatteryPercent >= 0f &&
                    initialSnapshot.BatteryPercent <= 100f &&
                    initialSnapshot.LoRaSignalPercent >= 0f &&
                    initialSnapshot.LoRaSignalPercent <= 100f &&
                    initialSnapshot.Esp32Operational,
                "One or more initial simulated telemetry readings are invalid.");
            Require(dashboard.GetDisplayedReading(0).Contains("°") &&
                    dashboard.GetDisplayedReading(1).Contains("%") &&
                    dashboard.GetDisplayedReading(2).Contains("°C") &&
                    dashboard.GetDisplayedReading(3).Contains("%") &&
                    dashboard.GetDisplayedReading(4).Contains("signal") &&
                    dashboard.GetDisplayedReading(5).Contains("processor"),
                "A telemetry reading is missing its expected unit or device label.");

            Require(simulation.GetGpsSeverity(false) == TelemetrySeverity.Warning &&
                    simulation.GetActivitySeverity(simulation.WarningActivityThresholdPercent) ==
                    TelemetrySeverity.Warning &&
                    simulation.GetActivitySeverity(simulation.CriticalActivityThresholdPercent) ==
                    TelemetrySeverity.Critical,
                "GPS or movement demonstration thresholds are not applied.");
            Require(simulation.GetTemperatureSeverity(
                        (simulation.WarningTemperatureLowCelsius +
                         simulation.WarningTemperatureHighCelsius) * 0.5f) == TelemetrySeverity.Normal &&
                    simulation.GetTemperatureSeverity(
                        (simulation.CriticalTemperatureLowCelsius +
                         simulation.WarningTemperatureLowCelsius) * 0.5f) == TelemetrySeverity.Warning &&
                    simulation.GetTemperatureSeverity(simulation.CriticalTemperatureHighCelsius) ==
                    TelemetrySeverity.Critical,
                "Temperature demonstration thresholds are not applied.");
            Require(simulation.GetBatterySeverity(simulation.WarningBatteryPercent) ==
                    TelemetrySeverity.Warning &&
                    simulation.GetBatterySeverity(simulation.CriticalBatteryPercent) ==
                    TelemetrySeverity.Critical &&
                    simulation.GetSignalSeverity(simulation.WarningSignalPercent) ==
                    TelemetrySeverity.Warning &&
                    simulation.GetSignalSeverity(simulation.CriticalSignalPercent) ==
                    TelemetrySeverity.Critical,
                "Battery or LoRa demonstration thresholds are not applied.");

            int initialUpdateCount = simulation.UpdateCount;
            float initialLatitude = initialSnapshot.LatitudeDegrees;
            simulation.AdvanceSimulation(simulation.SampleIntervalSeconds);
            SimulatedTelemetrySnapshot updatedSnapshot = simulation.CurrentSnapshot;
            Require(simulation.UpdateCount > initialUpdateCount &&
                    Mathf.Abs(updatedSnapshot.LatitudeDegrees - initialLatitude) > 0.000001f,
                "Simulated telemetry did not update over time.");
            Require(dashboard.GetDisplayedReading(0) == string.Format(
                        CultureInfo.InvariantCulture,
                        "{0:F4}°, {1:F4}°",
                        updatedSnapshot.LatitudeDegrees,
                        updatedSnapshot.LongitudeDegrees),
                "The dashboard did not refresh its GPS reading after a telemetry update.");

            string pausedMovementReading = dashboard.GetDisplayedReading(1);
            dashboard.PauseButton.onClick.Invoke();
            Require(simulation.IsPaused &&
                    dashboard.IsPaused &&
                    dashboard.PauseButtonLabel == "Resume telemetry" &&
                    dashboard.DisplayedLiveStatus.Contains("PAUSED"),
                "The telemetry pause control did not pause the live feed.");
            int pausedUpdateCount = simulation.UpdateCount;
            float pausedLatitude = simulation.CurrentSnapshot.LatitudeDegrees;
            simulation.AdvanceSimulation(simulation.SampleIntervalSeconds * 2f);
            Require(simulation.UpdateCount == pausedUpdateCount &&
                    Mathf.Approximately(simulation.CurrentSnapshot.LatitudeDegrees, pausedLatitude),
                "Telemetry values changed while the feed was paused.");

            dashboard.PauseButton.onClick.Invoke();
            Require(!simulation.IsPaused &&
                    dashboard.PauseButtonLabel == "Pause telemetry" &&
                    dashboard.DisplayedLiveStatus.Contains("LIVE"),
                "The telemetry resume control did not resume the live feed.");
            simulation.AdvanceSimulation(simulation.SampleIntervalSeconds);
            Require(simulation.UpdateCount > pausedUpdateCount &&
                    dashboard.GetDisplayedReading(1) != pausedMovementReading,
                "Telemetry did not resume updating without a Play Mode restart.");
            Require(dashboard.GetDisplayedReading(0) == string.Format(
                        CultureInfo.InvariantCulture,
                        "{0:F4}°, {1:F4}°",
                        simulation.CurrentSnapshot.LatitudeDegrees,
                        simulation.CurrentSnapshot.LongitudeDegrees),
                "The GPS display was not refreshed after telemetry resumed.");

            Debug.Log("SmartCollar telemetry dashboard validation passed.");
        }

        private static bool TryFindComponentPointerPosition(
            ComponentExplorerController controller,
            ComponentExplorerPanel panel,
            Camera selectionCamera,
            SelectableComponent expectedComponent,
            out Vector2 pointerPosition,
            out string lastHitName)
        {
            BoxCollider collider = expectedComponent.GetComponent<BoxCollider>();
            Bounds bounds = collider.bounds;
            float[] sampleOffsets = { -0.8f, 0f, 0.8f };
            pointerPosition = Vector2.zero;
            lastHitName = "<none>";

            for (int x = 0; x < sampleOffsets.Length; x++)
            {
                for (int y = 0; y < sampleOffsets.Length; y++)
                {
                    for (int z = 0; z < sampleOffsets.Length; z++)
                    {
                        Vector3 worldPoint = bounds.center + Vector3.Scale(
                            bounds.extents,
                            new Vector3(sampleOffsets[x], sampleOffsets[y], sampleOffsets[z]));
                        Vector3 screenPoint = selectionCamera.WorldToScreenPoint(worldPoint);
                        if (screenPoint.z <= 0f)
                            continue;

                        Vector2 candidatePosition = new Vector2(screenPoint.x, screenPoint.y);
                        if (!selectionCamera.pixelRect.Contains(candidatePosition) ||
                            panel.ContainsScreenPoint(candidatePosition) ||
                            controller.CameraControls.ContainsScreenPoint(candidatePosition) ||
                            controller.TelemetryDashboard.ContainsScreenPoint(candidatePosition))
                            continue;

                        bool selected = controller.SelectFromRay(
                            selectionCamera.ScreenPointToRay(candidatePosition));
                        lastHitName = controller.SelectedComponent != null
                            ? controller.SelectedComponent.name
                            : "<none>";
                        if (!selected || controller.SelectedComponent != expectedComponent)
                            continue;

                        pointerPosition = candidatePosition;
                        return true;
                    }
                }
            }

            return false;
        }

        private static void BuildExteriorPrototypeCore(Scene activeScene)
        {
            if (!AssetDatabase.IsValidFolder("Assets/SmartCollar/Models"))
                AssetDatabase.CreateFolder("Assets/SmartCollar", "Models");
            if (!AssetDatabase.IsValidFolder("Assets/SmartCollar/Prefabs"))
                AssetDatabase.CreateFolder("Assets/SmartCollar", "Prefabs");
            if (!AssetDatabase.IsValidFolder(MaterialDirectory))
                AssetDatabase.CreateFolder("Assets/SmartCollar", "Materials");

            RemoveExistingPrototype();

            Material neckMaterial = GetOrCreateLitMaterial(
                NeckMaterialPath,
                new Color(0.58f, 0.38f, 0.25f, 1f),
                metallic: 0f,
                smoothness: 0.42f);
            Material strapMaterial = GetOrCreateLitMaterial(
                StrapMaterialPath,
                new Color(0.025f, 0.035f, 0.042f, 1f),
                metallic: 0f,
                smoothness: 0.18f);
            Material polymerMaterial = GetOrCreateLitMaterial(
                PolymerMaterialPath,
                new Color(0.055f, 0.075f, 0.085f, 1f),
                metallic: 0f,
                smoothness: 0.38f);
            Material metalMaterial = GetOrCreateLitMaterial(
                MetalMaterialPath,
                new Color(0.42f, 0.45f, 0.48f, 1f),
                metallic: 0.82f,
                smoothness: 0.65f);
            Material antennaMaterial = GetOrCreateLitMaterial(
                AntennaMaterialPath,
                new Color(0.018f, 0.025f, 0.028f, 1f),
                metallic: 0f,
                smoothness: 0.28f);
            Material circuitBoardMaterial = GetOrCreateLitMaterial(
                CircuitBoardMaterialPath,
                new Color(0.055f, 0.28f, 0.12f, 1f),
                metallic: 0.05f,
                smoothness: 0.35f);
            Material componentMaterial = GetOrCreateLitMaterial(
                ComponentMaterialPath,
                new Color(0.035f, 0.045f, 0.05f, 1f),
                metallic: 0.05f,
                smoothness: 0.3f);
            Material batteryMaterial = GetOrCreateLitMaterial(
                BatteryMaterialPath,
                new Color(0.62f, 0.65f, 0.66f, 1f),
                metallic: 0.72f,
                smoothness: 0.58f);
            Material connectorMaterial = GetOrCreateLitMaterial(
                ConnectorMaterialPath,
                new Color(0.8f, 0.72f, 0.48f, 1f),
                metallic: 0.45f,
                smoothness: 0.4f);
            Material redWireMaterial = GetOrCreateLitMaterial(
                RedWireMaterialPath,
                new Color(0.72f, 0.045f, 0.025f, 1f),
                metallic: 0f,
                smoothness: 0.28f);
            Material blackWireMaterial = GetOrCreateLitMaterial(
                BlackWireMaterialPath,
                new Color(0.018f, 0.022f, 0.025f, 1f),
                metallic: 0f,
                smoothness: 0.24f);

            GameObject root = new GameObject(RootName);
            Undo.RegisterCreatedObjectUndo(root, "Build SmartCollar Prototype");

            BuildTemporaryNeck(root.transform, neckMaterial);
            BuildExterior(
                root.transform,
                strapMaterial,
                polymerMaterial,
                metalMaterial,
                antennaMaterial,
                circuitBoardMaterial,
                componentMaterial,
                batteryMaterial,
                connectorMaterial,
                redWireMaterial,
                blackWireMaterial);
            ExplorerUiElements explorerUi = BuildComponentExplorer(root.transform);

            bool saved;
            PrefabUtility.SaveAsPrefabAssetAndConnect(root, PrefabPath, InteractionMode.UserAction, out saved);
            if (!saved)
            {
                Debug.LogError("SmartCollarPrototypeBuilder: Could not save the SmartCollar prototype prefab.");
                return;
            }

            ConfigureSceneCamera(activeScene, root.transform, explorerUi);
            EditorSceneManager.MarkSceneDirty(activeScene);
            EditorSceneManager.SaveScene(activeScene);
            AssetDatabase.SaveAssets();
            AssetDatabase.Refresh();

            Selection.activeGameObject = root;
            SceneView.lastActiveSceneView?.FrameSelected();

            Debug.Log("SmartCollar simulator prototype built and saved to " + PrefabPath);
        }

        private static void RemoveExistingPrototype()
        {
            Scene activeScene = SceneManager.GetActiveScene();
            foreach (GameObject rootObject in activeScene.GetRootGameObjects())
            {
                if (rootObject.name == RootName)
                    UnityEngine.Object.DestroyImmediate(rootObject);
            }
        }

        private static void BuildTemporaryNeck(Transform root, Material neckMaterial)
        {
            GameObject neck = new GameObject("LivestockNeck");
            neck.transform.SetParent(root, false);
            neck.transform.localPosition = new Vector3(0f, 1.15f, 0f);

            GameObject neckBody = CreatePrimitive(
                PrimitiveType.Capsule,
                "Temporary_Neck",
                neck.transform,
                neckMaterial,
                new Vector3(0f, 0f, 0f),
                new Vector3(0.55f, 1.0f, 0.55f));
            neckBody.name = "Temporary_Neck";

            // A subtle upper neck transition makes the temporary livestock representation read naturally.
            CreatePrimitive(
                PrimitiveType.Cylinder,
                "Neck_UpperTransition",
                neck.transform,
                neckMaterial,
                new Vector3(0f, 0.72f, 0f),
                new Vector3(0.58f, 0.40f, 0.58f));
        }

        private static void BuildExterior(
            Transform root,
            Material strapMaterial,
            Material polymerMaterial,
            Material metalMaterial,
            Material antennaMaterial,
            Material circuitBoardMaterial,
            Material componentMaterial,
            Material batteryMaterial,
            Material connectorMaterial,
            Material redWireMaterial,
            Material blackWireMaterial)
        {
            GameObject exterior = new GameObject("Exterior");
            exterior.transform.SetParent(root, false);

            BuildCollarStrap(exterior.transform, strapMaterial);
            BuildElectronicEnclosure(
                exterior.transform,
                strapMaterial,
                polymerMaterial,
                metalMaterial,
                circuitBoardMaterial,
                componentMaterial,
                batteryMaterial,
                connectorMaterial,
                redWireMaterial,
                blackWireMaterial);
            BuildAntenna(exterior.transform, antennaMaterial, metalMaterial);
        }

        private static void BuildCollarStrap(Transform exterior, Material strapMaterial)
        {
            GameObject strap = new GameObject("CollarStrap");
            strap.transform.SetParent(exterior, false);

            const int segmentCount = 32;
            const float radius = 0.72f;
            const float strapHeight = 0.32f;

            for (int i = 0; i < segmentCount; i++)
            {
                float angle = i * (360f / segmentCount) * Mathf.Deg2Rad;
                float x = Mathf.Sin(angle) * radius;
                float z = Mathf.Cos(angle) * radius;

                GameObject segment = CreatePrimitive(
                    PrimitiveType.Cube,
                    $"StrapSegment_{i + 1:00}",
                    strap.transform,
                    strapMaterial,
                    new Vector3(x, 1.38f, z),
                    new Vector3(0.28f, strapHeight, 0.095f));

                segment.transform.localRotation = Quaternion.Euler(0f, angle * Mathf.Rad2Deg, 0f);
            }

            // Raised adjustment ribs provide subtle texture while keeping the strap geometry clean.
            for (int i = 0; i < 8; i++)
            {
                float angle = (i * 45f + 22.5f) * Mathf.Deg2Rad;
                GameObject rib = CreatePrimitive(
                    PrimitiveType.Cube,
                    $"AdjustableRib_{i + 1:00}",
                    strap.transform,
                    strapMaterial,
                    new Vector3(Mathf.Sin(angle) * 0.755f, 1.38f, Mathf.Cos(angle) * 0.755f),
                    new Vector3(0.14f, 0.035f, 0.025f));
                rib.transform.localRotation = Quaternion.Euler(0f, angle * Mathf.Rad2Deg, 0f);
            }

            CreatePrimitive(
                PrimitiveType.Cube,
                "Buckle_Tongue",
                strap.transform,
                strapMaterial,
                new Vector3(0.62f, 1.38f, 0.45f),
                new Vector3(0.18f, 0.27f, 0.10f),
                Quaternion.Euler(0f, 35f, 0f));
        }

        private static void BuildElectronicEnclosure(
            Transform exterior,
            Material strapMaterial,
            Material polymerMaterial,
            Material metalMaterial,
            Material circuitBoardMaterial,
            Material componentMaterial,
            Material batteryMaterial,
            Material connectorMaterial,
            Material redWireMaterial,
            Material blackWireMaterial)
        {
            GameObject electronics = new GameObject("ElectronicEnclosure");
            electronics.transform.SetParent(exterior, false);

            CreatePrimitive(
                PrimitiveType.Cube,
                "MountingPlate",
                electronics.transform,
                metalMaterial,
                new Vector3(0f, 1.38f, -0.73f),
                new Vector3(0.82f, 0.36f, 0.12f));

            GameObject enclosureShell = new GameObject("EnclosureShell");
            enclosureShell.transform.SetParent(electronics.transform, false);
            CreatePrimitive(
                PrimitiveType.Cube,
                "EnclosureBase",
                enclosureShell.transform,
                polymerMaterial,
                new Vector3(0f, 1.125f, -0.91f),
                new Vector3(0.74f, 0.11f, 0.28f));
            CreatePrimitive(
                PrimitiveType.Cube,
                "EnclosureWall_Left",
                enclosureShell.transform,
                polymerMaterial,
                new Vector3(-0.34f, 1.385f, -0.91f),
                new Vector3(0.06f, 0.43f, 0.28f));
            CreatePrimitive(
                PrimitiveType.Cube,
                "EnclosureWall_Right",
                enclosureShell.transform,
                polymerMaterial,
                new Vector3(0.34f, 1.385f, -0.91f),
                new Vector3(0.06f, 0.43f, 0.28f));
            CreatePrimitive(
                PrimitiveType.Cube,
                "EnclosureWall_Front",
                enclosureShell.transform,
                polymerMaterial,
                new Vector3(0f, 1.385f, -1.025f),
                new Vector3(0.62f, 0.43f, 0.05f));
            CreatePrimitive(
                PrimitiveType.Cube,
                "EnclosureWall_Back",
                enclosureShell.transform,
                polymerMaterial,
                new Vector3(0f, 1.385f, -0.795f),
                new Vector3(0.62f, 0.43f, 0.05f));

            // These end caps retain the rounded silhouette of the original enclosure.
            CreatePrimitive(
                PrimitiveType.Cylinder,
                "Enclosure_RoundedEnd_Left",
                enclosureShell.transform,
                polymerMaterial,
                new Vector3(-0.37f, 1.38f, -0.91f),
                new Vector3(0.29f, 0.14f, 0.29f),
                Quaternion.Euler(90f, 0f, 0f));
            CreatePrimitive(
                PrimitiveType.Cylinder,
                "Enclosure_RoundedEnd_Right",
                enclosureShell.transform,
                polymerMaterial,
                new Vector3(0.37f, 1.38f, -0.91f),
                new Vector3(0.29f, 0.14f, 0.29f),
                Quaternion.Euler(90f, 0f, 0f));

            GameObject enclosureLid = new GameObject("EnclosureLid");
            enclosureLid.transform.SetParent(electronics.transform, false);
            CreatePrimitive(
                PrimitiveType.Cube,
                "LidPanel",
                enclosureLid.transform,
                polymerMaterial,
                new Vector3(0f, 1.6325f, -0.91f),
                new Vector3(0.74f, 0.075f, 0.28f));
            CreatePrimitive(
                PrimitiveType.Cube,
                "EnclosureSeam",
                enclosureLid.transform,
                metalMaterial,
                new Vector3(0f, 1.595f, -1.058f),
                new Vector3(0.73f, 0.018f, 0.015f));

            Vector3[] screwPositions =
            {
                new Vector3(-0.27f, 1.63f, -1.07f),
                new Vector3(0.27f, 1.63f, -1.07f)
            };
            for (int i = 0; i < screwPositions.Length; i++)
            {
                CreatePrimitive(
                    PrimitiveType.Cylinder,
                    $"MountingScrew_{i + 1}",
                    enclosureLid.transform,
                    metalMaterial,
                    screwPositions[i],
                    new Vector3(0.055f, 0.012f, 0.055f),
                    Quaternion.Euler(90f, 0f, 0f));
            }

            // Two padded strap clamps visually secure the enclosure to the collar.
            CreatePrimitive(
                PrimitiveType.Cube,
                "StrapClamp_Left",
                electronics.transform,
                strapMaterial,
                new Vector3(-0.30f, 1.38f, -0.64f),
                new Vector3(0.12f, 0.36f, 0.16f));
            CreatePrimitive(
                PrimitiveType.Cube,
                "StrapClamp_Right",
                electronics.transform,
                strapMaterial,
                new Vector3(0.30f, 1.38f, -0.64f),
                new Vector3(0.12f, 0.36f, 0.16f));

            BuildElectronicsInternals(
                electronics.transform,
                enclosureShell,
                enclosureLid,
                metalMaterial,
                circuitBoardMaterial,
                componentMaterial,
                batteryMaterial,
                connectorMaterial,
                redWireMaterial,
                blackWireMaterial);
        }

        private static void BuildElectronicsInternals(
            Transform enclosure,
            GameObject enclosureShell,
            GameObject enclosureLid,
            Material metalMaterial,
            Material circuitBoardMaterial,
            Material componentMaterial,
            Material batteryMaterial,
            Material connectorMaterial,
            Material redWireMaterial,
            Material blackWireMaterial)
        {
            GameObject internals = new GameObject("ElectronicsInternals");
            internals.transform.SetParent(enclosure, false);
            ElectronicsViewState viewState = internals.AddComponent<ElectronicsViewState>();
            viewState.ClearExplodedParts();
            viewState.ConfigureCutaway(enclosureShell, enclosureLid);

            // The main PCB is the fixed reference surface for the removable modules.
            Transform pcb = CreateComponentGroup(
                "MainCircuitBoard",
                internals.transform,
                new Vector3(0f, 1.30f, -0.91f));
            CreatePrimitive(
                PrimitiveType.Cube,
                "MainPCB_Substrate",
                pcb,
                circuitBoardMaterial,
                Vector3.zero,
                new Vector3(0.56f, 0.025f, 0.17f));
            CreatePrimitive(
                PrimitiveType.Cube,
                "MainPCB_GoldEdgeContacts",
                pcb,
                connectorMaterial,
                new Vector3(0f, 0.014f, 0.078f),
                new Vector3(0.32f, 0.004f, 0.008f));
            ConfigureSelectableComponent(
                pcb,
                "Main Circuit Board",
                "Electronics platform",
                "Provides the shared mounting surface and electrical pathways for the collar's electronic modules.",
                "Organises and connects the monitoring electronics so sensor and communications modules can work together.",
                Vector3.zero,
                new Vector3(0.60f, 0.06f, 0.21f));
            viewState.RegisterExplodedPart(pcb, new Vector3(0f, -0.08f, 0f));

            // A labeled ESP32-style development board with a shield and pin rows.
            Transform esp32 = CreateComponentGroup(
                "ESP32MicrocontrollerBoard",
                internals.transform,
                new Vector3(-0.14f, 1.34f, -0.91f));
            CreatePrimitive(PrimitiveType.Cube, "ESP32_CircuitBoard", esp32, circuitBoardMaterial,
                Vector3.zero, new Vector3(0.20f, 0.018f, 0.10f));
            CreatePrimitive(PrimitiveType.Cube, "ESP32_RF_Shield", esp32, metalMaterial,
                new Vector3(0.025f, 0.016f, 0.004f), new Vector3(0.075f, 0.014f, 0.064f));
            CreatePrimitive(PrimitiveType.Cube, "ESP32_MainPackage", esp32, componentMaterial,
                new Vector3(-0.055f, 0.015f, -0.004f), new Vector3(0.045f, 0.014f, 0.04f));
            AddPinRows(esp32, "ESP32", 5, 0.072f, 0.043f, connectorMaterial);
            ConfigureSelectableComponent(
                esp32,
                "ESP32 Microcontroller Board",
                "Control and processing",
                "Represents the embedded processor that coordinates the collar's sensors and prepares their data for communication.",
                "Acts as the local control point for collecting and organising livestock-monitoring measurements from the sensor modules.",
                Vector3.zero,
                new Vector3(0.27f, 0.07f, 0.15f));
            viewState.RegisterExplodedPart(esp32, new Vector3(-0.12f, 0.105f, 0f));

            // A ceramic patch makes this small GNSS receiver board visually distinct.
            Transform gnss = CreateComponentGroup(
                "GPS_GNSS_Module",
                internals.transform,
                new Vector3(0.15f, 1.34f, -0.85f));
            CreatePrimitive(PrimitiveType.Cube, "GNSS_CircuitBoard", gnss, circuitBoardMaterial,
                Vector3.zero, new Vector3(0.12f, 0.016f, 0.085f));
            CreatePrimitive(PrimitiveType.Cube, "GNSS_CeramicPatchAntenna", gnss, connectorMaterial,
                new Vector3(-0.014f, 0.014f, 0.004f), new Vector3(0.052f, 0.012f, 0.05f));
            CreatePrimitive(PrimitiveType.Cube, "GNSS_ReceiverPackage", gnss, componentMaterial,
                new Vector3(0.044f, 0.013f, -0.022f), new Vector3(0.025f, 0.012f, 0.025f));
            ConfigureSelectableComponent(
                gnss,
                "GPS / GNSS Module",
                "Positioning sensor",
                "Represents a satellite-navigation receiver that estimates the collar's location.",
                "Provides a simulated location source that could associate livestock observations with a place when a real receiver is integrated.",
                Vector3.zero,
                new Vector3(0.19f, 0.07f, 0.14f));
            viewState.RegisterExplodedPart(gnss, new Vector3(0.12f, 0.10f, 0f));

            // A separate shielded radio board represents the LoRa transceiver.
            Transform lora = CreateComponentGroup(
                "LoRaCommunicationModule",
                internals.transform,
                new Vector3(0.15f, 1.34f, -0.98f));
            CreatePrimitive(PrimitiveType.Cube, "LoRa_CircuitBoard", lora, circuitBoardMaterial,
                Vector3.zero, new Vector3(0.12f, 0.016f, 0.075f));
            CreatePrimitive(PrimitiveType.Cube, "LoRa_RF_Shield", lora, metalMaterial,
                new Vector3(0.005f, 0.014f, 0.004f), new Vector3(0.055f, 0.012f, 0.052f));
            CreatePrimitive(PrimitiveType.Cube, "LoRa_ChipPackage", lora, componentMaterial,
                new Vector3(-0.044f, 0.013f, -0.02f), new Vector3(0.022f, 0.01f, 0.022f));
            ConfigureSelectableComponent(
                lora,
                "LoRa Communication Module",
                "Wireless communications",
                "Represents a low-power, long-range radio link for sending collar information to a compatible gateway.",
                "Could relay livestock-monitoring summaries from the collar across a farm; this prototype does not transmit data.",
                Vector3.zero,
                new Vector3(0.19f, 0.07f, 0.13f));
            viewState.RegisterExplodedPart(lora, new Vector3(0.12f, 0.08f, -0.025f));

            // A compact breakout board and square package represent the motion sensor.
            Transform imu = CreateComponentGroup(
                "AccelerometerGyroscopeModule",
                internals.transform,
                new Vector3(-0.20f, 1.34f, -0.985f));
            CreatePrimitive(PrimitiveType.Cube, "IMU_CircuitBoard", imu, circuitBoardMaterial,
                Vector3.zero, new Vector3(0.075f, 0.016f, 0.06f));
            CreatePrimitive(PrimitiveType.Cube, "IMU_SensorPackage", imu, componentMaterial,
                new Vector3(0f, 0.014f, 0f), new Vector3(0.03f, 0.012f, 0.03f));
            ConfigureSelectableComponent(
                imu,
                "Accelerometer / Gyroscope",
                "Motion sensor",
                "Represents an inertial measurement unit that senses acceleration and rotational movement.",
                "Could help identify movement patterns or unusual inactivity in livestock when connected to real sensing hardware.",
                Vector3.zero,
                new Vector3(0.15f, 0.07f, 0.13f));
            viewState.RegisterExplodedPart(imu, new Vector3(-0.13f, 0.075f, -0.02f));

            // The temperature sensor is a small package with two exposed leads.
            Transform temperature = CreateComponentGroup(
                "TemperatureSensor",
                internals.transform,
                new Vector3(0.25f, 1.34f, -0.96f));
            CreatePrimitive(PrimitiveType.Cube, "TemperatureSensor_Package", temperature, componentMaterial,
                Vector3.zero, new Vector3(0.035f, 0.024f, 0.035f));
            CreatePrimitive(PrimitiveType.Cube, "TemperatureSensor_Lead_Left", temperature, connectorMaterial,
                new Vector3(-0.012f, -0.014f, 0f), new Vector3(0.006f, 0.012f, 0.006f));
            CreatePrimitive(PrimitiveType.Cube, "TemperatureSensor_Lead_Right", temperature, connectorMaterial,
                new Vector3(0.012f, -0.014f, 0f), new Vector3(0.006f, 0.012f, 0.006f));
            ConfigureSelectableComponent(
                temperature,
                "Temperature Sensor",
                "Environmental sensor",
                "Represents a temperature-sensing component intended to measure temperature near the collar.",
                "Could contribute an environmental or animal-adjacent temperature measurement for livestock monitoring; no readings are generated here.",
                Vector3.zero,
                new Vector3(0.12f, 0.08f, 0.12f));
            viewState.RegisterExplodedPart(temperature, new Vector3(0.17f, 0.06f, 0f));

            // A sealed rectangular cell with a contrasting label represents the battery.
            Transform battery = CreateComponentGroup(
                "RechargeableBattery",
                internals.transform,
                new Vector3(0f, 1.44f, -0.91f));
            CreatePrimitive(PrimitiveType.Cube, "BatteryCell", battery, batteryMaterial,
                Vector3.zero, new Vector3(0.22f, 0.075f, 0.13f));
            CreatePrimitive(PrimitiveType.Cube, "BatteryLabel", battery, connectorMaterial,
                new Vector3(0f, 0.039f, 0f), new Vector3(0.13f, 0.004f, 0.075f));
            CreatePrimitive(PrimitiveType.Cube, "BatteryTerminal", battery, metalMaterial,
                new Vector3(0.105f, 0.02f, 0f), new Vector3(0.012f, 0.018f, 0.035f));
            ConfigureSelectableComponent(
                battery,
                "Rechargeable Battery",
                "Power storage",
                "Represents a rechargeable cell that would supply portable electrical power to the collar.",
                "Supports untethered livestock monitoring in a real device; this model does not measure charge or battery performance.",
                Vector3.zero,
                new Vector3(0.29f, 0.12f, 0.18f));
            viewState.RegisterExplodedPart(battery, new Vector3(0.45f, 0.19f, 0.35f));

            // The coax-style fitting sits below the existing external antenna base.
            Transform antennaConnector = CreateComponentGroup(
                "AntennaConnector",
                internals.transform,
                new Vector3(-0.23f, 1.53f, -0.91f));
            CreatePrimitive(PrimitiveType.Cylinder, "AntennaConnector_Body", antennaConnector, metalMaterial,
                Vector3.zero, new Vector3(0.028f, 0.022f, 0.028f));
            CreatePrimitive(PrimitiveType.Cylinder, "AntennaConnector_Insulator", antennaConnector, componentMaterial,
                new Vector3(0f, 0.026f, 0f), new Vector3(0.02f, 0.012f, 0.02f));
            ConfigureSelectableComponent(
                antennaConnector,
                "Antenna Connector",
                "RF connectivity",
                "Represents the coaxial-style connection between the internal radio path and the external antenna.",
                "Provides the modelled radio-frequency connection needed for a real collar's wireless communications.",
                Vector3.zero,
                new Vector3(0.10f, 0.10f, 0.10f));
            viewState.RegisterExplodedPart(antennaConnector, new Vector3(-0.16f, 0.12f, 0f));

            // Two keyed terminal blocks provide recognizable external electrical connectors.
            Transform connectors = CreateComponentGroup(
                "ElectricalConnectors",
                internals.transform,
                new Vector3(0.22f, 1.34f, -0.88f));
            for (int i = 0; i < 2; i++)
            {
                float offset = (i - 0.5f) * 0.045f;
                CreatePrimitive(PrimitiveType.Cube, $"ConnectorBlock_{i + 1}", connectors, connectorMaterial,
                    new Vector3(0f, 0f, offset), new Vector3(0.055f, 0.035f, 0.036f));
                CreatePrimitive(PrimitiveType.Cylinder, $"ConnectorContact_{i + 1}", connectors, metalMaterial,
                    new Vector3(-0.029f, 0f, offset), new Vector3(0.009f, 0.009f, 0.009f),
                    Quaternion.Euler(0f, 0f, 90f));
            }
            ConfigureSelectableComponent(
                connectors,
                "Electrical Connectors",
                "Electrical interconnect",
                "Represents plug and terminal points used to join the board, power source and peripheral modules.",
                "Provides the electrical paths that would carry power and sensor signals through a livestock-monitoring collar.",
                Vector3.zero,
                new Vector3(0.14f, 0.10f, 0.15f));
            viewState.RegisterExplodedPart(connectors, new Vector3(0.18f, 0.07f, 0f));

            // Short insulated wire runs connect the PCB to the sensor and radio areas.
            Transform wiring = CreateComponentGroup("SimpleWiring", internals.transform, Vector3.zero);
            CreateWireSegment(wiring, "Wire_Red_Power", redWireMaterial,
                new Vector3(-0.02f, 1.323f, -0.91f), new Vector3(-0.17f, 1.323f, -0.985f));
            CreateWireSegment(wiring, "Wire_Red_Module", redWireMaterial,
                new Vector3(0.03f, 1.323f, -0.91f), new Vector3(0.15f, 1.323f, -0.85f));
            CreateWireSegment(wiring, "Wire_Black_Ground", blackWireMaterial,
                new Vector3(0.02f, 1.321f, -0.92f), new Vector3(0.15f, 1.321f, -0.98f));
            CreateWireSegment(wiring, "Wire_Black_Temperature", blackWireMaterial,
                new Vector3(0.04f, 1.321f, -0.91f), new Vector3(0.25f, 1.321f, -0.96f));
            viewState.RegisterExplodedPart(wiring, new Vector3(0f, 0.13f, 0.09f));
        }

        private static void ConfigureSelectableComponent(
            Transform componentRoot,
            string displayName,
            string category,
            string purpose,
            string monitoringContribution,
            Vector3 colliderCenter,
            Vector3 colliderSize)
        {
            if (componentRoot == null)
                throw new ArgumentNullException(nameof(componentRoot));

            Collider[] existingColliders = componentRoot.GetComponentsInChildren<Collider>(true);
            for (int i = 0; i < existingColliders.Length; i++)
                UnityEngine.Object.DestroyImmediate(existingColliders[i]);

            BoxCollider selectionCollider = componentRoot.gameObject.AddComponent<BoxCollider>();
            selectionCollider.center = colliderCenter;
            selectionCollider.size = colliderSize;
            selectionCollider.isTrigger = false;

            SelectableComponent selectable = componentRoot.gameObject.AddComponent<SelectableComponent>();
            selectable.Configure(displayName, category, purpose, monitoringContribution);
        }

        private static Transform CreateComponentGroup(string objectName, Transform parent, Vector3 localPosition)
        {
            GameObject group = new GameObject(objectName);
            group.transform.SetParent(parent, false);
            group.transform.localPosition = localPosition;
            return group.transform;
        }

        private static ExplorerUiElements BuildComponentExplorer(Transform prototypeRoot)
        {
            GameObject canvasObject = new GameObject(
                "ComponentExplorerCanvas",
                typeof(RectTransform),
                typeof(Canvas),
                typeof(CanvasScaler),
                typeof(GraphicRaycaster));
            canvasObject.transform.SetParent(prototypeRoot, false);

            Canvas canvas = canvasObject.GetComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            canvas.sortingOrder = 20;

            CanvasScaler scaler = canvasObject.GetComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = new Vector2(1920f, 1080f);
            scaler.matchWidthOrHeight = 0.5f;

            GameObject panelObject = new GameObject(
                "ComponentExplorerPanel",
                typeof(RectTransform),
                typeof(Image));
            panelObject.transform.SetParent(canvasObject.transform, false);

            RectTransform panelRect = panelObject.GetComponent<RectTransform>();
            panelRect.anchorMin = new Vector2(1f, 1f);
            panelRect.anchorMax = new Vector2(1f, 1f);
            panelRect.pivot = new Vector2(1f, 1f);
            panelRect.anchoredPosition = new Vector2(-32f, -32f);
            panelRect.sizeDelta = new Vector2(430f, 510f);

            Image panelBackground = panelObject.GetComponent<Image>();
            panelBackground.color = new Color(0.035f, 0.065f, 0.095f, 0.97f);
            panelBackground.raycastTarget = false;

            Color accentColor = new Color(0.18f, 0.83f, 0.63f, 1f);
            Color headingColor = new Color(0.91f, 0.96f, 0.98f, 1f);
            Color bodyColor = new Color(0.72f, 0.79f, 0.84f, 1f);
            CreatePanelImage(panelRect, "AccentRail", accentColor, new Vector2(0f, -6f), new Vector2(4f, 498f));
            CreatePanelImage(
                panelRect,
                "HeaderDivider",
                new Color(0.2f, 0.32f, 0.39f, 1f),
                new Vector2(24f, -112f),
                new Vector2(382f, 1f));

            Font font = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
            if (font == null)
                font = Resources.GetBuiltinResource<Font>("Arial.ttf");
            if (font == null)
                throw new InvalidOperationException("The Unity built-in UI font could not be loaded.");

            Text statusText = CreatePanelText(
                panelRect, "PrototypeStatus", font,
                "SIMULATED HARDWARE PROTOTYPE",
                new Vector2(24f, -24f), new Vector2(380f, 24f),
                14, FontStyle.Bold, accentColor);
            CreatePanelText(
                panelRect, "PanelTitle", font,
                "SMARTCOLLAR  /  COMPONENT EXPLORER",
                new Vector2(24f, -58f), new Vector2(380f, 40f),
                18, FontStyle.Bold, headingColor);
            Text componentNameText = CreatePanelText(
                panelRect, "ComponentName", font,
                "Select a component",
                new Vector2(24f, -132f), new Vector2(382f, 52f),
                25, FontStyle.Bold, headingColor);
            Text categoryText = CreatePanelText(
                panelRect, "ComponentCategory", font,
                "INTERACTIVE COMPONENT EXPLORER",
                new Vector2(24f, -194f), new Vector2(382f, 26f),
                13, FontStyle.Bold, accentColor);
            CreatePanelText(
                panelRect, "PurposeHeading", font,
                "PURPOSE",
                new Vector2(24f, -243f), new Vector2(382f, 22f),
                13, FontStyle.Bold, new Color(0.46f, 0.69f, 0.76f, 1f));
            Text purposeText = CreatePanelText(
                panelRect, "ComponentPurpose", font,
                "Click an internal electronics component to learn what it is designed to do.",
                new Vector2(24f, -265f), new Vector2(382f, 64f),
                15, FontStyle.Normal, bodyColor);
            CreatePanelText(
                panelRect, "ContributionHeading", font,
                "LIVESTOCK MONITORING CONTRIBUTION",
                new Vector2(24f, -348f), new Vector2(382f, 22f),
                13, FontStyle.Bold, new Color(0.46f, 0.69f, 0.76f, 1f));
            Text monitoringContributionText = CreatePanelText(
                panelRect, "MonitoringContribution", font,
                "Explore the simulated sensor, processing, power and communication modules. This prototype does not produce live livestock readings.",
                new Vector2(24f, -371f), new Vector2(382f, 88f),
                15, FontStyle.Normal, bodyColor);
            Text disclaimerText = CreatePanelText(
                panelRect, "SimulationDisclaimer", font,
                "ILLUSTRATIVE MODEL  •  NO LIVE SENSOR DATA",
                new Vector2(24f, -476f), new Vector2(382f, 22f),
                11, FontStyle.Bold, new Color(0.68f, 0.73f, 0.77f, 1f));
            disclaimerText.raycastTarget = false;

            ComponentExplorerPanel panel = panelObject.AddComponent<ComponentExplorerPanel>();
            panel.Configure(
                panelRect,
                canvas,
                componentNameText,
                categoryText,
                purposeText,
                monitoringContributionText,
                statusText);

            CollarTelemetrySimulation telemetrySimulation =
                prototypeRoot.gameObject.AddComponent<CollarTelemetrySimulation>();
            CameraControlPanel cameraControls = BuildCameraControls(canvasObject.transform, canvas, font);
            TelemetryDashboardPanel telemetryDashboard = BuildTelemetryDashboard(
                canvasObject.transform,
                canvas,
                font,
                telemetrySimulation);
            TelemetryBackendIntegration backendIntegration =
                prototypeRoot.gameObject.AddComponent<TelemetryBackendIntegration>();
            backendIntegration.Configure(telemetrySimulation, telemetryDashboard);
            prototypeRoot.gameObject.AddComponent<SimulatedGatewayLocalResponse>();
            prototypeRoot.gameObject.AddComponent<SoftwareSimulatedGatewayRuntime>();

            GameObject eventSystemObject = new GameObject(
                "SmartCollarEventSystem",
                typeof(EventSystem),
                typeof(InputSystemUIInputModule));
            eventSystemObject.transform.SetParent(canvasObject.transform, false);

            ComponentExplorerController controller = prototypeRoot.gameObject.AddComponent<ComponentExplorerController>();
            controller.Configure(panel, null, cameraControls, telemetryDashboard);

            return new ExplorerUiElements
            {
                InformationPanel = panel,
                CameraControls = cameraControls,
                TelemetryDashboard = telemetryDashboard
            };
        }

        private static TelemetryDashboardPanel BuildTelemetryDashboard(
            Transform canvasTransform,
            Canvas canvas,
            Font font,
            CollarTelemetrySimulation telemetrySimulation)
        {
            GameObject panelObject = new GameObject(
                "TelemetryDashboardPanel",
                typeof(RectTransform),
                typeof(Image));
            panelObject.transform.SetParent(canvasTransform, false);

            RectTransform panelRect = panelObject.GetComponent<RectTransform>();
            panelRect.anchorMin = Vector2.zero;
            panelRect.anchorMax = Vector2.zero;
            panelRect.pivot = Vector2.zero;
            panelRect.anchoredPosition = new Vector2(32f, 32f);
            panelRect.sizeDelta = new Vector2(430f, 630f);

            Image panelBackground = panelObject.GetComponent<Image>();
            panelBackground.color = new Color(0.035f, 0.065f, 0.095f, 0.98f);
            panelBackground.raycastTarget = true;

            Color accentColor = new Color(0.18f, 0.83f, 0.63f, 1f);
            Color headingColor = new Color(0.91f, 0.96f, 0.98f, 1f);
            Color bodyColor = new Color(0.72f, 0.79f, 0.84f, 1f);
            CreatePanelImage(
                panelRect,
                "AccentRail",
                accentColor,
                new Vector2(0f, -6f),
                new Vector2(4f, 498f));

            Text liveStatusText = CreatePanelText(
                panelRect,
                "TelemetryFeedStatus",
                font,
                "SIMULATED FEED  /  LIVE",
                new Vector2(18f, -14f),
                new Vector2(340f, 20f),
                11,
                FontStyle.Bold,
                accentColor);
            Image liveStatusIndicator = CreatePanelImage(
                panelRect,
                "TelemetryFeedIndicator",
                accentColor,
                new Vector2(398f, -18f),
                new Vector2(9f, 9f));
            CreatePanelText(
                panelRect,
                "TelemetryDashboardTitle",
                font,
                "SIMULATED COLLAR TELEMETRY",
                new Vector2(18f, -38f),
                new Vector2(370f, 28f),
                19,
                FontStyle.Bold,
                headingColor);
            CreatePanelImage(
                panelRect,
                "HeaderDivider",
                new Color(0.2f, 0.32f, 0.39f, 1f),
                new Vector2(18f, -72f),
                new Vector2(394f, 1f));

            string[] sensorNames =
            {
                "GPS / GNSS",
                "Movement",
                "Temperature",
                "Battery",
                "LoRa",
                "ESP32"
            };
            Text[] sensorNameTexts = new Text[sensorNames.Length];
            Text[] readingTexts = new Text[sensorNames.Length];
            Text[] statusTexts = new Text[sensorNames.Length];
            Image[] statusIndicators = new Image[sensorNames.Length];
            for (int i = 0; i < sensorNames.Length; i++)
            {
                BuildTelemetryRow(
                    panelRect,
                    font,
                    sensorNames[i],
                    new Vector2(16f, -84f - i * 53f),
                    i,
                    out sensorNameTexts[i],
                    out readingTexts[i],
                    out statusTexts[i],
                    out statusIndicators[i]);
            }

            Text disclaimerText = CreatePanelText(
                panelRect,
                "TelemetryDisclaimer",
                font,
                "SIMULATED VALUES ONLY  •  NO LIVE HARDWARE MEASUREMENTS OR VETERINARY DIAGNOSIS",
                new Vector2(18f, -408f),
                new Vector2(394f, 34f),
                10,
                FontStyle.Bold,
                new Color(0.68f, 0.73f, 0.77f, 1f));
            Text lastUpdateText = CreatePanelText(
                panelRect,
                "TelemetryLastUpdate",
                font,
                "LAST UPDATE  •  just now",
                new Vector2(18f, -452f),
                new Vector2(220f, 20f),
                10,
                FontStyle.Normal,
                bodyColor);
            Text backendStatusText = CreatePanelText(
                panelRect,
                "TelemetryBackendStatus",
                font,
                "BACKEND  •  NOT CONFIGURED\nDEVICE AUTH  •  NOT CONFIGURED\nLAST UPLOAD  •  Never\nQUEUE  •  0 pending\nLAST ERROR  •  Configure device credentials locally.",
                new Vector2(18f, -476f),
                new Vector2(394f, 112f),
                9,
                FontStyle.Normal,
                bodyColor);

            GameObject buttonObject = new GameObject(
                "TelemetryPauseButton",
                typeof(RectTransform),
                typeof(Image),
                typeof(Button));
            buttonObject.transform.SetParent(panelRect, false);

            RectTransform buttonRect = buttonObject.GetComponent<RectTransform>();
            buttonRect.anchorMin = new Vector2(1f, 0f);
            buttonRect.anchorMax = new Vector2(1f, 0f);
            buttonRect.pivot = new Vector2(1f, 0f);
            buttonRect.anchoredPosition = new Vector2(-18f, 12f);
            buttonRect.sizeDelta = new Vector2(170f, 34f);

            Image buttonImage = buttonObject.GetComponent<Image>();
            buttonImage.color = new Color(0.08f, 0.34f, 0.29f, 1f);
            buttonImage.raycastTarget = true;

            Button pauseButton = buttonObject.GetComponent<Button>();
            pauseButton.targetGraphic = buttonImage;
            ColorBlock buttonColors = pauseButton.colors;
            buttonColors.normalColor = new Color(0.08f, 0.34f, 0.29f, 1f);
            buttonColors.highlightedColor = new Color(0.11f, 0.48f, 0.39f, 1f);
            buttonColors.pressedColor = new Color(0.045f, 0.24f, 0.21f, 1f);
            buttonColors.selectedColor = buttonColors.normalColor;
            buttonColors.fadeDuration = 0.12f;
            pauseButton.colors = buttonColors;

            Text pauseButtonLabel = CreatePanelText(
                buttonRect,
                "ButtonLabel",
                font,
                "Pause telemetry",
                Vector2.zero,
                new Vector2(170f, 34f),
                12,
                FontStyle.Bold,
                headingColor);
            pauseButtonLabel.alignment = TextAnchor.MiddleCenter;

            TelemetryDashboardPanel dashboard = panelObject.AddComponent<TelemetryDashboardPanel>();
            dashboard.Configure(
                panelRect,
                canvas,
                telemetrySimulation,
                pauseButton,
                pauseButtonLabel,
                liveStatusText,
                liveStatusIndicator,
                lastUpdateText,
                disclaimerText,
                backendStatusText,
                sensorNameTexts,
                readingTexts,
                statusTexts,
                statusIndicators);
            return dashboard;
        }

        private static void BuildTelemetryRow(
            RectTransform parent,
            Font font,
            string sensorName,
            Vector2 position,
            int rowIndex,
            out Text sensorNameText,
            out Text readingText,
            out Text statusText,
            out Image statusIndicator)
        {
            Image rowBackground = CreatePanelImage(
                parent,
                "TelemetryRow_" + rowIndex,
                new Color(0.055f, 0.09f, 0.12f, 1f),
                position,
                new Vector2(398f, 48f));
            rowBackground.raycastTarget = false;
            RectTransform rowRect = rowBackground.rectTransform;

            sensorNameText = CreatePanelText(
                rowRect,
                "SensorName",
                font,
                sensorName,
                new Vector2(14f, -5f),
                new Vector2(210f, 17f),
                11,
                FontStyle.Bold,
                new Color(0.65f, 0.75f, 0.81f, 1f));
            readingText = CreatePanelText(
                rowRect,
                "CurrentReading",
                font,
                string.Empty,
                new Vector2(14f, -22f),
                new Vector2(345f, 22f),
                14,
                FontStyle.Bold,
                new Color(0.91f, 0.96f, 0.98f, 1f));
            statusText = CreatePanelText(
                rowRect,
                "SensorStatus",
                font,
                string.Empty,
                new Vector2(218f, -6f),
                new Vector2(158f, 17f),
                9,
                FontStyle.Bold,
                new Color(0.72f, 0.79f, 0.84f, 1f));
            statusText.alignment = TextAnchor.UpperRight;

            statusIndicator = CreatePanelImage(
                rowRect,
                "StatusIndicator",
                new Color(0.18f, 0.84f, 0.62f, 1f),
                new Vector2(386f, -9f),
                new Vector2(6f, 6f));
        }

        private static CameraControlPanel BuildCameraControls(Transform canvasTransform, Canvas canvas, Font font)
        {
            GameObject panelObject = new GameObject(
                "CameraControlsPanel",
                typeof(RectTransform),
                typeof(Image));
            panelObject.transform.SetParent(canvasTransform, false);

            RectTransform panelRect = panelObject.GetComponent<RectTransform>();
            panelRect.anchorMin = new Vector2(0f, 1f);
            panelRect.anchorMax = new Vector2(0f, 1f);
            panelRect.pivot = new Vector2(0f, 1f);
            panelRect.anchoredPosition = new Vector2(32f, -32f);
            panelRect.sizeDelta = new Vector2(340f, 160f);

            Image background = panelObject.GetComponent<Image>();
            background.color = new Color(0.035f, 0.065f, 0.095f, 0.97f);
            background.raycastTarget = true;

            Color accentColor = new Color(0.18f, 0.83f, 0.63f, 1f);
            Color headingColor = new Color(0.91f, 0.96f, 0.98f, 1f);
            Color bodyColor = new Color(0.72f, 0.79f, 0.84f, 1f);
            CreatePanelImage(
                panelRect,
                "AccentRail",
                accentColor,
                new Vector2(0f, -6f),
                new Vector2(4f, 148f));
            CreatePanelText(
                panelRect, "SimulatorLabel", font,
                "SMARTCOLLAR 3D SIMULATOR",
                new Vector2(18f, -16f), new Vector2(302f, 22f),
                16, FontStyle.Bold, headingColor);
            CreatePanelText(
                panelRect, "PrototypeLabel", font,
                "SIMULATED HARDWARE PROTOTYPE",
                new Vector2(18f, -41f), new Vector2(302f, 18f),
                11, FontStyle.Bold, accentColor);
            CreatePanelImage(
                panelRect,
                "HeaderDivider",
                new Color(0.2f, 0.32f, 0.39f, 1f),
                new Vector2(18f, -65f),
                new Vector2(300f, 1f));
            CreatePanelText(
                panelRect, "OrbitInstruction", font,
                "LEFT-DRAG   Orbit around collar",
                new Vector2(18f, -76f), new Vector2(205f, 20f),
                12, FontStyle.Normal, bodyColor);
            CreatePanelText(
                panelRect, "ZoomInstruction", font,
                "SCROLL   Zoom in / out",
                new Vector2(18f, -101f), new Vector2(170f, 20f),
                12, FontStyle.Normal, bodyColor);

            GameObject buttonObject = new GameObject(
                "ResetViewButton",
                typeof(RectTransform),
                typeof(Image),
                typeof(Button));
            buttonObject.transform.SetParent(panelRect, false);

            RectTransform buttonRect = buttonObject.GetComponent<RectTransform>();
            buttonRect.anchorMin = new Vector2(1f, 0f);
            buttonRect.anchorMax = new Vector2(1f, 0f);
            buttonRect.pivot = new Vector2(1f, 0f);
            buttonRect.anchoredPosition = new Vector2(-18f, 16f);
            buttonRect.sizeDelta = new Vector2(126f, 34f);

            Image buttonImage = buttonObject.GetComponent<Image>();
            buttonImage.color = new Color(0.08f, 0.34f, 0.29f, 1f);
            buttonImage.raycastTarget = true;

            Button resetButton = buttonObject.GetComponent<Button>();
            resetButton.targetGraphic = buttonImage;
            ColorBlock buttonColors = resetButton.colors;
            buttonColors.normalColor = new Color(0.08f, 0.34f, 0.29f, 1f);
            buttonColors.highlightedColor = new Color(0.11f, 0.48f, 0.39f, 1f);
            buttonColors.pressedColor = new Color(0.045f, 0.24f, 0.21f, 1f);
            buttonColors.selectedColor = buttonColors.normalColor;
            buttonColors.fadeDuration = 0.12f;
            resetButton.colors = buttonColors;

            Text resetLabel = CreatePanelText(
                buttonRect, "ButtonLabel", font,
                "Reset View",
                new Vector2(0f, 0f), new Vector2(126f, 34f),
                13, FontStyle.Bold, headingColor);
            resetLabel.alignment = TextAnchor.MiddleCenter;
            resetLabel.raycastTarget = false;

            CameraControlPanel controls = panelObject.AddComponent<CameraControlPanel>();
            controls.Configure(panelRect, canvas, resetButton);
            return controls;
        }

        private static void ConfigureSceneCamera(
            Scene scene,
            Transform prototypeRoot,
            ExplorerUiElements explorerUi)
        {
            Camera mainCamera = FindMainCamera(scene);
            EnsureUrpAdditionalCameraData(mainCamera);

            SmartCollarCameraOrbitController controller =
                mainCamera.GetComponent<SmartCollarCameraOrbitController>();
            if (controller == null)
                controller = Undo.AddComponent<SmartCollarCameraOrbitController>(mainCamera.gameObject);

            controller.Configure(
                prototypeRoot,
                explorerUi.InformationPanel,
                explorerUi.CameraControls,
                explorerUi.TelemetryDashboard);
            EditorUtility.SetDirty(mainCamera.gameObject);
        }

        private static void EnsureUrpAdditionalCameraData(Camera camera)
        {
            UniversalAdditionalCameraData additionalCameraData =
                camera.GetComponent<UniversalAdditionalCameraData>();
            if (additionalCameraData != null)
                return;

            int missingScriptCount =
                GameObjectUtility.GetMonoBehavioursWithMissingScriptCount(camera.gameObject);
            if (missingScriptCount > 0)
            {
                string sceneContents = File.ReadAllText(Path.Combine(
                    Application.dataPath,
                    "SmartCollar",
                    "Scenes",
                    "SmartCollarSimulator.unity"));
                bool isKnownStaleUrpReference = sceneContents.Contains(
                    "guid: " + StaleUrpCameraDataGuid);
                if (missingScriptCount != 1 || !isKnownStaleUrpReference)
                    throw new InvalidOperationException(
                        "The MainCamera has unexpected missing MonoBehaviour scripts; refusing to remove them.");

                int removedScriptCount =
                    GameObjectUtility.RemoveMonoBehavioursWithMissingScript(camera.gameObject);
                if (removedScriptCount != 1)
                    throw new InvalidOperationException(
                        "The stale URP camera-data component could not be removed safely.");
            }

            additionalCameraData =
                Undo.AddComponent<UniversalAdditionalCameraData>(camera.gameObject);
            additionalCameraData.renderShadows = true;
            additionalCameraData.requiresDepthOption = CameraOverrideOption.UsePipelineSettings;
            additionalCameraData.requiresColorOption = CameraOverrideOption.UsePipelineSettings;
            additionalCameraData.renderType = CameraRenderType.Base;
            additionalCameraData.SetRenderer(-1);
            additionalCameraData.volumeLayerMask = 1;
            additionalCameraData.volumeTrigger = null;
            additionalCameraData.renderPostProcessing = true;
            additionalCameraData.antialiasing = AntialiasingMode.SubpixelMorphologicalAntiAliasing;
            additionalCameraData.antialiasingQuality = AntialiasingQuality.High;
            additionalCameraData.stopNaN = false;
            additionalCameraData.dithering = false;
            additionalCameraData.allowXRRendering = true;
            additionalCameraData.allowHDROutput = true;
            additionalCameraData.useScreenCoordOverride = false;
            additionalCameraData.screenSizeOverride = Vector4.zero;
            additionalCameraData.screenCoordScaleBias = Vector4.zero;
            EditorUtility.SetDirty(additionalCameraData);
        }

        private static Camera FindMainCamera(Scene scene)
        {
            Camera mainCamera = null;
            int taggedCameraCount = 0;
            GameObject[] rootObjects = scene.GetRootGameObjects();
            for (int i = 0; i < rootObjects.Length; i++)
            {
                Camera[] cameras = rootObjects[i].GetComponentsInChildren<Camera>(true);
                for (int j = 0; j < cameras.Length; j++)
                {
                    if (!cameras[j].CompareTag("MainCamera"))
                        continue;

                    mainCamera = cameras[j];
                    taggedCameraCount++;
                }
            }

            if (taggedCameraCount != 1 || mainCamera == null)
                throw new InvalidOperationException(
                    "The SmartCollar simulator scene must contain exactly one camera tagged MainCamera.");

            return mainCamera;
        }

        private static void ValidateCameraControls(Scene scene, GameObject sceneRoot)
        {
            Camera mainCamera = FindMainCamera(scene);
            SmartCollarCameraOrbitController orbitController =
                mainCamera.GetComponent<SmartCollarCameraOrbitController>();
            ComponentExplorerPanel informationPanel =
                sceneRoot.GetComponentInChildren<ComponentExplorerPanel>(true);
            CameraControlPanel controls = sceneRoot.GetComponentInChildren<CameraControlPanel>(true);
            TelemetryDashboardPanel telemetryDashboard =
                sceneRoot.GetComponentInChildren<TelemetryDashboardPanel>(true);
            ComponentExplorerController explorerController =
                sceneRoot.GetComponent<ComponentExplorerController>();

            Require(orbitController != null, "The MainCamera has no SmartCollar orbit controller.");
            Require(mainCamera.GetComponent<UniversalAdditionalCameraData>() != null,
                "The MainCamera is missing its URP camera data component.");
            Require(orbitController.OrbitTarget == sceneRoot.transform,
                "The camera orbit controller is not focused on the scene prototype.");
            Require(orbitController.InformationPanel == informationPanel &&
                    orbitController.CameraControls == controls &&
                    orbitController.TelemetryDashboard == telemetryDashboard,
                "The camera orbit controller is missing its UI references.");
            Require(controls != null && controls.HasRequiredReferences,
                "The on-screen camera controls are missing required references.");
            Require(controls.ResetViewButton != null &&
                    controls.ResetViewButton.GetComponentInChildren<Text>(true) != null &&
                    controls.ResetViewButton.GetComponentInChildren<Text>(true).text == "Reset View",
                "The Reset View button or label is missing.");
            Require(explorerController != null,
                "Component selection is unavailable while camera controls are active.");
            Require(explorerController.InformationPanel == informationPanel &&
                    explorerController.CameraControls == controls &&
                    explorerController.TelemetryDashboard == telemetryDashboard,
                "The component explorer is not wired to the camera-control and telemetry UI.");
            Require(telemetryDashboard != null &&
                    telemetryDashboard.HasRequiredReferences &&
                    telemetryDashboard.IsVisible,
                "The telemetry dashboard is not wired or visible in the simulator scene.");
            ValidateNoMissingScripts(mainCamera.gameObject);

            EventSystem eventSystem = sceneRoot.GetComponentInChildren<EventSystem>(true);
            Require(eventSystem != null &&
                    eventSystem.GetComponent<InputSystemUIInputModule>() != null,
                "The camera controls have no Input System UI event module.");

            Vector3 dashboardCenterWorld =
                telemetryDashboard.PanelRect.TransformPoint(telemetryDashboard.PanelRect.rect.center);
            Vector2 dashboardCenter = RectTransformUtility.WorldToScreenPoint(
                telemetryDashboard.RootCanvas.renderMode == RenderMode.ScreenSpaceOverlay
                    ? null
                    : telemetryDashboard.RootCanvas.worldCamera,
                dashboardCenterWorld);
            Require(orbitController.IsPointerOverUi(dashboardCenter),
                "Camera orbit or zoom is not blocked by the telemetry dashboard.");

            orbitController.ResetView();
            float initialDistance = orbitController.ResetDistance;
            float initialYaw = orbitController.ResetYaw;
            Vector3 initialPosition = mainCamera.transform.position;
            Quaternion initialRotation = mainCamera.transform.rotation;
            orbitController.OrbitBy(new Vector2(400f, 10000f));
            float yawAfterFirstOrbit = orbitController.TargetYaw;
            Require(Mathf.Abs(Mathf.DeltaAngle(initialYaw, yawAfterFirstOrbit)) > 1f,
                "The camera did not orbit horizontally in the first direction.");
            Require(Mathf.Approximately(orbitController.TargetPitch, orbitController.MinimumPitch),
                "The camera orbit pitch did not clamp at its lower limit.");
            orbitController.OrbitBy(new Vector2(-800f, -20000f));
            Require(Mathf.Abs(Mathf.DeltaAngle(yawAfterFirstOrbit, orbitController.TargetYaw)) > 1f,
                "The camera did not orbit horizontally in the opposite direction.");
            Require(Mathf.Approximately(orbitController.TargetPitch, orbitController.MaximumPitch),
                "The camera orbit pitch did not clamp at its upper limit.");

            orbitController.ZoomBy(100000f);
            Require(Mathf.Approximately(
                    orbitController.TargetDistance,
                    orbitController.EffectiveMinimumZoomDistance),
                "The camera zoom passed its minimum distance.");
            orbitController.ZoomBy(-100000f);
            Require(Mathf.Approximately(
                    orbitController.TargetDistance,
                    orbitController.MaximumZoomDistance),
                "The camera zoom passed its maximum distance.");

            orbitController.OrbitBy(new Vector2(250f, -120f));
            orbitController.ResetView();
            Require(Mathf.Approximately(orbitController.TargetDistance, initialDistance),
                "Reset View did not restore the original camera distance.");
            Require(Mathf.Abs(Mathf.DeltaAngle(orbitController.TargetYaw, orbitController.ResetYaw)) < 0.01f,
                "Reset View did not restore the original camera yaw.");
            Require(Mathf.Abs(Mathf.DeltaAngle(orbitController.TargetPitch, orbitController.ResetPitch)) < 0.01f,
                "Reset View did not restore the original camera pitch.");
            Require(Vector3.Distance(orbitController.ResetPosition, initialPosition) < 0.001f &&
                    Quaternion.Angle(orbitController.ResetRotation, initialRotation) < 0.01f,
                "Reset View did not retain the original camera position and rotation.");
            Debug.Log("SmartCollar camera controls validation passed.");
        }

        private static Image CreatePanelImage(
            RectTransform parent,
            string objectName,
            Color color,
            Vector2 position,
            Vector2 size)
        {
            GameObject imageObject = new GameObject(objectName, typeof(RectTransform), typeof(Image));
            imageObject.transform.SetParent(parent, false);

            RectTransform rect = imageObject.GetComponent<RectTransform>();
            rect.anchorMin = new Vector2(0f, 1f);
            rect.anchorMax = new Vector2(0f, 1f);
            rect.pivot = new Vector2(0f, 1f);
            rect.anchoredPosition = position;
            rect.sizeDelta = size;

            Image image = imageObject.GetComponent<Image>();
            image.color = color;
            image.raycastTarget = false;
            return image;
        }

        private static Text CreatePanelText(
            RectTransform parent,
            string objectName,
            Font font,
            string initialText,
            Vector2 position,
            Vector2 size,
            int fontSize,
            FontStyle fontStyle,
            Color color)
        {
            GameObject textObject = new GameObject(objectName, typeof(RectTransform), typeof(Text));
            textObject.transform.SetParent(parent, false);

            RectTransform rect = textObject.GetComponent<RectTransform>();
            rect.anchorMin = new Vector2(0f, 1f);
            rect.anchorMax = new Vector2(0f, 1f);
            rect.pivot = new Vector2(0f, 1f);
            rect.anchoredPosition = position;
            rect.sizeDelta = size;

            Text text = textObject.GetComponent<Text>();
            text.font = font;
            text.text = initialText;
            text.fontSize = fontSize;
            text.fontStyle = fontStyle;
            text.color = color;
            text.alignment = TextAnchor.UpperLeft;
            text.horizontalOverflow = HorizontalWrapMode.Wrap;
            text.verticalOverflow = VerticalWrapMode.Overflow;
            text.raycastTarget = false;
            return text;
        }

        private static void AddPinRows(
            Transform board,
            string prefix,
            int pinCount,
            float rowOffset,
            float halfLength,
            Material pinMaterial)
        {
            for (int i = 0; i < pinCount; i++)
            {
                float x = Mathf.Lerp(-halfLength, halfLength, i / (float)(pinCount - 1));
                CreatePrimitive(PrimitiveType.Cube, $"{prefix}_PinA_{i + 1}", board, pinMaterial,
                    new Vector3(x, 0.012f, -rowOffset), new Vector3(0.008f, 0.012f, 0.008f));
                CreatePrimitive(PrimitiveType.Cube, $"{prefix}_PinB_{i + 1}", board, pinMaterial,
                    new Vector3(x, 0.012f, rowOffset), new Vector3(0.008f, 0.012f, 0.008f));
            }
        }

        private static void CreateWireSegment(
            Transform parent,
            string objectName,
            Material material,
            Vector3 start,
            Vector3 end)
        {
            Vector3 direction = end - start;
            if (direction.sqrMagnitude <= Mathf.Epsilon)
                throw new ArgumentException("Wire segment endpoints must be different.", nameof(end));

            CreatePrimitive(
                PrimitiveType.Cylinder,
                objectName,
                parent,
                material,
                (start + end) * 0.5f,
                new Vector3(0.004f, direction.magnitude * 0.5f, 0.004f),
                Quaternion.FromToRotation(Vector3.up, direction.normalized));
        }

        private static void BuildAntenna(Transform exterior, Material antennaMaterial, Material metalMaterial)
        {
            GameObject antenna = new GameObject("Antenna");
            antenna.transform.SetParent(exterior, false);

            CreatePrimitive(
                PrimitiveType.Cylinder,
                "Antenna_Base",
                antenna.transform,
                metalMaterial,
                new Vector3(-0.22f, 1.80f, -0.91f),
                new Vector3(0.11f, 0.055f, 0.11f));

            GameObject whip = CreatePrimitive(
                PrimitiveType.Cylinder,
                "AntennaWhip",
                antenna.transform,
                antennaMaterial,
                new Vector3(-0.22f, 2.18f, -0.91f),
                new Vector3(0.035f, 0.36f, 0.035f),
                Quaternion.Euler(12f, 0f, -10f));
            whip.transform.localPosition = new Vector3(-0.23f, 2.17f, -0.91f);

            CreatePrimitive(
                PrimitiveType.Sphere,
                "AntennaTip",
                antenna.transform,
                antennaMaterial,
                new Vector3(-0.29f, 2.52f, -0.84f),
                new Vector3(0.055f, 0.055f, 0.055f));
        }

        private static GameObject CreatePrimitive(
            PrimitiveType primitiveType,
            string objectName,
            Transform parent,
            Material material,
            Vector3 localPosition,
            Vector3 localScale,
            Quaternion? localRotation = null)
        {
            GameObject primitive = GameObject.CreatePrimitive(primitiveType);
            primitive.name = objectName;
            primitive.transform.SetParent(parent, false);
            primitive.transform.localPosition = localPosition;
            primitive.transform.localRotation = localRotation ?? Quaternion.identity;
            primitive.transform.localScale = localScale;

            Renderer renderer = primitive.GetComponent<Renderer>();
            if (renderer != null)
                renderer.sharedMaterial = material;

            return primitive;
        }

        private static GameObject FindUniquePrototypeRoot(Scene scene)
        {
            if (!scene.IsValid() || scene.path != ScenePath)
                throw new InvalidOperationException("The SmartCollar simulator scene could not be opened.");

            GameObject prototypeRoot = null;
            int rootCount = 0;
            foreach (GameObject root in scene.GetRootGameObjects())
            {
                if (root.name != RootName)
                    continue;

                prototypeRoot = root;
                rootCount++;
            }

            if (rootCount != 1 || prototypeRoot == null)
                throw new InvalidOperationException("Expected exactly one SmartCollarPrototype scene root.");

            return prototypeRoot;
        }

        private static void ValidateNoMissingScripts(GameObject root)
        {
            Transform[] transforms = root.GetComponentsInChildren<Transform>(true);
            for (int i = 0; i < transforms.Length; i++)
            {
                int missingScriptCount =
                    GameObjectUtility.GetMonoBehavioursWithMissingScriptCount(transforms[i].gameObject);
                Require(
                    missingScriptCount == 0,
                    "Found " + missingScriptCount + " missing MonoBehaviour script(s) on " +
                    transforms[i].name + ".");
            }
        }

        private static void Require(bool condition, string message)
        {
            if (!condition)
                throw new InvalidOperationException("SmartCollar electronics validation failed: " + message);
        }

        private static Material GetOrCreateLitMaterial(
            string assetPath,
            Color baseColor,
            float metallic,
            float smoothness)
        {
            Material material = AssetDatabase.LoadAssetAtPath<Material>(assetPath);
            if (material == null)
            {
                Shader shader = Shader.Find("Universal Render Pipeline/Lit");
                if (shader == null)
                    shader = Shader.Find("Standard");
                if (shader == null)
                    throw new InvalidOperationException("No usable Lit or Standard shader was found.");

                material = new Material(shader);
                AssetDatabase.CreateAsset(material, assetPath);
            }

            if (material.HasProperty("_BaseColor") && material.GetColor("_BaseColor") != baseColor)
                material.SetColor("_BaseColor", baseColor);
            if (material.HasProperty("_Color") && material.GetColor("_Color") != baseColor)
                material.SetColor("_Color", baseColor);
            if (material.HasProperty("_Metallic") &&
                !Mathf.Approximately(material.GetFloat("_Metallic"), metallic))
                material.SetFloat("_Metallic", metallic);
            if (material.HasProperty("_Smoothness") &&
                !Mathf.Approximately(material.GetFloat("_Smoothness"), smoothness))
                material.SetFloat("_Smoothness", smoothness);
            if (material.HasProperty("_Glossiness") &&
                !Mathf.Approximately(material.GetFloat("_Glossiness"), smoothness))
                material.SetFloat("_Glossiness", smoothness);

            EditorUtility.SetDirty(material);
            return material;
        }
    }
}
