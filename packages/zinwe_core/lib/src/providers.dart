import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zinwe_api/zinwe_api.dart';

import 'env/app_environment.dart';
import 'env/app_kind.dart';
import 'storage/token_store.dart';

/// The running app's environment. Every app overrides this in `main()`:
/// `ProviderScope(overrides: [appEnvironmentProvider.overrideWithValue(env)])`.
final appEnvironmentProvider = Provider<AppEnvironment>(
  (ref) => throw UnimplementedError(
    'Override appEnvironmentProvider with AppEnvironment.load() in main().',
  ),
);

/// The token store, one key per app so both apps on one phone never mix.
final tokenStoreProvider = Provider<TokenStore>((ref) {
  final kind = ref.watch(appEnvironmentProvider).kind;
  return SecureTokenStore(key: 'zinwe.${kind.apiName}.token');
});

/// The one HTTP client for the app.
final zinweHttpProvider = Provider<ZinweHttp>((ref) {
  final env = ref.watch(appEnvironmentProvider);
  final tokens = ref.watch(tokenStoreProvider);
  final http = ZinweHttp(
    baseUrl: env.apiBaseUrl,
    identity: env.identity,
    scheme: env.kind.authScheme,
    readToken: tokens.read,
  );
  ref.onDispose(() => unawaited(http.close()));
  return http;
});

final memberAuthApiProvider = Provider<MemberAuthApi>(
  (ref) => MemberAuthApi(ref.watch(zinweHttpProvider)),
);

final memberSessionsApiProvider = Provider<MemberSessionsApi>(
  (ref) => MemberSessionsApi(ref.watch(zinweHttpProvider)),
);

final ownerAuthApiProvider = Provider<OwnerAuthApi>(
  (ref) => OwnerAuthApi(ref.watch(zinweHttpProvider)),
);

final appVersionApiProvider = Provider<AppVersionApi>(
  (ref) => AppVersionApi(ref.watch(zinweHttpProvider)),
);

/// Tells the server this phone signs out: the member or the owner call,
/// by app.
final serverSignOutProvider = Provider<Future<void> Function()>((ref) {
  return switch (ref.watch(appEnvironmentProvider).kind) {
    AppKind.member => ref.watch(memberAuthApiProvider).logout,
    AppKind.business => ref.watch(ownerAuthApiProvider).logout,
  };
});

/// Fires when the server answers 426 (core §6).
///
/// TODO(A1): an "Update Zinwe" screen once its board is OK'd; the router
/// sends people there from this stream.
final updateRequiredProvider = StreamProvider<UpdateRequiredError>(
  (ref) => ref.watch(zinweHttpProvider).updateRequired,
);
