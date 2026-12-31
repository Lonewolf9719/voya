# VOYA

VOYA is an intercity bus search and booking app for Zambia. Passengers find trips between Zambian cities, book seats, and travel with a signed QR ticket. Operators manage routes and bookings; conductors board passengers from a downloaded manifest.

## Features

- Search and book intercity trips, with seat selection and passenger NRC/ID
- Pay with MTN Mobile Money, Airtel Money, or Zamtel Kwacha, or choose cash at the station
- Signed QR tickets (Ed25519), plus PDF download and share
- Offline conductor boarding: scan a signed ticket against a cached trip manifest
- Push trip reminders and delay/departure alerts on Android and iOS
- Operator dashboard for schedules, bookings, and payouts
- In-app admin panel, and a React admin portal for users, operators, bookings, fees, and the assistant
- Per-seat booking fee in ZMW, with optional operator commission
- Travel assistant for search and booking questions
- Local cache when the device is offline

The app UI is English. Translation files for Bemba, Nyanja, Tonga, and Lozi are in the repo but are not enabled.

## Tech stack

- Flutter (Dart), Riverpod, go_router
- Supabase (Postgres, Auth, Edge Functions)
- Firebase Cloud Messaging
- React, TypeScript, Vite, and Tailwind CSS (admin portal)

## Run locally

The Flutter app and admin portal talk to a Supabase project. This repo does not load `.env` files; client config is compiled in. Names below are the settings to set. Do not commit secret values.

### Flutter app

Needs Flutter with Dart 3.3 or newer.

1. Set `supabaseUrl` and `supabaseAnonKey` in `lib/core/constants.dart`.
2. For Android push, place a Firebase `google-services.json` at `android/app/google-services.json`.
3. For iOS push, replace `ios/Runner/GoogleService-Info.plist` with the file from the Firebase console.

```bash
flutter pub get
flutter run
```

Push notifications run on Android and iOS only. Release Android builds also need `android/key.properties` (see `android/KEYSTORE.md`).

### Admin portal

```bash
cd admin-portal
npm install
npm run dev
```

Set `supabaseUrl` and `supabaseKey` in `admin-portal/src/lib/supabase.ts`. Sign in with an admin account.

### Backend

Schema is in `supabase/migrations`. Edge Functions read these secrets by name:

- `SUPABASE_URL`, `SUPABASE_ANON_KEY` or `SUPABASE_PUBLISHABLE_KEY`, `SUPABASE_SERVICE_ROLE_KEY`
- `ELICATE_API_KEY`, `ELICATE_PAY_WEBHOOK_SECRET`
- `TICKET_SIGNING_PRIVATE_KEY`, optional `TICKET_SIGNING_KEY_ID`
- `FCM_SERVICE_ACCOUNT_JSON`
- `CRON_SECRET`
- `ASSISTANT_API_KEY`, optional `ASSISTANT_BASE_URL`, `ASSISTANT_MODEL`

## Tests

```bash
flutter test
```
