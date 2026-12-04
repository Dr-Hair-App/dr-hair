# Dr Hair Flutter app

## Run against the local API

Start the backend with `cd ../backend && npm run dev`. This runs Wrangler on port `8787` in the isolated testing environment, using the testing D1/R2/KV resources and the Shiprocket simulator.

```bash
# USB-connected Android device; reverse forwards device localhost to this computer
adb reverse tcp:8787 tcp:8787
flutter run --dart-define=APP_ENV=testing

# Android emulator (the same reverse tunnel can be used)
adb reverse tcp:8787 tcp:8787
flutter run --dart-define=APP_ENV=testing
```

Testing builds load the bundled `assets/env.testing` file. To target a deployed testing Worker instead of local Wrangler, override it with `--dart-define=DRHAIR_BACKEND_URL=https://<testing-worker>.workers.dev`. Production builds continue to use the configured `.env` or `https://api.drhairindia.com` fallback; `DRHAIR_BACKEND_URL` remains available for explicit build-time overrides.

## API documentation

The canonical OpenAPI contract is in `../backend/docs/openapi.yaml` and is served by the backend at `/api/openapi.yaml` (interactive docs: `/api/docs`).

OTP verification returns the registered profile in the same response; restoring a session returns the profile in one request. Profile photos and progress-check-in photos travel with their domain save request as multipart form data, so each save uses one API call. The shared `SmartImageUploadService` prepares image uploads as WebP before network requests, reuses already prepared WebP files, and compresses batches with a bounded worker pool. Hair assessments keep answers and image paths in Hive and preserve picked originals in app-private storage; each scalp photo uses one request carrying one WebP, which is stored privately in R2 only after AI confirms it shows a scalp. Assessment submit sends questionnaire fields and saved canonical photo URLs only, without image files. Supported raster images are encoded as lossless WebP on-device; formats the Dart decoder cannot read are rasterized by the platform decoder and then encoded as lossless WebP. The backend validates image content and ownership before storage, and non-image clinical reports retain their source format under the private R2 root.

Password recovery uses the registered email address and Resend; it never sends reset codes to phone numbers. Password signup keeps phone verification over the configured SMS provider and separately verifies the email address. Configure provider credentials only in the backend's non-production environment and use a mailbox/phone you control for any manual delivery check. Automated tests use injected provider doubles and send no OTPs. Never place Resend credentials in Flutter build defines or client code.
