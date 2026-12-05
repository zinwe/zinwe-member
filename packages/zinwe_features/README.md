# zinwe_features

Feature screens and their state that **both** apps use. Empty in A0.

Lands here in **A1 (shared core)**, built only from phone boards the owner has OK'd (DECISIONS "Gate P log"):

- **Chat**: chat list, thread, voice notes, files, smart bubbles (live updates channel, core §3).
- **Tasks**: my tasks, add, done with undo (DECISIONS D1), task detail.
- **Notes**: notes and Secret cards (fingerprint or PIN before a card shows).

Rules:

- A feature goes here when both apps show it. A screen only one app has stays in that app's folder.
- Build from `zinwe_ui` tokens and widgets and the `zinwe_core` session and API providers; no new colours or fonts here.
- Every screen ships with its normal, empty, loading, error and offline states.
- Tests sit next to the code in `test/` (add the folder with the first feature).
