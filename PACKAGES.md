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

## Added in A1 slot 2 (MB5a, MB5b, MB8, L75)

| Package | Version | Where | Why |
|---|---|---|---|
| drift | 2.36.0 | zinwe_core | the offline store (specs/v20.md §6.1–6.4): typed tables, transactions (events + cursor together), watch queries for screens |
| drift_dev | 2.36.0 | zinwe_core (dev) | drift code generation (`schema.g.dart` committed) |
| build_runner | 2.17.1 | zinwe_core (dev) | runs drift_dev (same pin as zinwe_api) |
| sqlite3 | 3.9.3 | zinwe_core | the SQLite drift runs on. Its build hook ships the native library; the root pubspec of each app sets `hooks: user_defines: sqlite3: source: sqlite3mc` (SQLite3 Multiple Ciphers), used in its **SQLCipher 4 scheme** with a 256-bit key from the Keystore. A direct dependency because `encryptSetup` checks the cipher on the raw connection |
| path_provider | 2.1.7 | zinwe_core | the app's private support folder for the store file |
| connectivity_plus | 7.3.2 | zinwe_core | L75(1): a network change calls `LiveRuntime.wake()` (core §3.10) and runs the outbox |

Expected by the task but **not** added: **sqlcipher_flutter_libs**. Its last release (0.7.0+eol) is an end-of-life
stub since package:sqlite3 3.0 moved native libraries to build hooks; the supported way to get SQLCipher-format
encryption is the `sqlite3mc` hook source above (package:sqlite3 3.9.3 has no `sqlcipher4` source). The file is
still SQLCipher 4 format (AES-256, HMAC-SHA512 per page); `test/store/store_keeper_test.dart` checks the header is
not plain SQLite and that `sqlite3mc_config('cipher')` is `sqlcipher`. **zinwe-business must keep the same
`hooks:` block** in its own pubspec (done on its `v2/mob-core`), or its store finds no cipher and runs in memory.

Not added, on purpose:
- **web_socket_channel**: the live client (MB4) uses `dart:io` `WebSocket` directly (Android only, one less
  package); the socket sits behind `LiveDeps`, so swapping is one file (`io_live_deps.dart`).
- **shared_preferences**: the install id and the store's file name + key use the existing
  `flutter_secure_storage` through `KeyValueStore`. The live cursor moved into the encrypted store (MB5a), written
  in the same transaction as the events it follows.
- **uuid**: the install id is a v4 UUID from `Random.secure()` (`uuidV4()` in zinwe_core).

Gradle plugin: `com.google.gms.google-services` 4.6.0 (applied only when a `google-services.json` exists).

## Added in A1 slot 4 (MB9b, MB10b, MB11)

| Package | Version | Where | Why |
|---|---|---|---|
| file_picker | 13.6.3 | zinwe_features | MB11: the system file picker for "Files" on the attach sheet (no storage permission) |
| image_picker | 1.2.4 | zinwe_features | MB11: the camera intent and the system photo picker (`pickMultipleMedia`, up to 10) |
| just_audio | 0.10.6 | zinwe_features | MB9b: voice notes at 1× / 1.5× / 2× (C46) |
| open_filex | 5.0.0 | zinwe_features | MB10b: opens a fetched file in another app through its FileProvider |
| path_provider | 2.1.7 | zinwe_features | same pin as zinwe_core; the cache folder for uploads waiting and opened files |

**open_filex adds permissions** the app does not need: `READ_EXTERNAL_STORAGE` (maxSdk 32) and `READ_MEDIA_IMAGES` /
`_VIDEO` / `_AUDIO`. The member app removes them in `app/android/app/src/main/AndroidManifest.xml` with
`tools:node="remove"` (files open from the app's own cache, which its FileProvider `cache-path` covers).
**zinwe-business must do the same** in its own manifest when it takes core-v0.4.0. None of the other four adds a
permission; the Camera tile needs `<queries>` for `android.media.action.IMAGE_CAPTURE` (added in the app).

## Added later (roadmap "Packages we use")

| Need | Package | Step |
|---|---|---|
| Live updates (v1.7 channel) | web_socket_channel | not needed: `dart:io` WebSocket (MB4) |
| Offline chat, messages waiting to send | drift (SQLite) | A1 (added, MB5a/MB5b) |
| Push notifications | firebase_core, firebase_messaging, flutter_local_notifications | A1 |
| Device name / OS for sign-in `ClientInfo` | device_info_plus | A1 (added, MB2) |
| Fingerprint before a Secret card shows | local_auth | A2 |
| Share from WhatsApp and other apps | receive_sharing_intent | A2 |
| Voice notes | record, just_audio | just_audio added (MB9b, playing); record with A2 |
| Voice to text | speech_to_text | A2 |
| Home-screen voice widget | home_widget (+ Kotlin Jetpack Glance part) | A2 |
| Files and photos | file_picker, image_picker, open_filex | A1 (added, MB10b/MB11) |
| Crashes and usage | firebase_crashlytics, posthog_flutter | A1 |
| App updates | in_app_update | A2 (added early, MB7) |
