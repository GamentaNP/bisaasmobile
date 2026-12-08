# Firebase — what is actually provisioned

**Re-audited 2026-11-25.** One Firebase project, one Android config file, no
flavours and no Remote Config. This file replaces the two-project / three-
flavour setup it used to describe, which never matched the tree.

| Fact | Value |
|---|---|
| Project | **`love-mcq`** (single project for all environments; verified from `android/app/google-services.json`) |
| Android package | `com.beardbishwo.lovemcq` |
| Android config | `android/app/google-services.json` - **gitignored**, present on the founder's machine |
| iOS bundle | `com.beardbishwo.lovemcq` |
| iOS config | `ios/Runner/GoogleService-Info.plist` - gitignored, already referenced by the Runner target's Resources phase |
| Gradle plugin | applied **conditionally** when the config file exists (`android/app/build.gradle.kts:16`) |
| Services in use | Analytics, Crashlytics, Cloud Messaging, Realtime Database |
| **Not** in use | **Remote Config** - removed on purpose. It disagreed with the operator's flags; feature flags, maintenance and the min-version floor come from `GET /api/v1/app/config`. |

> **Never restore the old config.** The retired `bisaas-realtime-123` project
> config lived in untracked `.bak` files. Those files have been **deleted** and
> `*.bak` is gitignored. Do not bring them back: a `google-services.json` from
> that project would register the wrong app id and break push.

## Consequences of the config being gitignored

A fresh clone — and **every CI run** — has no Firebase config. That is
deliberate and handled:

- `lib/app/bootstrap.dart` short-circuits `Firebase.initializeApp()`; the app
  runs, and every local path (quiz, calculator, library, settings) works.
- Push registration, Analytics, Crashlytics and the RTDB battle path are
  disabled in that state. CI's device tests therefore assert the *graceful
  absence* path, not push delivery. Push must be verified on a machine that
  has the config file (the Redmi 6A run does).
- A release built without the config file is not publishable: push would be
  dead for every user. Check `android/app/google-services.json` exists before
  building a store artifact.

## Android registration (when the file must be regenerated)

1. Firebase Console → project `love-mcq` → Add app → Android →
   package `com.beardbishwo.lovemcq`.
2. The certificate fingerprints are registered in Firebase (Project settings →
   General → Android app): debug SHA-1 `55:52:be:…:07:9e` + SHA-256, and
   upload-key SHA-1 `48:2f:86:…:4d:a6` + SHA-256. The Android API key in Google
   Cloud is restricted to package `com.beardbishwo.lovemcq` with both SHA-1s.
   Play App Signing re-signs the artifact, so **also add the app-signing SHA-1
   and SHA-256 from Play Console once enrolled** — Google Sign-In fails on a
   Play-installed build without it.
3. Download `google-services.json` into `android/app/`. Do not commit it.
   The deploy workflow materialises it from the `GOOGLE_SERVICES_JSON` secret;
   refresh that secret whenever the file is re-downloaded.

## iOS registration

1. Add app → iOS → bundle `com.beardbishwo.lovemcq`.
2. Download `GoogleService-Info.plist` into `ios/Runner/`. It is **already in
   the Runner target's Resources build phase** (`project.pbxproj`), so no drag
   is needed — and the build fails closed if the file is missing rather than
   shipping an app whose Firebase never initializes.
3. `ios/Runner/Info.plist` declares the Google reversed-client-id scheme and
   Firebase's encoded app id (`app-1-7286222393-ios-…`) so sign-in callbacks
   return to the app.
4. Upload an APNs auth key (Cloud Messaging → iOS configuration). Without it,
   push to iOS silently fails. This needs the Apple Developer account, so iOS
   push and Sign in with Apple are both still blocked.

## Realtime Database rules (battle)

The authoritative, deployed rules live in the server repo at
`C:\laragon\www\bisaas\database.rules.json` (deny-by-default, lobby membership
required, validated chat/presence writes, no client writes to battle state).
Do not paste a simplified copy here — it drifted before and this section is not
the source of truth.

Clients authenticate to RTDB with a **server-minted custom token** from
`GET /api/v1/quiz/firebase-token` / the battle payload; they never sign in to
Firebase directly with a Google credential. Clients read their lobby; every
battle write comes from the server through the Admin SDK. A client that can
write to a lobby can fake a battle result.

## Verify

```bash
flutter pub get
# emulator, with the backend reachable over TLS
flutter run --dart-define=ENV=dev --dart-define=API_HOST=https://10.0.2.2

# on login, the app registers the device:
#   POST /api/v1/device-tokens {token, platform}
# then send a test push from Console → Engage → Cloud Messaging
```

A cleartext `http://` host will not connect at all — see `README.md`.
