# SmartConnect Architecture and Resilience

## Current implementation boundary

The current end-to-end SmartConnect path includes the Unity simulator, a backend-registered software-simulated gateway, the existing per-collar device credentials, and authenticated Flutter Monitoring controls. Gateway registration and collar assignments are farm-scoped server records; each device credential still authorizes only its original collar. This is a software integration path only. No physical collar firmware, LoRa radio, physical gateway, actuator, or radio link has been tested.

```text
Unity simulated snapshot (one integration per collar)
  -> protected, restart-recoverable per-collar queue
     (stable event UUID and original measuredAt)
  -> POST /api/device/v1/telemetry/batches
     Authorization: Device <credentialId>.<secret>
  -> server resolves collar and farm from the credential
  -> validated telemetry persistence and existing Herd Guardian processing

Per-collar queue status and rejected-event details
  -> POST /api/device/v1/simulator/health
     gatewayId is checked against the credential's collar assignment
  -> simulated_gateway_health and gateway-scoped aggregates
  -> GET /api/farms/{farmId}/collars/{collarId}/simulator/health
  -> authenticated Flutter Monitoring status panel

Farmer retry command (OWNER/ADMIN)
  -> POST /api/farms/{farmId}/simulated-gateways/{gatewayId}/collars/{collarId}/rejected-events/{eventUuid}/retry
  -> next authenticated device health check returns the command
  -> Unity persists the command, retries the original reading, and acknowledges

Test-only local event
  -> persisted in the encrypted per-collar local queue before response
  -> software-only response abstraction; no physical siren
  -> POST /api/device/v1/simulator/local-events
     -> server record remains distinct from Herd Guardian detections and alerts
```

The backend assigns data origin from the registered collar. The simulator does not submit collar, farm, or data-origin IDs. Its synthetic LoRa RSSI is schema/demo data, not a radio measurement.

## Offline telemetry lifecycle

- Each simulated snapshot is serialized before upload with an event UUID and original UTC measurement time.
- On Windows, each local queue is protected with the current user's DPAPI and saved using revisioned temporary/backup snapshots. Startup recovers the highest valid snapshot; existing plaintext queue files are encrypted on load. Unsupported targets fail closed.
- The queue has a hard maximum of 100,000 retained events. At capacity, a new event is refused and an explicit dashboard error is shown; queued events are not overwritten. The simulator cannot guarantee retention of readings generated while the queue is full.
- Upload batches contain at most 100 events. Network, temporary service, and authentication failures leave events queued. Backoff is capped at 60 seconds with randomized jitter.
- The backend validates each event and uses the existing per-collar event UUID uniqueness to make retries safe. `ACCEPTED` and `DUPLICATE` results are removed from the local queue only after the queue update is saved. Missing or rejected results are retained with a bounded diagnostic.
- Rejected events are not retried automatically. OWNER/ADMIN users can review safe reason codes in Monitoring and request an explicit retry. The command is scoped to the registered farm, gateway, collar, and event; Unity acknowledges it only after saving the local retry state.
- The protected queue persists the last confirmed successful sync time. Queue health reports include the oldest retained measurement time and last confirmed sync time. These timestamps originate on the simulator and can be affected by its clock; `lastReportedAt` is the backend's own report time.
- Each software-simulated collar connection keeps its own queue and uses its own original device credential. Multi-collar configuration uses distinct `SMARTCOLLAR_DEVICE_CREDENTIAL_ID_COLLAR_01` / `SMARTCOLLAR_DEVICE_CREDENTIAL_SECRET_COLLAR_01` pairs, incrementing the suffix per collar. Gateway ID is shared; backend assignment checks keep every device credential within its assigned farm and collar.
- Optional local event generation is disabled by default and explicitly test-only. It uses simulated critical sample states only, derives a stable event UUID from the telemetry event, and records the original sample timestamp. Local software-response history is durable and idempotent. Local events do not become Herd Guardian detections, notifications, or diagnoses.

