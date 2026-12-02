# Unity simulator backend setup

The Unity application sends **simulated** snapshots to the existing device endpoint:

`POST /api/device/v1/telemetry/batches`

It uses the backend's `Authorization: Device <credentialId>.<secret>` scheme. The backend determines collar identity and `SIMULATED` origin from the registered collar; the Unity payload does not send collar ID, farm ID, or origin. This transport does not provide physical LoRa connectivity.

The simulator also reports its retained queue counts to `POST /api/device/v1/simulator/health` using the same per-collar device credential. The farmer app reads the last accepted report from `GET /api/farms/{farmId}/collars/{collarId}/simulator/health`. These reports are explicitly `UNITY_SIMULATED`, not a physical gateway registration or radio-health signal. A report that stops updating means current connectivity is unknown; it does not prove that the simulator or collar is offline.

## Provision a simulator device

An OWNER or ADMIN must use the existing farmer-authenticated API to:

1. Create a collar with `collarType: "SIMULATED"` (optionally provide its existing animal ID).
2. Provision a device credential for that collar with `POST /api/farms/{farmId}/collars/{collarId}/device-credentials`.
3. Keep the one-time `credential` response private. It is returned as `credentialId.secret`; configure the ID and secret separately below.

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

The farmer JWT is only used for provisioning; Unity runtime does not read or send it. Do not write credentials to source files, scenes, prefabs, ScriptableObjects, project settings, or shell scripts.

## Start Unity with local credentials

Set the three `SMARTCOLLAR_*` variables in the same Windows environment that launches the Unity Editor. For example, run the provisioning commands above in PowerShell, then launch the project from that process (adjust the Unity installation path if needed):

```powershell
& "C:\Program Files\Unity\Hub\Editor\6000.6.11f1\Editor\Unity.exe" `
  -projectPath "C:\Users\kabelo\Desktop\SmartCollar\unity-simulation\SmartCollar3D"
```

For an existing Editor process, close it and reopen it from an environment that contains the variables. Remote backend URLs must use HTTPS; HTTP is accepted only for loopback development addresses such as `http://localhost:8080`. Missing credentials leave the simulator running and queue readings locally with a non-sensitive dashboard message.

The dashboard continues to show simulated sensor values while offline. It also shows backend connectivity, device authentication, last successful upload, pending count and outcome counts. Its locally evaluated temperature, movement, battery, GPS, simulated-link and processor flags remain demo-only; they are not veterinary alerts or hardware observations.

Readings are saved under `Application.persistentDataPath` in `smartcollar-telemetry-queue.json`. On Windows Editor and Windows standalone builds the queue is protected with the current Windows user's DPAPI key; the queue fails closed on other build targets until a platform secure-storage implementation is provided. Existing plaintext queue files are encrypted when first loaded on Windows. Event UUIDs, original measurement timestamps and payloads remain stable across retries. Accepted and duplicate events are removed; rejected events remain in the protected queue for review and are not automatically resent. The simulator reports the number retained and the rejected subset only when it can reach the backend. Treat queue data as sensitive and do not share the queue file.

The simulated LoRa signal percentage is mapped to a synthetic RSSI value only to populate the existing backend schema. It is not a radio measurement.

## SmartResponse and local siren boundary

The backend persists in-app notifications and queues SMS/voice-call escalation jobs. Provider delivery is reported only after a provider confirms it. No SMS or voice provider is configured in this project.

`LocalSmartResponseSimulator` accepts an explicit alert command containing an existing alert ID, severity, and idempotency key. It demonstrates how a local actuator can apply and clear response state without depending on an internet request at actuation time. It is a simulation-only boundary: it does not generate alerts, play a siren, contact hardware, or receive commands from the backend. Its deduplication state is in-memory and is not durable across Unity restarts.

The current Unity telemetry simulator has no inbound alert feed or offline Herd Guardian evaluator. Therefore, autonomous offline alert detection and durable local siren operation require a future local gateway implementation that receives authenticated real alert evidence, persists commands, and provides a physical actuator adapter. No physical LoRa, gateway, siren, SMS, or telephone-call delivery has been tested.

## Editor validation

After Unity finishes importing scripts, run **SmartCollar > Build Exterior Prototype** only when you want to regenerate the SmartCollar prefab and simulator scene. The **SmartCollar > Backend > Run Integration Tests** menu runs the mocked telemetry and simulated response checks without contacting the backend. The existing batch builder also rebuilds and validates the prefab/scene, then runs the same mocked checks.
