# zinwe_api

Pure Dart client for the Zinwe backend, shared by both apps.

- `ZinweHttp`: one dio client per app. Adds `X-Zinwe-App: <app>/<version> (<platform>; <build>)` (contracts/core.md §6)
  and `Authorization: Member <zm_…>` (member app) or `Token <key>` (Business app). Retries GET/HEAD after network
  errors and 502/503/504 with exponential backoff and jitter; never retries POST/PUT/PATCH/DELETE.
- Every failure is an `ApiError`: `UpdateRequiredError` (426), `UnauthorizedError` (401), `ThrottledError` (429),
  `HttpStatusError`, `NetworkError`, `ResponseFormatError`.
- Streams: `signedOut` (401 on a request that carried a token) and `updateRequired` (426).
- Endpoints: `MemberAuthApi` (code, verify, select, consent, logout), `MemberSessionsApi` (me, sessions,
  revoke, sign out everywhere), `AppVersionApi`, `OwnerAuthApi` (logout). Shapes follow contracts/core.md §4 and §6;
  fields the backend may not send yet are optional and default to "off".

Models use json_serializable; run `dart run build_runner build` here after changing one and commit the `*.g.dart`.
Tests use a scripted fake `HttpClientAdapter` (`test/support/fake_adapter.dart`): `dart test`.
