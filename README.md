# NumRiddle

NumRiddle is a Flutter codebreaker game with local solo play and server-backed Logic Guess duels.

## Run

```powershell
flutter pub get
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
flutter run
```

Set `API_BASE_URL` in the ignored `.env` to the backend origin, without `/api/v1`. For an Android phone on the same LAN, use `http://<PC-LAN-IP>:3000`; Android emulators use `http://10.0.2.2:3000`; Chrome on the PC uses `http://localhost:3000`. Debug Android builds allow cleartext HTTP for this local workflow only. This env file is bundled into the app and must contain public configuration only, never secrets.

Social sign-in links to the current guest profile so its identity, matches, and history are retained. Settings also supports signing into an already linked account; this revokes the current session after confirmation. Profile edits update the display name and private avatar stored in the backend. Google sign-in is currently configured for Android and iOS; Facebook supports the plugin's native and web targets.

## Provider Setup

- Google: register Android package `com.fineguy.numriddle` and the iOS bundle ID in Google Cloud/Firebase. Configure Android SHA fingerprints. Set `GOOGLE_SERVER_CLIENT_ID` to the Google Web OAuth client ID and `GOOGLE_CLIENT_ID` to the iOS client ID (or web client ID on web) in `.env`. Replace the reversed iOS client ID URL scheme in `ios/Runner/Info.plist`.
- Facebook: create an app in Meta for Developers, then set the public `FACEBOOK_APP_ID` in `.env`, replace the client token and `fb` URL scheme placeholders in Android `strings.xml`, Android manifest resources, and iOS `Info.plist`. Register Android key hashes and the iOS bundle ID with Meta.
- Backend: set `GOOGLE_OAUTH_CLIENT_ID` to the same Google Web OAuth client ID. Set `FACEBOOK_APP_ID` and `FACEBOOK_APP_SECRET` on the API service only. The Facebook app secret must never be added to Flutter or native app files.
- Database: apply the added `FACEBOOK` identity enum to the target database before deploying the linking API. Confirm the configured database target before running `pnpm exec prisma db push`.
