# Changelog

Shared packages (`packages/*`) are released together as tag `core-vX.Y.Z`.
The member app has its own version in `app/pubspec.yaml`.

## Unreleased (next tag core-v0.4.0) · 2026-12-23 (A1 slot 4: MB9b, MB10b, MB11, L84)

Review a1d fixes (22 findings, `_v2/reports/wave16-mob-core-a1d.md`):

- `zinwe_core` MB11 uploads: a Cancel stops the PUT on the wire (`UploadAbort`, Dio cancel token) and a cancelled
  job is never said done, delivered or stored again; a waiting job is tried again on its own (2, 4 … 60 s while
  signed in), when the app comes to the foreground and when it opens (`UploadsLifecycle` at the app root); a task
  attach refused for good (400 / 403 / 404 / 410 / 413 / 422) stops with the server's words, Remove and Try again
  (no new upload); one read of the stored jobs for every caller; a file already in Drive goes straight on
  (`drive.state`); `UploadJob.toString` carries no file name. `shownFileJson`: one FileJSON for a waiting line
  (shared, on Drive), so an uploaded photo no longer draws "isn't shared any more".
- `zinwe_core` L84 follow-up: the token clear and the upload-jobs delete in `_endLocally` get the same 3 s cap; the
  upload jobs, cached copies, opened files and picker copies are wiped at sign-out even when no chat or task
  screen made the queue. The outbox keeps a Drive ref's name and size on the phone (never sent) and a lost answer
  matches only a line holding that file.
- `zinwe_api`: `UploadAbort` / `UploadAborted`; `rule_pc` with no size reads "{Kind} are sent from a PC." as the
  server does; `taskFileKinds` = image, document, file (`task_service.FILE_KINDS`) with `taskTakesFile`;
  `HttpStatusError.retryAfter` from the header.
- `zinwe_features`: F1 rules read again after 5 min, a `drive.changed`, a live re-sync or a sign-in; a task refuses a
  video, a sound file or a risky name before any copy; the picker's copy in the cache goes once queued and the
  pickers' caches at sign-out; the server's words win for `files_need_pc`; a stopped file never opens from an old
  copy; link cards honour Retry-After; Google Drive (sheet, `/drive`, AddTask) follows `files_send`; a chat whose
  kind is not known yet counts as direct; a `/drive` file keeps the reply in progress; a waiting upload with a
  problem shows Try again; `filesRepoProvider` gives Zinwe Business `NoFilesRepo` (no owner token on
  `/api/member/`); words: "Attachments · optional", "1×", "Couldn't save that checklist item.", Day tile
  "Checklist · N of M done"; the speed pill has a 48 dp tap area.
- App: no Day board route or Tasks button (no App board in the Gate P log, SWARM §6); `UploadsLifecycle` at the root.

- `zinwe_api` MB11 (BE-05, v18 §3.6, C43, C46): `ChatFile` v1.8 fields (`store`, `drive`, `opens`, `duration_s`);
  `registerFile` with a `FileTarget` (group, direct, admin, task, new task) and the `upload` session; `drive/session`,
  `drive/done`, `drive/failed` (F8); file search (F9); link previews (C43); `file_ref` on a chat line and on task
  attach; `attachment_refs` on task create. `decideStore` (DR7 first, then rules, `ask` → Drive, `pc` refused),
  `ResumableUpload` (256 KiB chunks, `bytes */size` probe, 308 `Range`, only `https://www.googleapis.com/upload/`),
  `FileDownloader` (ticket URL checks, `online` from `status_url`).
- `zinwe_core` MB11: `DriveUploads`, the phone's upload queue: kept in the key store across restarts, resumed on
  sign-in and when the network comes back, at most 5 sessions per file (then 409 `too_many_tries` is final), a
  dead session URL asks for a new one, `done` checks `drive_file_id`, swept after 24 h, cleared with the opened
  files at sign-out; the line or task attach is sent once Drive has the file. The outbox sends `file_id` /
  `file_ref` with a line and shows the file on the pending line. The session URL is never logged.
- `zinwe_core` L84: (3) the sign-out clean-up drops the leftover token after 7 days; (5) the clean-up marker write in
  `_endLocally` gives up after 3 s, so a stuck key store never holds sign-out.
- `zinwe_ui`: smart chip, code card, link card, file card (bar, reason, Try again, Cancel, Remove), voice-note bar,
  Secret card bubble, attach grid, checklist row, lane tabs, Day board tile; chat bubble `content` / `attachment`
  slots.
- `zinwe_features` MB9b: `classify` (port of web `chat/classify.ts`, L44) and `SmartLine` (links, phone / e-mail /
  sign-in code / address chips with Call, Email, Open map, Copy; code blocks); link previews only for public
  `http(s)` hosts on ports 80/443/8080/8443 with no secret-like parameters; the Secret card bubble (title only,
  opens in Notes); `VoiceNotePlayer` (1x / 1.5x / 2x, "0:12 / 0:31", "{first}’s PC is off" with a 30 s recheck).
