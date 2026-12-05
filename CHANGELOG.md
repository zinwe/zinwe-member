# Changelog

Shared packages (`packages/*`) are released together as tag `core-vX.Y.Z`.
The member app has its own version in `app/pubspec.yaml`.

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
