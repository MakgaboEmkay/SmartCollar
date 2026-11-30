using System;
using UnityEngine;
using UnityEngine.InputSystem;

namespace SmartCollar
{
    /// <summary>
    /// Orbits the simulator camera around the collar while keeping a safe distance from the model.
    /// </summary>
    [RequireComponent(typeof(Camera))]
    [DisallowMultipleComponent]
    public sealed class SmartCollarCameraOrbitController : MonoBehaviour
    {
        [SerializeField] private Transform orbitTarget;
        [SerializeField] private ComponentExplorerPanel informationPanel;
        [SerializeField] private CameraControlPanel cameraControlPanel;
        [SerializeField] private TelemetryDashboardPanel telemetryDashboard;
        [SerializeField] private Vector3 focusOffset = new Vector3(0f, 1.3f, 0f);
        [SerializeField, Min(0.01f)] private float orbitSensitivity = 0.18f;
        [SerializeField, Min(0.01f)] private float wheelZoomSpeed = 0.015f;
        [SerializeField, Min(0.01f)] private float minimumZoomDistance = 1.8f;
        [SerializeField, Min(0.1f)] private float maximumZoomDistance = 9f;
        [SerializeField, Range(-30f, 0f)] private float minimumPitch = -8f;
        [SerializeField, Range(1f, 89f)] private float maximumPitch = 78f;
        [SerializeField, Min(0.01f)] private float smoothingTime = 0.12f;
        [SerializeField, Min(0.01f)] private float rotationSmoothing = 12f;
        [SerializeField, Min(1f)] private float cameraClearance = 0.18f;
        [SerializeField, Min(0f)] private float modelClearancePadding = 0.12f;
        [SerializeField] private Vector3 resetPosition;
        [SerializeField] private Quaternion resetRotation = Quaternion.identity;
        [SerializeField] private bool hasResetPose;

        private const float DragThreshold = 5f;

        private Camera controlledCamera;
        private bool initialized;
        private bool pointerDown;
        private bool orbitDragging;
        private Vector2 pointerDownPosition;
        private Vector2 previousPointerPosition;
        private float modelClearanceRadius;
        private float resetYaw;
        private float resetPitch;
        private float resetDistance;
        private float targetYaw;
        private float targetPitch;
        private float targetDistance;
        private float currentYaw;
        private float currentPitch;
        private float currentDistance;
        private Vector3 positionVelocity;
        private Quaternion initialRotationOffset;
        private bool resetting;

        public Transform OrbitTarget => orbitTarget;
        public ComponentExplorerPanel InformationPanel => informationPanel;
        public CameraControlPanel CameraControls => cameraControlPanel;
        public TelemetryDashboardPanel TelemetryDashboard => telemetryDashboard;
        public float EffectiveMinimumZoomDistance => Mathf.Max(minimumZoomDistance, modelClearanceRadius);
        public float MaximumZoomDistance => maximumZoomDistance;
        public float TargetDistance => targetDistance;
        public float TargetYaw => targetYaw;
        public float TargetPitch => targetPitch;
        public float MinimumPitch => minimumPitch;
        public float MaximumPitch => maximumPitch;
        public float ResetDistance => resetDistance;
        public float ResetYaw => resetYaw;
        public float ResetPitch => resetPitch;
        public Vector3 ResetPosition => resetPosition;
        public Quaternion ResetRotation => resetRotation;

        public void Configure(
            Transform target,
            ComponentExplorerPanel panel,
            CameraControlPanel controls,
            TelemetryDashboardPanel dashboard)
        {
            if (target == null)
                throw new ArgumentNullException(nameof(target));
            if (panel == null)
                throw new ArgumentNullException(nameof(panel));
            if (controls == null)
                throw new ArgumentNullException(nameof(controls));
            if (dashboard == null)
                throw new ArgumentNullException(nameof(dashboard));

            orbitTarget = target;
            informationPanel = panel;
            cameraControlPanel = controls;
            telemetryDashboard = dashboard;
            controlledCamera = GetComponent<Camera>();
            if (controlledCamera == null)
                throw new InvalidOperationException("The SmartCollar orbit controller requires a Camera.");

            CacheModelClearanceRadius();
            if (maximumZoomDistance <= EffectiveMinimumZoomDistance)
                throw new InvalidOperationException(
                    "The maximum camera zoom distance must exceed the model's safe orbit radius.");

            CaptureResetPose();
            initialized = true;
        }

        public void OrbitBy(Vector2 pointerDelta)
        {
            if (!EnsureInitialized())
                return;

            targetYaw = Mathf.Repeat(targetYaw + pointerDelta.x * orbitSensitivity, 360f);
            targetPitch = Mathf.Clamp(
                targetPitch - pointerDelta.y * orbitSensitivity,
                minimumPitch,
                maximumPitch);
        }

