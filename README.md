# zinwe-member

**Zinwe**, the member app (`io.zinwe.app`), and the **shared Flutter packages** that both Zinwe apps use.
The owner and manager app, **Zinwe Business** (`io.zinwe.business`), lives in
[zinwe-business](https://github.com/zinwe/zinwe-business) and consumes the packages from this repo by tag.

```
zinwe-member/
├─ pubspec.yaml              pub workspace root (one resolution, one pubspec.lock)
├─ analysis_options.yaml     shared lint rules (strict casts/inference/raw types)
├─ app/                      the Zinwe member app: its screens and navigation only
│  ├─ lib/main.dart
│  ├─ lib/src/               app.dart, router.dart, routes.dart, data.dart, screens/, platform/ (links, Play update)
│  ├─ assets/brand/          zinwe-mark.png (launcher icon + sign-in mark)
│  └─ android/               Kotlin DSL Gradle, flavours dev/prod
├─ packages/
│  ├─ zinwe_api/             pure Dart: dio client, interceptors, typed errors, models, endpoints
│  ├─ zinwe_core/            environment/flavours, secure token store, session, sign-in, notice + version gates,
│  │                         live client (lib/src/live, fake server in lib/testing.dart), router (go_router),
│  │                         encrypted offline store + sync engine + outbox (lib/src/store),
│  │                         Drive uploads through the server route (lib/src/files)
│  ├─ zinwe_ui/              design tokens, theme, base widgets
│  └─ zinwe_features/        shared feature screens: chat (MB9a/b), tasks and the Day board (MB10a/b, MB27), files
│                            on the phone (MB11) over the store
└─ tools/
   ├─ check.ps1              format + analyze + test everything (-Build for APKs)
   └─ copy-firebase.ps1      copy google-services.json from the vault into the flavours
```

Rules (from the SOP `controller/sops/development/coders/mobile-app.md`):
anything both apps need goes in `packages/`, never copied into one app; app folders hold only that app's screens and navigation.

## Requirements

- Flutter **3.50.1** (Dart 3.14), e.g. `C:\flutter\bin` on `PATH`.
- Android SDK with platform 36, build-tools 36 and NDK 28.2.13676358; `ANDROID_HOME` set (e.g. `C:\Android\sdk`).
- JDK 17+ (Android Studio's JBR is fine).

## Run and build

```powershell
flutter pub get                       # at the repo root: resolves the whole workspace
cd app
flutter run --flavor dev              # "Zinwe Dev", io.zinwe.app.dev, dev backend
flutter run --flavor prod             # "Zinwe",     io.zinwe.app,     prod backend
flutter build apk --debug --flavor dev
flutter build appbundle --release --flavor prod   # Play upload (needs the upload key, below)
```

| Flavour | Application ID | Label | API |
|---|---|---|---|
| `dev` | `io.zinwe.app.dev` | Zinwe Dev | `https://dev.backend.zinwe.io` |
| `prod` | `io.zinwe.app` | Zinwe | `https://prod.backend.zinwe.io` |

Dev and prod install side by side. The Dart side reads the flavour from Flutter's `appFlavor`
(`zinwe_core` `AppEnvironment.load`); anything that is not `prod` is treated as dev.

Local backend (dev flavour only; prod ignores it):

```powershell
flutter run --flavor dev --dart-define=ZINWE_API_BASE_URL=http://10.0.2.2:8000
```

## Checks (format / analyze / test everything)

```powershell
.\tools\check.ps1          # dart format --set-exit-if-changed, analyze (fatal infos), tests
.\tools\check.ps1 -Build   # ...plus debug APKs for dev and prod, one after the other
.\tools\check.ps1 -Fix     # format instead of failing on formatting
.\tools\check.ps1 -Release # ...plus a prod release APK and the permissions aapt2 reads from it
```

Every run also checks the main `AndroidManifest.xml` (what release builds get) for the INTERNET permission and the
backup rules: debug and profile builds add INTERNET on their own, so a gap there only shows on a release.

Per package by hand: `dart analyze` / `dart test` in `packages/zinwe_api` (pure Dart),
`flutter analyze` / `flutter test` in the others and in `app/`.

Models in `zinwe_api` use json_serializable; the generated `*.g.dart` files are committed. After changing a model:

```powershell
cd packages\zinwe_api
dart run build_runner build
```

## Shared packages: versions and tags

All packages share one version line. A change to `packages/` is released as a **tag `core-vX.Y.Z`** on this repo
(version in each package `pubspec.yaml` = `X.Y.Z`, plus a CHANGELOG entry). zinwe-business pins that tag:

```yaml
dependencies:
  zinwe_core:
    git:
      url: https://github.com/zinwe/zinwe-member.git
      path: packages/zinwe_core
      ref: core-v0.1.0
```

zinwe-business also lists the same git refs under `dependency_overrides`, because a shared package's path dependency
on another shared package (e.g. `zinwe_core` → `../zinwe_api`) resolves as "git at <commit>" and would clash with the
direct tag (see zinwe-business README).

Flow: change in `zinwe-member/packages/` → tests pass → bump versions + CHANGELOG → tag `core-vX.Y.Z` → push the tag →
bump every `ref:` in zinwe-business. Never edit shared code inside zinwe-business. For day-to-day work on both repos at
once, zinwe-business has a `pubspec_overrides.yaml` that points at `../zinwe-member/packages/*` (see its README).

Direct dependency versions are pinned exactly (see `PACKAGES.md`); zinwe-business pins the same versions.

## Firebase

`google-services.json` is **never committed** (gitignored). The Gradle build applies the google-services plugin only
when `app/android/app/src/<flavour>/google-services.json` exists, so builds work without it; a flavour without its
file only logs a warning.

To turn Firebase on locally, copy the files from the vault (`..\.claude\vault\firebase\`, next to this repo):

```powershell
.\tools\copy-firebase.ps1                     # both flavours, default names
.\tools\copy-firebase.ps1 -DevFile <name>.json -ProdFile <name>.json
```

Default vault names: `google-services-io.zinwe.app.dev.json` (dev) and `google-services-io.zinwe.app.json` (prod).
The script checks each file belongs to the right package ID and that the destination is gitignored, and never prints
the contents.

Push (MB6, `zinwe_core/lib/src/push`): the app overrides `pushMessagingProvider` with `FirebasePushMessaging()`.
Without a `google-services.json` the build still runs: `init()` answers false, push reads "unavailable" and the live
channel carries everything. Channels, the lock-screen text and the Business Approve / Decline actions are drawn by
zinwe_core's own Android plugin (`io.zinwe.core`), so both apps get them by depending on the package.

## Signing

Play App Signing is on; we sign uploads with the **upload key**, which lives in `.claude\vault\` (never in a repo).
Create `app/android/key.properties` (gitignored) to sign release builds:

```properties
storeFile=D:\\Programming\\zinwe\\.claude\\vault\\<upload key file>
storePassword=...
keyAlias=...
keyPassword=...
```

Without `key.properties` a release build **fails**, so a debug-signed prod build can't slip out to testers. For a
local-only release build (e.g. `check.ps1 -Release`), ask for the debug key on purpose:
`$env:ZINWE_ALLOW_DEBUG_SIGNING='true'` for `flutter build` (or `-PallowDebugSigning=true` with Gradle itself). The build log always
says which key signed a release.

## Security notes

- Tokens (`zm_…` member token) are kept only in `flutter_secure_storage` (Android Keystore) behind `TokenStore`;
  never logged, never in widget state. Live tickets are never logged either; the live client reports internal
  faults through a callback with no payloads.
- The install id and the offline store's file name and 256-bit key are in the same secure storage
  (`KeyValueStore`). The store itself (tasks, chat lines, the live cursor, the outbox) is one SQLCipher-format
  file (SQLite3 Multiple Ciphers) in the app's private folder; it is deleted with its key on sign-out, on any
  401 session code and on a cold start with no token. A Secret card's value is never stored (§6.1). If the
  cipher is missing the store runs in memory, never as a plain file.
- Nothing is backed up or moved to a new phone: `android:allowBackup="false"` + `fullBackupContent="false"`
  (API 23–30) and `dataExtractionRules` excluding every domain from cloud backup and device-to-device transfer
  (Android 12+). The secure-storage values could not be read on another phone anyway (their Keystore keys never
  move), so the member signs in again there.
- Live URLs: over an `https` API the app only uses `wss`/`https` live URLs on the API's own host (the ticket travels
  in them); anything else counts as a bad ticket answer.
- Links from the server open only when safe: `store_url` must be an `https` Google Play link and `notice_url` a path
  or an `https` page on the website; otherwise the app's own default opens.
- Android permissions are asked only when a feature needs them, with a one-line reason (none in A0).
- Files (MB11): the phone never holds a Google token. A photo or file goes to the company's Google Drive through
  the server's one-upload resumable session URL (BE-05, `https://www.googleapis.com/upload/` only); files open from
  a 15-minute ticket into the app's cache (cleared at sign-out) and another app shows them (open_filex). Pickers are
  the system ones, so the app has no storage or media permission (open_filex's are removed in the manifest). A
  direct chat, a private personal task and a new personal task take no phone files (DR7); `/drive` and the Google
  Drive tile attach files already in Drive by `file_ref`.

## Status

A1 in progress. Built from the OK'd member boards (Gate P, L58): sign-in (email, code, choose team), member
notice, Update Zinwe, Profile (partial: who, signed-in phones, notice, sign out). The live client runs while
signed in; push registers this phone and a tapped notification opens its screen; chats and tasks (shared screens
from zinwe_features) are reachable from the placeholder Home, with smart chips, voice notes, files on Google Drive,
the checklist and attachments. The Day board screen is in zinwe_features for Zinwe Business (MB27); the member
app has no Day board until a member board is in the Gate P log. Today, the bottom bar and Work come with A2. See
`CHANGELOG.md`.
