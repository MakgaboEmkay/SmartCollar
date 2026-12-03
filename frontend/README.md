# SmartCollar frontend

Flutter application for Android and web, with email OTP sign-in and password
recovery.

## Run in Microsoft Edge

Start the backend with CORS allowing `http://127.0.0.1:7357`, then run from
this directory:

```powershell
dart run tool/generate_firebase_web_config.dart
flutter run -d edge --web-hostname 127.0.0.1 --web-port 7357 --dart-define-from-file=firebase.local.json --dart-define=SMARTCOLLAR_API_BASE_URL=http://localhost:8080
```

The backend API URL is centralized in `lib/core/config/app_config.dart`.
Override it at run or build time with `SMARTCOLLAR_API_BASE_URL`.

For an Android emulator, the host computer is usually reached at
`http://10.0.2.2:8080`; pass that as the API URL instead. Android may block
unencrypted HTTP, so use HTTPS or a deliberately configured debug-only
cleartext policy when testing against a local HTTP backend. Do not enable
cleartext traffic globally for release builds.

## Android Firebase development and debug builds

From this directory, run or build Android with the local Firebase Dart defines
in `firebase.local.json`. It contains local client settings for the registered
platforms and is excluded from Git:

```powershell
flutter run -d <android-device> --dart-define-from-file=firebase.local.json
flutter build apk --debug --dart-define-from-file=firebase.local.json
```

Keep `firebase.local.json` local. Do not add the Google Services Gradle plugin;
the app initializes Firebase from `FirebaseOptions` at runtime.

## Web Firebase development and release builds

From this directory, generate the ignored service-worker configuration before
each Web run or build. The generator reads `firebase.local.json`, validates the
required Web settings, and writes `web/firebase-messaging-config.js`. That file
is loaded by both `index.html` and `firebase-messaging-sw.js`; it is copied into
the Web output and is not committed.

Use the Microsoft Edge commands above for local development.

For a production build:

```powershell
dart run tool/generate_firebase_web_config.dart
flutter build web --release --dart-define-from-file=firebase.local.json
```

The generated Firebase client settings are included in browser-delivered
assets; keep server credentials out of the config. Web push requires a
registered Firebase Web app, its VAPID key, notification permission, and
HTTPS in deployment (localhost is suitable for local development).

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

## SmartResponse push notifications

Push delivery is an opt-in extension of the existing in-app SmartResponse
alerts. The backend sends generic alert text and identifiers only; the app
loads alert details through the authenticated API. Firebase API acceptance is
recorded as `SUBMITTED`, not as handset delivery. `RECEIVED` and `OPENED`
statuses are client-reported observations and are not proof that a person saw
or acted on an alert. FCM installation IDs (FIDs) are registered with the
backend, encrypted at rest, and never written to application logs.
Logout waits briefly for backend device deactivation before clearing the local
session. If the request fails, only the user/device IDs are queued locally and
retried when that same user next authenticates; the FID itself is not queued.

The backend keeps push disabled unless configured. To enable registration and
dispatch, configure these backend environment variables outside source control:

- `SMARTCOLLAR_FCM_ENABLED=true`
- `SMARTCOLLAR_FCM_REGISTRATION_TARGET_ENCRYPTION_KEY_BASE64`: Base64 encoding
  of a randomly generated 32-byte key. Keep it stable and backed up securely;
  changing it prevents decrypting existing registrations.
- `SMARTCOLLAR_FCM_FIREBASE_ADMIN_ENABLED=true` to enable provider sends.
- `SMARTCOLLAR_FCM_PROJECT_ID` for the Firebase project.
- Firebase Admin credentials from Application Default Credentials, or set
  `SMARTCOLLAR_FCM_CREDENTIALS_LOCATION` to a protected external service
  account file. Never put service-account JSON in this repository or frontend.

The Flutter Firebase options are public client configuration, not server
credentials. Supply the `SMARTCOLLAR_FIREBASE_*` Dart defines documented in
`lib/core/config/firebase_runtime_options.dart` for the platform being built.
Push is unavailable when these options are absent.

Platform setup remains deployment-specific:

- **Android:** configure the Firebase Android app and notification permission.
  The manifest opts in to FID registration. Test on a configured device; an
  emulator may not have Google Play services.
- **Web:** generate the service-worker configuration and build with the local
  Dart defines as described above. Background notification taps open the app
  with alert identifiers, which are validated through the authenticated API
  before navigation. Do not put Admin credentials there.
- **iOS:** configure the Firebase iOS app and bundle ID, enable Push
  Notifications and Background Modes in the Xcode target, and upload an APNs
  authentication key to Firebase. The client waits up to ten seconds for an
  APNs token before registering its FID. iOS setup and delivery require Xcode
  and Apple/Firebase credentials.

No live Firebase delivery test is part of the automated test suite. Tests use
a mocked provider. Device-level setup and actual receipt depend on the
Firebase project, APNs configuration, VAPID key, and platform-specific
credentials. Notification preferences are currently per-device opt-in; a
farm-specific SmartResponse push preference and contact-consent workflow have
not been implemented. SmartCare reminders remain separate from this alert
delivery path.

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