        public void ZoomBy(float wheelDelta)
        {
            if (!EnsureInitialized())
                return;

            targetDistance = Mathf.Clamp(
                targetDistance - wheelDelta * wheelZoomSpeed,
                EffectiveMinimumZoomDistance,
                maximumZoomDistance);
        }

        public void ResetView()
        {
            if (!EnsureInitialized())
                return;

            targetYaw = resetYaw;
            targetPitch = resetPitch;
            targetDistance = resetDistance;
            resetting = true;
        }

        private void Awake()
        {
            controlledCamera = GetComponent<Camera>();
            if (!initialized && orbitTarget != null)
                InitializeFromStoredPose();
        }

        private void Update()
        {
            if (!EnsureInitialized())
                return;

            float deltaTime = Time.unscaledDeltaTime;
            if (resetting)
            {
                UpdateResetTransition(deltaTime);
                return;
            }

            ReadPointerInput();

            float rotationBlend = 1f - Mathf.Exp(-rotationSmoothing * deltaTime);
            currentYaw = Mathf.LerpAngle(currentYaw, targetYaw, rotationBlend);
            currentPitch = Mathf.Lerp(currentPitch, targetPitch, rotationBlend);
            currentDistance = Mathf.Lerp(currentDistance, targetDistance, rotationBlend);

            Vector3 focusPoint = GetFocusPoint();
            Vector3 orbitDirection = Quaternion.Euler(-currentPitch, currentYaw, 0f) * Vector3.forward;
            Vector3 desiredPosition = focusPoint + orbitDirection * currentDistance;
            transform.position = Vector3.SmoothDamp(
                transform.position,
                desiredPosition,
                ref positionVelocity,
                smoothingTime,
                Mathf.Infinity,
                deltaTime);
            KeepCameraOutsideModel(focusPoint);

            Quaternion lookRotation = Quaternion.LookRotation(focusPoint - transform.position, Vector3.up);
            Quaternion desiredRotation = lookRotation * initialRotationOffset;
            transform.rotation = Quaternion.Slerp(transform.rotation, desiredRotation, rotationBlend);
        }

        private void ReadPointerInput()
        {
            Mouse mouse = Mouse.current;
            if (mouse == null)
                return;

            Vector2 pointerPosition = mouse.position.ReadValue();
            if (mouse.leftButton.wasPressedThisFrame)
            {
                pointerDown = !IsPointerOverUi(pointerPosition);
                orbitDragging = false;
                pointerDownPosition = pointerPosition;
                previousPointerPosition = pointerPosition;
            }

            if (pointerDown && mouse.leftButton.isPressed)
            {
                bool justStartedDragging = false;
                if (!orbitDragging &&
                    (pointerPosition - pointerDownPosition).sqrMagnitude >= DragThreshold * DragThreshold)
                {
                    orbitDragging = true;
                    justStartedDragging = true;
                }

                if (orbitDragging)
                {
                    Vector2 delta = justStartedDragging
                        ? pointerPosition - pointerDownPosition
                        : pointerPosition - previousPointerPosition;
                    OrbitBy(delta);
                }

                previousPointerPosition = pointerPosition;
            }

            if (mouse.leftButton.wasReleasedThisFrame)
            {
                pointerDown = false;
                orbitDragging = false;
            }

            float wheelDelta = mouse.scroll.ReadValue().y;
            if (Mathf.Abs(wheelDelta) > Mathf.Epsilon && !IsPointerOverUi(pointerPosition))
                ZoomBy(wheelDelta);
        }

        public bool IsPointerOverUi(Vector2 screenPosition)
        {
            return (informationPanel != null && informationPanel.ContainsScreenPoint(screenPosition)) ||
                   (cameraControlPanel != null && cameraControlPanel.ContainsScreenPoint(screenPosition)) ||
                   (telemetryDashboard != null && telemetryDashboard.ContainsScreenPoint(screenPosition));
        }

        private void UpdateResetTransition(float deltaTime)
        {
            transform.position = Vector3.SmoothDamp(
                transform.position,
                resetPosition,
                ref positionVelocity,
                smoothingTime,
                Mathf.Infinity,
                deltaTime);
            float rotationBlend = 1f - Mathf.Exp(-rotationSmoothing * deltaTime);
            transform.rotation = Quaternion.Slerp(transform.rotation, resetRotation, rotationBlend);

            if ((transform.position - resetPosition).sqrMagnitude > 0.0004f ||
                Quaternion.Angle(transform.rotation, resetRotation) > 0.15f)
                return;

            transform.SetPositionAndRotation(resetPosition, resetRotation);
            positionVelocity = Vector3.zero;
            currentYaw = targetYaw;
            currentPitch = targetPitch;
            currentDistance = targetDistance;
            resetting = false;
        }

