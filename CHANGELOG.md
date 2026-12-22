# Changelog

Shared packages (`packages/*`) are released together as tag `core-vX.Y.Z`.
The member app has its own version in `app/pubspec.yaml`.

## Unreleased (next tag core-v0.2.0) · app 0.1.0+1 · 2026-12-22 (A1 slot 2: MB5a, MB5b, MB8, L75)

- `zinwe_core` MB5a, the offline store (specs/v20.md §6.1–6.3): one encrypted drift database per signed-in
  session (SQLite3 Multiple Ciphers in its SQLCipher 4 scheme; file name and 256-bit key in the Keystore, never
  backed up), wiped on sign-out, on every 401 session code / refused live ticket and on a cold start signed out;
  in memory only when no cipher is available. Tables per §6.2 (kv, conversations, lines, pending_lines, tasks,
  placements, task_lines, read_marks, outbox, seen_events, drafts) and the keep rules (200 lines per chat, 30
  days, done tasks 30 days, tombstones 90 days). `SyncEngine`: full load (open + done walks, chats, admin
  thread), live events applied by core R2 (tasks by `rev` with tombstones, chat by envelope `at`, deleted lines
  never return, read marks forward only, C45 admin delete), `fetch: true` reloads kept across a kill,
  `changed_since` walks (tasks C31–C37; 400 → full load), a 48 h gap → resync, a reload marker written with the
  cursor so a kill mid-reload reloads at the next start, dedupe of the last 500 event ids across runs. The live
  cursor moved from secure storage into the store (one-time migration of `zinwe.<app>.live.cursor`) and is
  written in the same transaction as its events (`HeldCursorDeps`; `LiveCursorStore` / `PersistedCursorDeps`
  removed).
- `zinwe_core` MB5b, the outbox (§6.4): chat lines in order per chat with `client_ref`, task create with
  `client_id`, personal edits with `if_rev` (409 `conflict` → "Changed on another device"), actions and task
  thread lines read before a retry (not idempotent); backoff 2 … 60 s, 429 `retry_after`, 24 h → failed "Tap to
  retry", 401 / 403 consent / 426 stop and keep; `undo` is never queued. Each op is marked before its request
  goes out, so an app killed mid-request reads first after the restart.
- `zinwe_core` L75(1): connectivity_plus; a network change with a way out calls `LiveRuntime.wake()` and runs the
  outbox (closes the a1a #14 gap).
- `zinwe_api`: `*Json` twins of the task and member chat calls (the store keeps the server's JSON as sent);
  `TaskPage.taskJson`.
- `zinwe_ui` MB8 (app ChatThread / Tasks / AddTask boards): `ZinweChatBubble` (mine / theirs, sending, "Not sent
  · Tap to retry", "Seen" / "Seen by N" per L43, edited, deleted, reply quote), `ZinweAvatar`, `ZinweDatePill`,
  `ZinweTaskCard` (open with 44 checkbox target; done with "Undo m:ss" or a lock), `ZinwePill`,
  `ZinweSectionHeader`, `ZinweSheet` + `showZinweSheet`, the "Done · Undo" toast (`showZinweUndoToast`, L2, 3 s),
  `ZinweOfflineBanner`; empty state in the board look (orange-tint circle, orange set-up button); app tokens
  (`faint`, `doneSurface`, `accentOnInk`, `scrim`, bubble / sheet / toast radii, `ZinweShadows`, chat / card /
  pill / section / toast type).

- Review a1b fixes (store, sync, outbox): the store fills over REST whatever the live channel says (nothing
  loaded yet → full load; live off / REST fallback → `changed_since` walk on start, foreground and when the channel
  goes off); the MB4 cursor migration also marks a full load; an `unsure` op stays `unsure` until a read shows where
  it stands (only a connection that never opened, `NetworkError.beforeSend`, counts as not sent); ops on one task
  go in order and a queued edit's `if_rev` follows the `rev` the op before it returned; lost-answer checks count
  only this member's own rows (activity words `step_done` / `finished` / …, a ticked step, `done_at`; chat lines by
  echoed `client_ref`, else own id + trimmed text above the chat's matched floor, paging back); a full load never
  tombstones a row the outbox wrote during the walk; REST copies use the stored server offset; chats sort by last
  line; task ops past 24 h go with a notice; the 48 h gap counts from the last server contact; a Keystore read
  failure or a passing open error keeps the file (memory for this run); store logs carry a type and a code only;
  the open/wipe chain survives a failed step; a batch that cannot be written resyncs; a disposed outbox sends
  nothing more; WAL checked for plaintext while open.

## A1 slot 1 · 2026-12-10 (A1: MB1, MB2, MB4, MB7, A0.3 TODOs)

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
  - Known gap (closed in slot 2, L75): no connectivity plugin yet, so a network change did not call
    `LiveRuntime.wake()`.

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
