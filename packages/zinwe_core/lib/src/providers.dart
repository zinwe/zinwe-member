import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zinwe_api/zinwe_api.dart';

import 'device/device_identity.dart';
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

/// Where [kind]'s sign-in token is kept in secure storage.
String tokenKeyFor(AppKind kind) => 'zinwe.${kind.apiName}.token';

/// The token store, one key per app so both apps on one phone never mix.
final tokenStoreProvider = Provider<TokenStore>((ref) {
  final kind = ref.watch(appEnvironmentProvider).kind;
  return SecureTokenStore(key: tokenKeyFor(kind));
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

final memberChatApiProvider = Provider<MemberChatApi>(
  (ref) => MemberChatApi(ref.watch(zinweHttpProvider)),
);

final memberProfileApiProvider = Provider<MemberProfileApi>(
  (ref) => MemberProfileApi(ref.watch(zinweHttpProvider)),
);

final memberWorkApiProvider = Provider<MemberWorkApi>(
  (ref) => MemberWorkApi(ref.watch(zinweHttpProvider)),
);

/// The one task API (member-api T1–T5); same class for both apps.
final tasksApiProvider = Provider<TasksApi>(
  (ref) => TasksApi(ref.watch(zinweHttpProvider)),
);

final pushApiProvider = Provider<PushApi>(
  (ref) => PushApi(ref.watch(zinweHttpProvider)),
);

final liveApiProvider = Provider<LiveApi>(
  (ref) => LiveApi(ref.watch(zinweHttpProvider)),
);

/// Tells the server this phone signs out.
///
/// * Member app: `POST /api/member/auth/logout/` ends this phone's session.
/// * Business app: `DELETE /api/push/device/` for this install only. The
///   owner shares one token with the web dashboard, so the phone only
///   forgets it (DECISIONS L54, V15); never `POST /api/auth/logout/` from
///   the phone.
final serverSignOutProvider = Provider<Future<void> Function()>((ref) {
  return switch (ref.watch(appEnvironmentProvider).kind) {
    AppKind.member => ref.watch(memberAuthApiProvider).logout,
    // L54 / V15: only this phone's push row goes; the owner's token stays
    // valid for the web (never /api/auth/logout/).
    AppKind.business => () async {
      await ref
          .read(pushApiProvider)
          .unregister(
            app: AppKind.business.apiName,
            installId: await ref.read(installIdProvider).get(),
          );
    },
  };
});

/// Fires when the server answers 426 (core §6). The update screen reads
/// `versionGateProvider`, which listens to the same signal.
final updateRequiredProvider = StreamProvider<UpdateRequiredError>(
  (ref) => ref.watch(zinweHttpProvider).updateRequired,
);