        private void CaptureResetPose()
        {
            resetPosition = transform.position;
            resetRotation = transform.rotation;
            hasResetPose = true;
            CalculateOrbitFromPosition(resetPosition, out resetYaw, out resetPitch, out resetDistance);
            resetDistance = Mathf.Clamp(
                resetDistance,
                EffectiveMinimumZoomDistance,
                maximumZoomDistance);
            targetYaw = currentYaw = resetYaw;
            targetPitch = currentPitch = resetPitch;
            targetDistance = currentDistance = resetDistance;

            Quaternion initialLookRotation = Quaternion.LookRotation(
                GetFocusPoint() - resetPosition,
                Vector3.up);
            initialRotationOffset = Quaternion.Inverse(initialLookRotation) * resetRotation;
        }

        private void InitializeFromStoredPose()
        {
            if (controlledCamera == null)
                controlledCamera = GetComponent<Camera>();
            if (controlledCamera == null)
            {
                Debug.LogError("SmartCollarCameraOrbitController: A Camera component is required.", this);
                return;
            }

            CacheModelClearanceRadius();
            if (maximumZoomDistance <= EffectiveMinimumZoomDistance)
            {
                Debug.LogError(
                    "SmartCollarCameraOrbitController: The maximum zoom distance is below the safe orbit radius.",
                    this);
                return;
            }

            if (!hasResetPose)
                CaptureResetPose();
            else
            {
                CalculateOrbitFromPosition(resetPosition, out resetYaw, out resetPitch, out resetDistance);
                resetDistance = Mathf.Clamp(
                    resetDistance,
                    EffectiveMinimumZoomDistance,
                    maximumZoomDistance);
                targetYaw = currentYaw = resetYaw;
                targetPitch = currentPitch = resetPitch;
                targetDistance = currentDistance = resetDistance;
                Quaternion initialLookRotation = Quaternion.LookRotation(
                    GetFocusPoint() - resetPosition,
                    Vector3.up);
                initialRotationOffset = Quaternion.Inverse(initialLookRotation) * resetRotation;
            }

            initialized = true;
        }

        private void CacheModelClearanceRadius()
        {
            Renderer[] renderers = orbitTarget.GetComponentsInChildren<Renderer>(true);
            if (renderers.Length == 0)
                throw new InvalidOperationException("The SmartCollar prototype has no renderers.");

            Vector3 focusPoint = GetFocusPoint();
            float furthestExtent = 0f;
            for (int i = 0; i < renderers.Length; i++)
            {
                Bounds bounds = renderers[i].bounds;
                for (int corner = 0; corner < 8; corner++)
                {
                    Vector3 point = bounds.center + Vector3.Scale(
                        bounds.extents,
                        new Vector3(
                            (corner & 1) == 0 ? -1f : 1f,
                            (corner & 2) == 0 ? -1f : 1f,
                            (corner & 4) == 0 ? -1f : 1f));
                    furthestExtent = Mathf.Max(furthestExtent, Vector3.Distance(focusPoint, point));
                }
            }

            modelClearanceRadius = furthestExtent + cameraClearance + modelClearancePadding;
        }

        private void KeepCameraOutsideModel(Vector3 focusPoint)
        {
            Vector3 offset = transform.position - focusPoint;
            float safeRadius = EffectiveMinimumZoomDistance;
            if (offset.sqrMagnitude >= safeRadius * safeRadius)
                return;

            Vector3 direction = offset.sqrMagnitude > Mathf.Epsilon
                ? offset.normalized
                : (resetPosition - GetFocusPoint()).normalized;
            transform.position = focusPoint + direction * safeRadius;
            positionVelocity = Vector3.zero;
        }

        private void CalculateOrbitFromPosition(
            Vector3 cameraPosition,
            out float yaw,
            out float pitch,
            out float distance)
        {
            Vector3 offset = cameraPosition - GetFocusPoint();
            distance = Mathf.Max(offset.magnitude, Mathf.Epsilon);
            yaw = Mathf.Atan2(offset.x, offset.z) * Mathf.Rad2Deg;
            pitch = Mathf.Asin(Mathf.Clamp(offset.y / distance, -1f, 1f)) * Mathf.Rad2Deg;
            pitch = Mathf.Clamp(pitch, minimumPitch, maximumPitch);
        }

        private Vector3 GetFocusPoint()
        {
            return orbitTarget != null ? orbitTarget.TransformPoint(focusOffset) : transform.position;
        }

        private bool EnsureInitialized()
        {
            if (initialized)
                return true;

            if (orbitTarget == null)
            {
                Debug.LogError("SmartCollarCameraOrbitController: The orbit target reference is missing.", this);
                enabled = false;
                return false;
            }

            InitializeFromStoredPose();
            return initialized;
        }
    }
}