- `zinwe_features` MB10b: TaskOpen "Checklist · N of M done" with who ticked when, "Your turn" for in-order tasks
  (`me.can_tick`), Attachments (Open through the ticket, Remove for your own, Add from the phone or Google Drive);
  AddTask "Add from Google Drive"; `DayBoardScreen` (Today / Next / Done from `view=day`, hold a tile and tap a lane,
  Move actions for screen readers, Done marks done, out of Done undoes, the due date never changes, L37).
- `zinwe_features` MB11: `FilesRepo` (checks `allowed`, size and `decideStore` before anything leaves), the attach
  sheet (Camera, Gallery, Files only with `files_send = drive`; DR7 refusals say why), `/drive` search in the
  composer and in the sheet, upload bubbles with Cancel / Try again.
- App: `files_send` and the company name from `GET /api/member/me/`; chat links and chips open outside the app;
  `/tasks/day`; open_filex's storage and media permissions removed from the manifest.

## Unreleased (next tag core-v0.3.0) · 2026-12-22 (A1 slot 3: MB6, MB9a, MB10a, L78)

- `zinwe_core` MB6, push (specs/v20.md §3, core §5): `PushMessaging` with `FirebasePushMessaging` (no Firebase
  config → push "unavailable", the app still runs) and fakes; the five channels per app with private lock-screen
  visibility; `PUT /api/push/device/` while signed in (members once the notice is accepted, never while an update
  is required), a rotated token sent again, a failed PUT retried on resume, the FCM token deleted on sign-out; the
  Business sign-out sends `DELETE /api/push/device/` for this install only (L54, V15); a push in front with
  `data.cursor` wakes the live channel and is never stored (C44); the link router maps only the §3.2 table
  (`resolvePushLink` → `PushTarget`, never a URL); data-only owner approvals are drawn by zinwe_core's Android plugin
  with Approve / Decline built with `setAuthenticationRequired(true)` and answered in a headless engine
  (`zinweNotifyDispatcher`, `only_if_pending`, 409 → "Already answered"). `zinwe_api` `OwnerApprovalsApi`.
- `zinwe_core` L78: (1) the outbox reads `chat_client_ref_dedupe` from `GET /api/app/version/` and only then lets a
  chat line go back to ready after a dropped connection without a read; (2) the live machine takes "rewind to the
  stored cursor" (store open, a batch that rolled back); (3) a channel `fresh` while a full load is queued is
  dropped; (4) foreground with live off walks `changed_since` at most once per 60 s.
- `zinwe_features` MB9a chat: `ChatListScreen`, `ChatThreadScreen` (Seen ticks L43, typing, reply, edit within 15
  min, delete, retry, older pages, no emoji L45), `StoreChatRepo` (edits, deletes, mute and pin written to the store
  from the answer; the open thread catches up over REST, §6.3.5; the admin chat allows no line actions).
- `zinwe_features` MB10a tasks: `TasksScreen` (D2 / L28 order, "Done · Undo" toast, Undo m:ss from the server
  clock or the stored offset), the one add-task sheet (Who = Me, L39), `TaskOpenScreen`; `StoreTasksRepo` (done and
  ticks through the outbox, Undo sent at once, never queued, D1).
- `zinwe_api`: `editJson`, `deleteLineJson`, `setFlagsJson` (member chat C6, C7, C3 as sent).
- App: push wired (`FirebasePushMessaging`, `PushHost`), routes `/chats`, `/chats/<key>`, `/tasks`, `/tasks/<id>`
  for the shared screens, a tapped push opens its screen (Work targets open Home until MB15).
- Review a1c fixes (2026-12-23). Push: a tapped push waits until signed in, no update required and the member notice
  accepted, then opens its screen; Approve / Decline tapped on a locked phone (Android 7-11) never sends and redraws
  "Unlock your phone to answer"; a data-only push shows its text and actions only for a stored token and a matching
  `subject` (else "Sign in to see this"); a sign-out whose logout / `DELETE /api/push/device/` or FCM delete failed
  is retried on each start and resume while signed out; only break / logout asks are answerable; notification links
  need this install's nonce. Store and chat: deleted lines keep a readable row; opening a thread walks every newer
  page (up to 4, then the newest page fresh); a 2xx read zeroes the held unread and lines arriving in an open thread
  are marked read; admin lines never say "edited"; a failed older page or edit loses nothing; the edit window uses
  the server clock; `pin_limit` shows the server's sentence; ChatList "Chat" title, typing, "You:" with ticks, the
  hold hint; thread bell and "..." menu. Tasks: "My tasks / Personal" tabs, "+ New task", "From {owner}", done lines,
  TaskOpen status pill, From line, `seen` on open, Need help (`help` / `cantdo` with a note), Undo on the Mark done
  toast; an Undo on a Done still queued takes it out of the outbox (`Outbox.cancelUnsent`); AddTask board words,
  Today / Tomorrow / Pick date chips and the privacy line.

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
