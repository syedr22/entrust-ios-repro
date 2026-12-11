# Entrust IDV SDK – iOS reproduction app

A minimal Flutter app that launches the Entrust IDV SDK (`entrust_idvsdk_flutter` **100.14.0**) with a pasted SDK token.
It has no backend and no app-specific code, so the same build can be run against any account.

It reproduces two behaviours we see on **iOS** that don't happen on **Android** with the same code:

1. **The SDK never appears when it is launched from a screen presented full-screen.** No callback
   (`onComplete`, `onUserExit`, `onError`) is received, so the app waits forever.
2. **The document preset (`DocumentFiltering`) is not applied.** The SDK shows "Choose your document"
   instead of opening the camera for the preset document.

## Versions

| | |
| --- | --- |
| Flutter | 3.35.7 |
| `entrust_idvsdk_flutter` / `_face_motion` | 100.14.0 (change both in `pubspec.yaml` to test another version) |
| iOS | 15.0 minimum (tested on iPhone 14 Plus, iOS 26.2) |
| Android | API 24 minimum (tested on Android 15) |

## Run it

```
flutter pub get
flutter run -d <device id>
```

On iOS, set your own signing team first: open `ios/Runner.xcworkspace` in Xcode → Runner target →
Signing & Capabilities → Team (and change the bundle identifier if needed).

## The app

**Home**
- **SDK token**: paste a fresh SDK token (they expire). Classic token for the market buttons, Studio token for the face check.
- **How to show the market screen (iOS)**:
  - *Like the YouTrip app* (default): SG opens inside the main Flutter screen; MY and AU open as a second Flutter
    screen that native iOS presents with `modalPresentationStyle = .fullScreen` from the window's root view controller
    (see `ios/Runner/AppDelegate.swift`).
  - *Always in the main screen* / *Always as a full-screen modal*: same for every market, to compare.
- **SG / MY / AU**: open that market's document list (Classic).
- **New device / re-enrolment face check**: opens a Studio launcher (full-screen modal unless "Always in the main screen").

**Market screen (Classic)**: one row per document, with the same preset the YouTrip app sends:

| Market | Document | Preset (`DocumentFiltering`) |
| --- | --- | --- |
| SG | NRIC (Singaporean / PR) | `include`: national identity card, `SGP` |
| SG | Pass holders (EP, S Pass, Work Permit…) | `include`: generic document `sg_pass`, `SGP` + `extend`: `GenericDocument` (2 pages) |
| MY | MyKad / MyTentera | `include`: national identity card, `MYS` |
| MY | MyPR | `include`: residence permit, `MYS` |
| MY | Foreign passport | `include`: passport, `MYS` |
| AU | Australian driver's licence | `include`: driving licence, `AUS` |
| AU | Passport | `include`: passport, `AUS` |

Tapping a row starts `ClassicParameters` with a `Document` step (NFC disabled) and, unless switched off, a
`FaceMotion` step. The log shows every start and callback with a timestamp; while waiting it counts seconds,
and "Give up" ends a run that never calls back.

## Test cases

iOS results for 1 and 2 match what we observed in the YouTrip app; the others are expected results to confirm.

| # | Steps | Android | iOS |
| --- | --- | --- | --- |
| 1 | "Like the YouTrip app" → **SG** → NRIC | Camera opens directly | SDK opens, but shows "Choose your document" |
| 2 | "Like the YouTrip app" → **MY** → MyKad (or **AU** → driver's licence) | Camera opens directly | SDK never appears; no callback, counter keeps running |
| 3 | "Always in the main screen" → **MY** → MyKad | Camera opens directly | SDK opens (with "Choose your document") |
| 4 | "Always as a full-screen modal" → **SG** → NRIC | Camera opens directly | SDK never appears |
| 5 | Face check (Studio), full-screen modal vs main screen | Opens | Compare: never appears vs opens |
| 6 | Complete a capture | Log shows `front=` / `back=` IDs | Compare the ID format |

## Getting an SDK token (YouTrip internal)

Run the YouTrip app (SIT) up to the identity check, then copy the `sdk-token` value from the
`/v3/me/kyc/onfido/applicant` response in the debug console. Tokens are valid for a limited time; get a new one if
the SDK reports an expired token. Do not share tokens.
