# Unity simulator backend setup

The Unity application sends **simulated** snapshots through the existing per-collar device endpoint:

`POST /api/device/v1/telemetry/batches`

It uses the backend's `Authorization: Device <credentialId>.<secret>` scheme. The backend determines collar identity and `SIMULATED` origin from the registered collar; the Unity payload does not send collar ID, farm ID, or origin. This transport does not provide physical LoRa connectivity. The separate backend registry describes a **software simulated gateway**, not physical equipment.

The simulator also reports per-collar queue details, rejected-reading reason codes, synchronization failures, local test-event counts, and retry acknowledgements to `POST /api/device/v1/simulator/health` using that same collar credential. For registered gateway assignments, the backend validates the shared gateway ID against the authenticated collar. Farmers read the aggregate status from `GET /api/farms/{farmId}/collars/{collarId}/simulator/health`. The response distinguishes `UNITY_SIMULATED` and `SOFTWARE_SIMULATED` from physical equipment. A report that stops updating means connectivity is unknown; it does not prove that the simulator or collar is offline.

## Provision simulator collars and a software gateway

An OWNER or ADMIN must use the existing farmer-authenticated API to:

1. Create a collar with `collarType: "SIMULATED"` (optionally provide its existing animal ID).
2. Provision a device credential for that collar with `POST /api/farms/{farmId}/collars/{collarId}/device-credentials`.
3. Keep each one-time `credential` response private. It is returned as `credentialId.secret`; configure each ID and secret separately below.
4. Register the software gateway and assign all collars to it with `POST /api/farms/{farmId}/simulated-gateways`. The request is `{ "name": "Unity test gateway", "collarIds": [<collar IDs>] }`. Save the returned `gatewayId`; it is not a device secret.

For example, after setting `SMARTCOLLAR_FARMER_JWT` from a secure local source, PowerShell can create a collar and provision a credential without printing the one-time response:

```powershell
$baseUrl = "http://localhost:8080"
$farmId = Read-Host "Farm ID"
$headers = @{ Authorization = "Bearer $env:SMARTCOLLAR_FARMER_JWT" }
$collar = Invoke-RestMethod -Method Post `
  -Uri "$baseUrl/api/farms/$farmId/collars" `
  -Headers $headers -ContentType "application/json" `
  -Body '{"collarType":"SIMULATED","name":"Unity simulator"}'

$provisioned = Invoke-RestMethod -Method Post `
  -Uri "$baseUrl/api/farms/$farmId/collars/$($collar.id)/device-credentials" `
  -Headers $headers -ContentType "application/json" -Body '{}'
$credentialParts = $provisioned.credential.Split([char[]]@('.'), 2)
$env:SMARTCOLLAR_API_BASE_URL = $baseUrl
$env:SMARTCOLLAR_DEVICE_CREDENTIAL_ID = $provisioned.credentialId
$env:SMARTCOLLAR_DEVICE_CREDENTIAL_SECRET = $credentialParts[1]
Remove-Variable provisioned, credentialParts, headers
```

The farmer JWT is only used for provisioning; Unity runtime does not read or send it. The simulated gateway ID is shared by assigned collar integrations, but every collar uses its own device credential. Do not write credentials to source files, scenes, prefabs, ScriptableObjects, project settings, or shell scripts.

## Start Unity with local credentials

Set the API URL, registered gateway ID, and device credential environment variables in the same Windows environment that launches Unity. A single-collar configuration uses `SMARTCOLLAR_DEVICE_CREDENTIAL_ID` and `SMARTCOLLAR_DEVICE_CREDENTIAL_SECRET`. A multi-collar gateway needs one `TelemetryBackendIntegration` per collar and a manager list containing those components; configure a separate `..._COLLAR_01`, `..._COLLAR_02`, etc. credential ID/secret pair for each connection. Each connection uses a separate durable local queue. The server-side registry remains the source of truth for farm association.

For example, after provisioning and registration in a secure local process, set `SMARTCOLLAR_SIMULATED_GATEWAY_ID` and the relevant per-collar values without writing them into project assets, then launch Unity from that process:

```powershell
& "C:\Program Files\Unity\Hub\Editor\6000.6.11f1\Editor\Unity.exe" `
  -projectPath "C:\Users\kabelo\Desktop\SmartCollar\unity-simulation\SmartCollar3D"
```

