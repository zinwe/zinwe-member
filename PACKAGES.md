# Packages

Versions are pinned exactly (SOP: "Versions are pinned in step A0"). Each package is checked for recent
maintenance before it is added. zinwe-business pins the **same** versions. Change a version here first,
release a `core-vX.Y.Z` tag, then follow in zinwe-business.

Toolchain: Flutter 3.50.1 · Dart 3.14.0 · AGP 9.3.1 · Kotlin 2.4.20 · Gradle 9.5.0 · compileSdk/targetSdk 36 · minSdk 24.

## In use (A0)

| Package | Version | Where | Why |
|---|---|---|---|
| material_ui | 1.12.0 | zinwe_ui, app | Material widgets (Flutter 3.47+ moved them out of `flutter/material.dart`) |
| flutter_riverpod | 3.5.0 | zinwe_core, app | state, session |
| go_router | 18.1.5 | zinwe_core, app | routes, signed-in / signed-out redirect |
| dio | 5.11.1 | zinwe_api (dev: zinwe_core tests) | HTTP client and interceptors |
| json_annotation | 4.12.0 | zinwe_api | model annotations |
| json_serializable | 6.15.2 | zinwe_api (dev) | model code generation (`*.g.dart` committed) |
| build_runner | 2.17.1 | zinwe_api (dev) | runs json_serializable |
| flutter_secure_storage | 11.2.0 | zinwe_core | sign-in token in the Android Keystore |
| package_info_plus | 10.2.2 | zinwe_core | version and build for `X-Zinwe-App` (not in the roadmap table; needed for core §6) |
| flutter_launcher_icons | 0.14.4 | app (dev) | adaptive launcher icon from the brand mark |
| flutter_lints | 6.0.0 | all (dev) | lint base (strict rules on top in `analysis_options.yaml`) |
| test | 1.32.0 | zinwe_api (dev) | pure Dart tests |

## Added in A1 (MB1–MB7)

| Package | Version | Where | Why |
|---|---|---|---|
| device_info_plus | 13.3.0 | zinwe_core | device name and Android version for the sign-in `ClientInfo` (core §4.1); the roadmap row below |
| in_app_update | 5.0.0 | app | MB7: Play's immediate update after a 426 / `update: required`; falls back to the store page |
| url_launcher | 6.3.3 | app | open the member notice page and the Play Store page (MB2 notice row, MB7 fallback) |
| dio | 5.11.1 | app (dev) | same pin as zinwe_api; app widget tests script HTTP answers with a `HttpClientAdapter` |

Not added, on purpose:
- **web_socket_channel**: the live client (MB4) uses `dart:io` `WebSocket` directly (Android only, one less
  package); the socket sits behind `LiveDeps`, so swapping is one file (`io_live_deps.dart`).
- **shared_preferences**: the live cursor and install id use the existing `flutter_secure_storage` through
  `KeyValueStore`; cursor writes are coalesced so the Keystore is not hit per event.
- **uuid**: the install id is a v4 UUID from `Random.secure()` (`uuidV4()` in zinwe_core).
- **drift**: offline chat lands with the chat milestone.
- **connectivity_plus**: not yet. Core §3.10 wants a reconnect at once on a network change
  (`LiveRuntime.wake()` exists and is tested); until the lead OKs a pin, a foreground or the 45 s idle ping
  reconnects (review a1a #14).

Gradle plugin: `com.google.gms.google-services` 4.6.0 (applied only when a `google-services.json` exists).

## Added later (roadmap "Packages we use")

| Need | Package | Step |
|---|---|---|
| Live updates (v1.7 channel) | web_socket_channel | not needed: `dart:io` WebSocket (MB4) |
| Offline chat, messages waiting to send | drift (SQLite) | A1 |
| Push notifications | firebase_core, firebase_messaging, flutter_local_notifications | A1 |
| Device name / OS for sign-in `ClientInfo` | device_info_plus | A1 (added, MB2) |
| Fingerprint before a Secret card shows | local_auth | A2 |
| Share from WhatsApp and other apps | receive_sharing_intent | A2 |
| Voice notes | record, just_audio | A2 |
| Voice to text | speech_to_text | A2 |
| Home-screen voice widget | home_widget (+ Kotlin Jetpack Glance part) | A2 |
| Files and photos | file_picker, image_picker, open_filex | A1/A2 |
| Crashes and usage | firebase_crashlytics, posthog_flutter | A1 |
| App updates | in_app_update | A2 (added early, MB7) |
