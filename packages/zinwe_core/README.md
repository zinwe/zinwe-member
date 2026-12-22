# zinwe_core

App core shared by both apps.

- `AppEnvironment` / `Flavor` / `AppKind`: dev or prod (from Flutter's `appFlavor`), API base URL, version and build.
  `AppEnvironment.load(AppKind.member)` in `main()`, then override `appEnvironmentProvider`.
- `TokenStore`: `SecureTokenStore` (flutter_secure_storage, one key per app) and `MemoryTokenStore` for tests.
- Providers: `zinweHttpProvider`, `memberAuthApiProvider`, `memberSessionsApiProvider`, `ownerAuthApiProvider`,
  `appVersionApiProvider`, `serverSignOutProvider`, `updateRequiredProvider`.
- `sessionControllerProvider`: loading → `SessionSignedIn` / `SessionSignedOut(reason)`. `signIn(token)`,
  `signOut()` (server best effort, phone always); a 401 on a signed-in call signs out with the server's reason.
- Live channel (`lib/src/live`): `LiveClient`, `LiveRuntime` (session / notice / version / lifecycle; a network
  change from connectivity_plus calls `wake()`), `FakeLiveServer` in `package:zinwe_core/testing.dart`.
- Offline store (`lib/src/store`, specs/v20.md §6): `StoreKeeper` (encrypted file + key in the Keystore, wipe),
  `LocalStore` (drift tables and the R2 "which copy wins" rules), `SyncEngine` (full load, live events with their
  cursor in one transaction, `fetch: true`, `changed_since`), `Outbox` (client_ref / client_id / if_rev, backoff,
  read-before-retry). `storeRuntimeProvider` opens it on sign-in and wipes it when the session ends;
  `localStoreProvider`, `outboxProvider`, `syncEngineProvider` for screens. Schema changes: edit `schema.dart`,
  bump `schemaVersion` with a migration, run `dart run build_runner build` in this package.
  Tests use `memoryStoreKeeper()` from `testing.dart`.
- `createZinweRouter(ref, …)`: go_router with `/splash`, `/sign-in` and the app's signed-in routes, redirected by
  `sessionRedirect` (pure, unit-tested).
