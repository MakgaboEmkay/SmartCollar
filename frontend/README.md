# SmartCollar frontend

Flutter application for Android and web, with email/password authentication.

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
- Login returns a bearer access token and safe user profile. The app keeps the
  token only in the in-memory `AuthSession`; it is not logged or persisted.
- Signing out clears the in-memory token and profile.
- `AuthApiClient` uses an injectable `package:http` client. UI-facing failures
  are mapped to safe messages rather than displaying raw server responses.

No persistent token storage is currently implemented. Web in-memory sessions
end when the app is reloaded; Android app restarts also require signing in
again. Choose a platform-appropriate secure persistence design before adding
“remember me” functionality.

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
