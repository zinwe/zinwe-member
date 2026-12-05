# zinwe_core

App core shared by both apps.

- `AppEnvironment` / `Flavor` / `AppKind`: dev or prod (from Flutter's `appFlavor`), API base URL, version and build.
  `AppEnvironment.load(AppKind.member)` in `main()`, then override `appEnvironmentProvider`.
- `TokenStore`: `SecureTokenStore` (flutter_secure_storage, one key per app) and `MemoryTokenStore` for tests.
- Providers: `zinweHttpProvider`, `memberAuthApiProvider`, `memberSessionsApiProvider`, `ownerAuthApiProvider`,
  `appVersionApiProvider`, `serverSignOutProvider`, `updateRequiredProvider`.
- `sessionControllerProvider`: loading → `SessionSignedIn` / `SessionSignedOut(reason)`. `signIn(token)`,
  `signOut()` (server best effort, phone always); a 401 on a signed-in call signs out with the server's reason.
- `createZinweRouter(ref, …)`: go_router with `/splash`, `/sign-in` and the app's signed-in routes, redirected by
  `sessionRedirect` (pure, unit-tested).
