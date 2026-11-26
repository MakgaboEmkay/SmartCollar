# SmartCollar frontend

Flutter application foundation for Android and web.

## Run in Microsoft Edge

From this directory, run:

```powershell
flutter run -d edge --dart-define=SMARTCOLLAR_API_BASE_URL=http://localhost:8080
```

The API base URL is centralized in `lib/core/config/app_config.dart`. Override
it at build or run time with `SMARTCOLLAR_API_BASE_URL`; no API requests are
implemented in this foundation milestone.
