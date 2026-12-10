# Changelog

Shared packages (`packages/*`) are released together as tag `core-vX.Y.Z`.
The member app has its own version in `app/pubspec.yaml`.

## Unreleased (next tag core-v0.2.0) · app 0.1.0+1 · 2026-12-10 (A1: MB1, MB2, MB4, MB7, A0.3 TODOs)

- `zinwe_api` (MB1): every member contract shape (core §4–§7: sign-in steps, `SignedIn` / `choose` with
  `company` as a string or `{name}`, me, sessions, consent, chat, files, work, push, live), error codes mapped to
  app states (`ApiProblem`: signed out by 401 code, consent_required / 4401, 426, 429 with `retry_after`);
  tokens and bodies are never logged.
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
