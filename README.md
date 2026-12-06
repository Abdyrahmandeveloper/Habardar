# Demirýol

Turkmenistan railway (`railway.gov.tm`) companion app: search trains, follow seat
availability, set a ticket alarm that actually rings, and keep your bookings in
one place. Flutter 3.x + Riverpod.

> This is an **unofficial** client. Tickets are sold and paid for on
> `railway.gov.tm`; the app never accepts payments or stores card data.

## Features

- SMS (OTP) sign-in to `railway.gov.tm`, session persisted in the OS cookie jar.
- Route search with Turkmen calendar, wagon class filter and live seat counts.
- **Ticket alarm**: browser-independent local notification on a high-importance
  `bilet_alarm_v1` channel, custom alarm tone (`assets/sounds/alarm.wav`),
  vibration pattern and full-screen intent. While a tracker runs, an Android
  `dataSync` foreground service (`MonitorService`) keeps the monitor isolate
  alive when the app is backgrounded.
- Seat map selection, multiple passengers (one seat per passenger), booking
  draft, extras (bedding / Wi-Fi / hygiene) and external payment hand-off.
- Ticket list with status badges and a QR code sheet.
- Saved passengers (add / delete) stored in `flutter_secure_storage`.
- Settings persisted with `shared_preferences`: theme mode, language and alerts.
- Turkmen / Russian / English UI for the main navigation, home, settings and
  ticket surfaces (`lib/core/app_localizations.dart`).
- Privacy policy, terms of use and data-deletion screens bundled in-app.

## Layout

```
lib/
  core/        failure & result types, stations, localizations
  models/      API DTOs (booking, tickets, passengers, monitor)
  providers/   Riverpod notifiers (session, monitor, passengers, tickets, settings)
  screens/     UI: home, trains, tickets, profile, sign-in, seat/passenger/booking
  services/
    demiryol_api_service.dart        backend contract (+ optional capabilities)
    direct_railway/                  direct railway.gov.tm RSC client
    live_demiryol_api_service.dart   FastAPI proxy client (--dart-define)
    alert_service.dart               notifications + looping alarm tone
    monitor_foreground_service.dart  Android foreground-service bridge
android/app/src/main/kotlin/tm/demiryol/app/
  MainActivity.kt     method channel `demiryol/monitor`
  MonitorService.kt   foreground service with persistent notification
assets/
  sounds/alarm.wav    alarm tone (also mirrored to res/raw/alarm.wav)
  legal/*.md          in-app legal documents
```

## Run

```bash
flutter pub get
flutter run                      # direct railway.gov.tm mode
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000   # proxy mode
```

Android 13+ asks for notification permission the first time you start a
tracker. The alarm cannot fire if notifications are blocked.

## Verify

```bash
flutter analyze
flutter test
```

## Release

- App id: `tm.demiryol.app`, version from `pubspec.yaml` (`1.4.0+14`).
- Signing: create `android/key.properties` (git-ignored) with `storePassword`,
  `keyPassword`, `keyAlias`, `storeFile`. Without it the release build falls
  back to the debug key so local builds still work; such an APK cannot be
  uploaded to Play.
- CI (`.github/workflows/build_apk.yml`) runs `flutter analyze` + `flutter test`,
  then builds the release APK and an unsigned iOS build. Optional secrets:
  `ANDROID_KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`.

## Scraper fragility

`railway.gov.tm` is a Next.js app driven by RSC payloads and Server Action ids.
The ids and user agent can be overridden at build time without touching code:

```bash
flutter build apk --release \
  --dart-define=RAILWAY_REQUEST_OTP_ACTION=<id> \
  --dart-define=RAILWAY_VERIFY_OTP_ACTION=<id> \
  --dart-define=RAILWAY_SAVE_PASSENGER_ACTION=<id> \
  --dart-define=RAILWAY_USER_AGENT=<ua>
```

The login URL is derived from the current date (never a hardcoded day), and an
unrecognised/empty response now produces an explicit failure instead of a fake
success, so a site change surfaces as a readable error.

## Known gaps

- **Booking is local**: `DirectRailwayApiService.bookTicket` records a `pending`
  reservation on the device; the final reservation/payment still happens on
  `railway.gov.tm` in the browser. There is no server-side payment
  verification, so a ticket stays `pending` until that is implemented against a
  booking-capable backend.
- **No guest browsing**: the railway requires a session before it returns train
  or seat data, so the app cannot show schedules without signing in.
- Background monitoring is best-effort: the foreground service keeps the process
  alive, but aggressive OEM battery managers can still stop it. A push-based
  backend would be the robust answer.
- Localization covers the main surfaces; some secondary screens still use
  Turkmen strings.
- Only configuration-level crash visibility (debug logs); no analytics SDK.

## Security

Nothing secret belongs in this repository. See `docs/SECURITY.md` for the
incident procedure (key rotation and git-history purge) and the list of files
that must never be committed.
