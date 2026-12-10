# Changelog

Shared packages (`packages/*`) are released together as tag `core-vX.Y.Z`.
The member app has its own version in `app/pubspec.yaml`.

## Unreleased (next tag core-v0.2.0) · app 0.1.0+1 · 2026-12-10 (A1: MB1, MB2, MB4, MB7, A0.3 TODOs)

- `zinwe_api` (MB1): the member contract shapes of core §4–§7 and member-api §3 (sign-in steps, `SignedIn` /
  `choose` with `company` as a string or `{name}`, me, sessions, consent, chat, files F1–F7 incl. the F5
  thumbnail bytes, work, push, live) and the one task API, member-api T1–T5 / tasks §5, §7 (`TasksApi`: Task JSON
  v2 with `due`, `my_undo`, `board`, removal tombstones, `server_time`, `truncated`, place, attachments, the
  `task_chat_line` thread); error codes mapped to app states (`ApiProblem`: signed out by 401 code,
  consent_required / 4401, 426, 429 with `retry_after`); tokens and bodies are never logged. Not yet: H1
  (`/api/member/today/`, v1.8, shape still to define) and live event payload types (screens read them in MB9/MB10).
  The live config and long-poll calls go out once (`retry: false`): the live machine alone owns backoff.
- `zinwe_ui` (A0.3): Geist font (OFL) as the theme font; `ZinweCodeField` (6 digits, auto-submit) and
  `ZinweChoiceRow` (with `card: false` for rows inside one card).
- `zinwe_core`:
  - MB4 live client: a pure port of the web F1 state machine (ticket → ws → ready / replay / synced, cursor,
    dedupe of the last 500 ids, backoff, hb / server_time, long-poll fallback, close codes 4401/4403/4409/4426,
    pause / resume); `FakeLiveServer` for tests in `package:zinwe_core/testing.dart`; `IoLiveDeps` on dio +
    `dart:io` WebSocket; cursor saved per phone (`LiveCursorStore`).
  - MB2: device details + install id (`ClientInfo`), member sign-in flow (email → code → choose team), member
    notice gate (version 2026-10-22, L49), version gate (MB7), live runtime tied to session / notice / version /
    app lifecycle, router gates (update → splash → sign-in → notice → home), `signOutEverywhere`.
  - L54: Zinwe Business signs out on this phone only (no server call).
  - `AppEnvironment.webPage()` for website links (dev `dev.frontend.zinwe.io`, prod `zinwe.io`).
- App: sign-in (email, code with resend timer, choose team), member notice, Update Zinwe (in_app_update, store
  fallback), Profile (who is signed in, signed-in phones, member notice, sign-out sheet with "everywhere"),
  signed-in phones list (device name and last used only, L42; sign another phone out). Home is still a
  placeholder.
- Review fixes (a1a, 16 findings):
  - Member notice: a 403 / 4401 `consent_required` always reads `me` again, so a notice that changed
    mid-session is accepted on the first tap; a cold start holds splash (and live) until the first notice check
    answers or 5 s pass.
  - The sign-in screen says why the server signed this phone out (app access off, removed, signed out elsewhere,
    60 days unused), the server's words first (core §3.13).
  - Sign-in never spins forever on a Keystore failure (plain error, device details read again); the install id
    falls back to an in-memory id while storage is blocked.
  - Live: a pause keeps a rate-limit hold, the 4429 hold, the backoff step and live-off's recheck (sign-out
    forgets them); over https only `wss`/`https` live URLs on the API host are used.
  - Links: `store_url` must be an `https` Play link, `notice_url` a website path or `https` page on its host.
  - "Last used" subtitles read as sentences ("Active now", "Last used 3 Dec").
  - Android (both apps): INTERNET in the main manifest (release builds had none), `dataExtractionRules` that
    exclude cloud backup and device transfer, release builds fail without `key.properties` unless
    asked for on purpose (`ZINWE_ALLOW_DEBUG_SIGNING=true` / `-PallowDebugSigning=true`); `check.ps1` checks the main manifest and, with `-Release`, a release APK's
    permissions (aapt2).
  - Known gap: no connectivity plugin yet, so a network change does not call `LiveRuntime.wake()`; a foreground
    or the 45 s ping reconnects.

## core-v0.1.0 · app 0.1.0+1 · 2026-12-05 (A0.3 scaffold)

- Pub workspace: `app/` + `packages/zinwe_api`, `zinwe_core`, `zinwe_ui`, `zinwe_features`; shared strict lints.
- `zinwe_api`: dio client with `X-Zinwe-App` (core §6), `Member` / `Token` auth, retries with backoff for GET/HEAD,
  typed `ApiError`s (426 → `UpdateRequiredError`, 401 → signed-out stream, 429 → `ThrottledError`);
  member sign-in, consent, me, sessions (core §4.1–4.5), app version (core §6), owner logout.
- `zinwe_core`: dev/prod environment from `appFlavor`, secure token store, Riverpod session controller,
  go_router with the signed-in / signed-out redirect.
- `zinwe_ui`: tokens (colours, type scale, spacing, radii), light theme, primary button, text field,
  empty / loading / error / offline views.
- `zinwe_features`: empty; chat, tasks and notes land in A1.
- App: flavours dev (`io.zinwe.app.dev`, "Zinwe Dev") and prod (`io.zinwe.app`, "Zinwe"), adaptive launcher icon,
  placeholder sign-in and home screens, optional google-services, release signing from `key.properties`.
