# zinwe_features

Feature screens and their state that **both** apps use, built only from phone boards the owner has OK'd
(DECISIONS "Gate P log": app prototype 1796407416-3aa0, Business prototype 1796407427-1097).

Screens are router-agnostic: they take callbacks (`onOpen`, `onBack`) and read a repo through a Riverpod provider,
so each app puts them on its own routes and tests swap in a fake repo.

| Area | Screens | Repo (app) | What it stands on |
|---|---|---|---|
| Chat (MB9a) | `ChatListScreen` (All / Unread N / Groups, pinned first, long-press Mute / Pin / Mark as read), `ChatThreadScreen` (date pills, "Seen" / "Seen by N" ticks per L43, typing line, reply, edit for 15 min, delete, "Not sent · Tap to retry", older pages on scroll; composer "+", "Message {name}", mic, **no emoji** per L45) | `StoreChatRepo` via `chatRepoProvider` | zinwe_core offline store (MB5a), outbox (MB5b: `client_ref`), live channel (MB4: typing frames), sync engine (§6.3.5 open-thread catch-up) |
| Tasks (MB10a) | `TasksScreen` (Open before Done, newest first per D2 / L28; tick → "Done · Undo" toast 3 s, then "Undo m:ss" from `my_undo.until − server now`, D1), `showAddTaskSheet` (the one add-task sheet, T2: Who = Me only, L39), `TaskOpenScreen` (checklist ticks, Mark done, Undo, the locked line) | `StoreTasksRepo` via `tasksRepoProvider` | store + outbox (`client_id`, read-before-retry actions); Undo is never queued |

Rules:

- A feature goes here when both apps show it. A screen only one app has stays in that app's folder.
- Build from `zinwe_ui` tokens and widgets and the `zinwe_core` session and API providers; no new colours or fonts here.
- Every screen ships with its normal, empty, loading, error and offline states.
- Line actions follow what the chat allows (`ChatRepo.abilities`): the member admin chat has no reply, edit or delete
  (member-api A1–A3).
- Tests sit in `test/`: widget tests over fakes (`test/fakes.dart`) and repo tests over an in-memory store with a
  scripted server (`test/store_repos_test.dart`).

Not here yet: smart chips, Secret card bubble, voice notes (MB9b); checklist editing, attachments, Day board (MB10b);
Notes (MB17); owner adapters for the Business app (MB26, MB27).
