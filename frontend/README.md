# SmartCollar frontend

Flutter application for Android and web, with email OTP sign-in and password
recovery.

## Run in Microsoft Edge

Start the backend with CORS allowing `http://127.0.0.1:7357`, then run from
this directory:

```powershell
flutter run -d edge --web-hostname 127.0.0.1 --web-port 7357 --dart-define=SMARTCOLLAR_API_BASE_URL=http://localhost:8080
```

The backend API URL is centralized in `lib/core/config/app_config.dart`.
Override it at run or build time with `SMARTCOLLAR_API_BASE_URL`.

For an Android emulator, the host computer is usually reached at
`http://10.0.2.2:8080`; pass that as the API URL instead. Android may block
unencrypted HTTP, so use HTTPS or a deliberately configured debug-only
cleartext policy when testing against a local HTTP backend. Do not enable
cleartext traffic globally for release builds.

## Authentication flow

- The home screen links to login and registration.
- Registration sends email, password, full name, and optional phone number.
  The backend returns a profile only; the user must then sign in.
- Password login starts a short-lived email verification challenge. The app
  installs a bearer access token only after the code is verified, and keeps that
  token only in the in-memory `AuthSession`; it is not logged or persisted.
- Password recovery uses a separate email challenge and one-time reset
  authorization. Passwords and OTP codes are not stored by the frontend.
- Signing out clears the in-memory token and profile.
- `AuthApiClient` uses an injectable `package:http` client. UI-facing failures
  are mapped to safe messages rather than displaying raw server responses.

No persistent token storage is currently implemented. Web in-memory sessions
end when the app is reloaded; Android app restarts also require signing in
again. Access tokens are stateless and remain valid until their configured
expiration, including after a password reset; the current backend has no
refresh-token or access-token revocation mechanism.

## Backend email configuration

The backend sends sign-in and password-recovery codes through SMTP. Configure
these environment variables in the backend process; do not put real values in
source files or commit them:

- `SMTP_HOST`, `SMTP_PORT` (default `587`)
- `SMTP_USERNAME`, `SMTP_PASSWORD`
- `SMTP_SENDER_EMAIL`
- `SMTP_AUTH` (default `true`)
- `SMTP_STARTTLS` and `SMTP_STARTTLS_REQUIRED` (default `true`)
- `SMARTCOLLAR_OTP_PEPPER` (a randomly generated secret of at least 32 bytes)

The backend defaults to five-minute OTP expiry, five failed attempts, and a
60-second resend cooldown. Configure a separate high-entropy pepper for each
environment and protect it like other application secrets. If SMTP or the
pepper is missing, authentication and recovery fail safely; the API does not
return an OTP or claim that a message was delivered.

## Farm management

After signing in, use **Manage farms** to view farms associated with the
authenticated account, register a farm, or open its details. Farm results are
loaded from the backend in pages; use **Load more farms** to request additional
results.

The frontend uses `GET /api/farms?page=0&size=20`,
`GET /api/farms/{farmId}`, and `POST /api/farms`. Requests use the existing
in-memory access token as a bearer token. No farm data or access token is
persisted by this milestone. Farm deletion, membership management, and animal
management are not implemented.

## Livestock monitoring

After signing in, choose **Monitor livestock** to select a farm, view its
collars and animals, and inspect each collar's latest telemetry reading. The
dashboard displays persisted backend readings and the backend-reported data
origin (`SIMULATED` or `PHYSICAL`); it does not display Unity's local simulated
sensor values. Historical animal identity comes from the assignment recorded
with each reading, while collar cards show the current assignment.

A reading is labelled stale when its measurement time is at least 15 minutes
old. Override this positive whole-minute threshold at build or run time with
`--dart-define=SMARTCOLLAR_TELEMETRY_STALE_AFTER_MINUTES=15`. The dashboard
refreshes only the selected collar's latest reading every 30 seconds while the
monitoring route is visible and the app is resumed. Override this positive
interval in seconds with
`--dart-define=SMARTCOLLAR_MONITORING_REFRESH_INTERVAL_SECONDS=30`. Manual
refresh remains available; farms, collars, and animals are not periodically
polled. The dashboard stops polling when covered by another route, backgrounded,
or disposed.

The history panel lets you select a date and time range and loads persisted
readings in pages. Temperature, activity, battery, LoRa RSSI, and GPS
coordinates are charted only from values returned by the backend; missing
values are not interpolated. Each historical reading shows its own animal
assignment and data origin rather than borrowing the collar's current
assignment.
No telemetry reading means device connection status is unknown, not that the
collar is offline. Herd Guardian risk indicators are sourced separately from
the backend; Unity's local simulator flags are not Herd Guardian detections.

For collars marked `SIMULATED`, the dashboard separately displays the latest
queue-health report received from the Unity simulator. It is not a live gateway
connection check: if the simulator cannot reach the backend, the report and
queue counts remain last-known and current connectivity is unknown. A report is
labelled stale after two minutes by default; configure the positive whole-minute
threshold with
`--dart-define=SMARTCOLLAR_SIMULATOR_STATUS_STALE_AFTER_MINUTES=2`. The Unity
simulator protects its local telemetry queue with Windows DPAPI. Other Unity
build targets fail closed until an equivalent platform secure-storage provider
is implemented. This integration is simulated and does not claim tested LoRa
hardware.
