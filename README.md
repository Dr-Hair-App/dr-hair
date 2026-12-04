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

The canonical OpenAPI contract is in `../backend/docs/openapi.yaml` and is served by the backend at `/api/openapi.yaml` (interactive docs: `/api/docs`). Flutter integration notes are in [API_DOCUMENTATION.md](./API_DOCUMENTATION.md).

OTP verification returns the registered profile in the same response; restoring a session returns the profile in one request. Profile photos and progress-check-in photos travel with their domain save request as multipart form data, so each save uses one API call. Hair assessments keep answers and image paths in Hive, preserve picked originals in app-private storage, and submit answers plus prepared photos together as one multipart `/hair-tests/submit_form` request. The app losslessly converts supported formats that exceed Cloudflare Images' 20 MiB input limit or may not be supported by the Worker binding. For other phone formats, it rasterizes to PNG natively, then encodes the pixels losslessly as WebP. Smaller supported files are converted losslessly by the backend. Every new image object is validated and converted before it is written to private or public R2. The backend returns the saved assessment result in the same response when AI generation succeeds or uses its fallback.

Password recovery uses the registered email address and Resend; it never sends reset codes to phone numbers. Password signup keeps phone verification over the configured SMS provider and separately verifies the email address. Configure provider credentials only in the backend's non-production environment and use a mailbox/phone you control for any manual delivery check. Automated tests use injected provider doubles and send no OTPs. Never place Resend credentials in Flutter build defines or client code.