For an existing Editor process, close it and reopen it from an environment that contains the variables. Remote backend URLs must use HTTPS; HTTP is accepted only for loopback development addresses such as `http://localhost:8080`. Missing credentials leave the simulator running and queue readings locally with a non-sensitive dashboard message.

The dashboard continues to show simulated sensor values while offline. It also shows backend/device authentication state, queue outcomes, gateway identity, local test-event count, and synchronization failures. The Flutter Monitoring panel displays aggregate gateway status and provides OWNER/ADMIN-only retry controls for eligible rejected readings. Retry commands are persisted and returned to the relevant collar only through its authenticated health report. Sensor values and local events remain demo-only; they are not veterinary alerts or hardware observations.

Readings are saved under `Application.persistentDataPath`. Windows Editor and standalone queues use the current user's DPAPI key and recover the highest valid primary, temporary, or backup snapshot; unsupported targets fail closed. Existing plaintext queues are encrypted when first loaded on Windows. Event UUIDs, original measurement timestamps, and payloads remain stable across retries. Each queue retains at most 100,000 telemetry readings. Accepted and duplicate telemetry is removed after the response is safely saved. Rejected readings remain protected and are not resent automatically. Health reports retain up to 1,000 rejection details per collar and mark when the report is partial. Retry commands and their acknowledgements are persisted so a restart does not lose the retry state. Treat queue data as sensitive and do not share queue files.

Uploads use batches of at most 100 events and an exponential retry delay capped at 60 seconds with randomized jitter. The queue is bounded, but readings generated while it is full cannot be retained. Rejected events are excluded from normal batches until explicitly returned to the retry queue.

The simulated LoRa signal percentage is mapped to a synthetic RSSI value only to populate the existing backend schema. It is not a radio measurement. The status panel's connected-collar figure means recent authenticated software reports, not a radio link or physical gateway heartbeat.

## Local test events and response

The optional `enableTestOnlyLocalEventGeneration` setting is disabled by default. When enabled for a test, a simulated critical sample can produce a deterministic `SIMULATOR_TEST_ONLY` event with the source sample's original timestamp. The local event is durably stored before a software-only response is activated, then synchronized with the backend under the collar's existing credential. Repeated event processing and local activation are deduplicated. These records are distinct from Herd Guardian detections and backend notifications; they are not diagnoses or evidence of real-world predator detection.

The `ISimulatedGatewayResponse` interface separates the response from any future driver. Its current implementation only persists simulated active/acknowledged state. It does not play audio or control a physical siren.

## SmartResponse and local siren boundary

The backend persists in-app notifications and queues SMS/voice-call escalation jobs. Provider delivery is reported only after a provider confirms it. No SMS or voice provider is configured in this project.

`LocalSmartResponseSimulator` remains a separate demonstration for existing alert commands. The new gateway local-response abstraction stores only test-event response state and remains separate from the alert/detection model.

No authenticated inbound Herd Guardian alert feed, physical LoRa gateway, siren, SMS, or telephone-call delivery is implemented or field-tested. No physical emergency response is claimed.

## Editor validation

After Unity finishes importing scripts, run **SmartCollar > Build Exterior Prototype** only when you want to regenerate the SmartCollar prefab and simulator scene. The **SmartCollar > Backend > Run Integration Tests** menu runs the mocked telemetry, queue recovery, multi-collar configuration, retry-command, and simulated local-event checks without contacting the backend. Do not close an already-running Unity Editor solely for validation without permission.

Validation on 2026-12-03 used Unity 6.6.11f1: scripts compiled and all 18 SmartCollar Editor checks passed. The full backend suite passed 94 tests; Flutter formatting made no changes, analysis reported no issues, and 142 tests passed. The dedicated MySQL temporary-schema validation for Flyway V1–V13 passed with 1 test, 0 failures, 0 errors, and 0 skipped. The validation used its dedicated schema and did not modify the existing `smart_collar` database. This validates only the software simulator and test integration; no physical LoRa gateway, siren, or hardware was exercised.