## Authentication and farm scope

The device credential is provisioned for one existing collar and farm. The stored credential is hashed by the backend, supports expiry/revocation, and is used only for device routes. Unity does not use a farmer JWT at runtime. The user-facing health read route uses the farmer's existing bearer-token and farm authorization.

The gateway registry is explicitly `SOFTWARE_SIMULATED`; it is not an identity for physical LoRa equipment. Every telemetry or local-event request still uses the assigned collar's existing `Device <credentialId>.<secret>` authorization. The backend enforces same-farm assignments, active simulated collars, OWNER/ADMIN registry and retry access, and per-collar event ownership. Do not share a credential between collar connections.

## Flutter visibility

Monitoring reads persisted telemetry and backend-accepted gateway health. For simulated collars it presents gateway identity/type, reported connectivity freshness, connected-collar count, pending/rejected queues, oldest pending measurement, last successful sync, local test-event count, synchronization failures, and retryable rejected readings. Retry controls are supplied only when the backend grants the role capability; backend authorization remains authoritative. Missing or stale reports mean connectivity is unknown, not proof that a simulator is offline. Physical collars do not receive simulator status.

## Herd Guardian and SmartResponse boundary

Accepted telemetry enters the existing backend ingestion and Herd Guardian pipeline. Unity has no inbound Herd Guardian alert feed and does not run an offline clinical or predictive evaluator. The separate `SIMULATOR_TEST_ONLY` local-event path is test data and never claims a confirmed backend notification. Its response is an interface with a durable software implementation; it does not drive hardware. No real-world detection or emergency response is claimed.

A future local gateway should consume authenticated, persisted alert commands through a durable idempotent inbox and route them to a separately tested actuator adapter. It must not infer diagnoses from telemetry or ML scores, and it must define alert expiry, acknowledgement, replay protection, power-loss recovery, and safe behavior when the backend is unreachable before being connected to hardware.

## LoRa and South African regulatory considerations

No operating frequency, bandwidth, transmit power, duty-cycle limit, antenna gain, or LoRaWAN configuration is selected by this project. A deployment must verify the then-current South African frequency allocation, applicable licence or exemption conditions, equipment type-approval requirements, and antenna/EIRP constraints for the exact radio and deployment before enabling RF transmission. Do not copy a frequency or power setting from another region.

Regulatory starting points:

- [ICASA services](https://www.icasa.org.za/pages/our-services) describes ICASA's radio-frequency spectrum management responsibility.
- [ICASA licensing](https://www.icasa.org.za/pages/licensing) describes licensing responsibilities.
- [ICASA type approval](https://www.icasa.org.za/pages/type-approval) describes approval requirements for radio equipment and possible exemptions.

These pages are pointers, not a determination that a specific module, band, or installation is authorized. Confirm the current applicable regulations and approvals with ICASA or qualified local regulatory counsel before field deployment.

## Remaining work before physical deployment

1. Select physical collar and gateway hardware and document identities, radio region, power budget, storage, clock behavior, and failure modes.
2. Keep the software registry separate from any physical gateway identity and establish a new least-privilege device protocol before using hardware.
3. Add a durable inbound real-alert command path and hardware-in-the-loop tests before any actuator integration.
4. Conduct RF, battery, outage/backfill, replay, power-loss, clock-skew, and field tests with approved equipment.

## Validation status

On 2026-12-03, Unity 6.6.11f1 compiled the simulator scripts and its SmartCollar Editor integration checks passed 18/18. The full backend suite passed 94 tests, and Flutter formatting changed no files, analysis reported no issues, and 142 tests passed.

The dedicated temporary-schema MySQL validation for Flyway V1–V13 passed with 1 test, 0 failures, 0 errors, and 0 skipped. The validation used its dedicated schema and did not modify the existing `smart_collar` database. These checks cover software simulation and mocked/editor integration only, not physical LoRa, siren, or hardware behavior.
