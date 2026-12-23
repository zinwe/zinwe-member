import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../device/device_identity.dart';
import '../env/app_kind.dart';
import '../providers.dart';
import '../storage/key_value_store.dart';
import '../storage/token_store.dart';
import 'push_data.dart';

/// The app a push subject belongs to: `o<id>` Zinwe Business, `m<id>`
/// Zinwe. Anything else: none.
AppKind? appForSubject(String? subject) {
  if (subject == null || subject.length < 2) return null;
  if (int.tryParse(subject.substring(1)) == null) return null;
  return switch (subject[0]) {
    'o' => AppKind.business,
    'm' => AppKind.member,
    _ => null,
  };
}

/// Who may read a data-only push drawn on this phone (a1c #13).
///
/// A data-only push (an owner's break / log-out ask) carries names and
/// reasons and, for owners, the Approve / Decline actions. It is drawn with
/// its text only when this app has a signed-in token and the push's
/// `subject` is the one this phone registered for. Anything else is drawn
/// as a plain "Sign in to see this", because a data-only message must still
/// end in a shown notification (core §5.5).
@immutable
final class PushAudience {
  const PushAudience({
    required this.app,
    required this.tokens,
    required this.store,
  });

  /// For the background isolate: the app the push's subject names, over
  /// the phone's secure storage. Null when the subject names no app.
  static PushAudience? forSubject(String? subject) {
    final app = appForSubject(subject);
    if (app == null) return null;
    return PushAudience(
      app: app,
      tokens: SecureTokenStore(key: tokenKeyFor(app)),
      store: const SecureKeyValueStore(),
    );
  }

  final AppKind app;
  final TokenStore tokens;
  final KeyValueStore store;

  /// Where the subject this install registered for is kept.
  static String subjectKey(AppKind app) => 'zinwe.${app.apiName}.push_subject';

  /// True when [data] may be drawn with its text. Never throws: a storage
  /// failure counts as "no".
  Future<bool> sees(PushData data) async {
    try {
      final subject = data.subject;
      if (subject == null || appForSubject(subject) != app) return false;
      final token = await tokens.read();
      if (token == null || token.isEmpty) return false;
      final held = await store.read(subjectKey(app));
      // Unknown (not learned yet, or the app has no route that names it):
      // the signed-in token is the check.
      return held == null || held.isEmpty || held == subject;
    } on Object {
      return false;
    }
  }

  /// The subject this install is registered for, once known.
  Future<void> remember(String subject) =>
      store.write(subjectKey(app), subject);

  Future<void> forget() => store.delete(subjectKey(app));
}

/// Where the signed-in subject comes from, for [PushAudience.remember]:
/// members read their id from `GET /api/member/me/`; Zinwe Business has no
/// contract route that names the owner yet, so it answers null and the
/// signed-in token alone is checked (question for the lead).
final pushSubjectReaderProvider = Provider<Future<String?> Function()>((ref) {
  return switch (ref.watch(appEnvironmentProvider).kind) {
    AppKind.member => () async {
      final me = await ref.read(memberSessionsApiProvider).me();
      return 'm${me.member.id}';
    },
    AppKind.business => () async => null,
  };
});

/// What a sign-out left undone on this phone (a1c #14).
@immutable
final class PendingCleanup {
  const PendingCleanup({required this.server, required this.fcm, this.token});

  /// The server part (member logout / Business `DELETE /api/push/device/`)
  /// failed and is tried again with [token].
  final bool server;

  /// The FCM token is still to be deleted.
  final bool fcm;

  /// The old session's token, kept only until the server part is done.
  /// A credential: never log it.
  final String? token;
}

/// Remembers a sign-out whose push clean-up did not finish, across
/// restarts, so it is tried again on each start and resume while signed out
/// (a1c #14). Without it a phone that signed out offline keeps getting the
/// old account's pushes.
///
/// The kept token is a credential: it is dropped after [tokenKeep] even if
/// the server part never went through (L84 (3)). A session that old is
/// past any use to the clean-up, and a phone should not hold it for ever.
final class PushCleanup {
  const PushCleanup(this.store, this.app, {this.now});

  final KeyValueStore store;
  final AppKind app;

  /// The clock (tests); the phone's clock when null.
  final DateTime Function()? now;

  /// How long a sign-out's old token may wait for its server clean-up.
  static const tokenKeep = Duration(days: 7);

  String get _marker => 'zinwe.${app.apiName}.push_cleanup';
  String get _token => 'zinwe.${app.apiName}.cleanup_token';

  int get _nowMs => (now?.call() ?? DateTime.now()).millisecondsSinceEpoch;

  /// A sign-out happened: the FCM token is always to be deleted; with
  /// [token], the server part failed and is to be sent again with it.
  Future<void> mark({String? token}) async {
    final held = await _read();
    final server = token != null || held.server;
    if (token != null) await store.write(_token, token);
    // The first time a token was kept counts: a second failed sign-out
    // does not make an old token young again.
    final at = server ? (held.tokenAt ?? _nowMs) : null;
    await _write(server: server, fcm: true, tokenAt: at);
  }

  Future<PendingCleanup?> pending() async {
    final held = await _read();
    if (!held.found) return null;
    final token = await store.read(_token);
    var server = held.server && token != null && token.isNotEmpty;
    if (server) {
      final at = held.tokenAt;
      if (at == null) {
        // Kept before the age was recorded: its 7 days start now.
        await _write(server: true, fcm: held.fcm, tokenAt: _nowMs);
      } else if (_nowMs - at >= tokenKeep.inMilliseconds) {
        await store.delete(_token);
        await _write(server: false, fcm: held.fcm, tokenAt: null);
        server = false;
      }
    }
    final fcm = held.fcm;
    if (!server && !fcm) {
      if (held.server) await store.delete(_marker);
      return null;
    }
    return PendingCleanup(
      server: server,
      fcm: fcm,
      token: server ? token : null,
    );
  }

  /// Keeps only the parts still to do; drops the marker (and the old token)
  /// when nothing is left.
  Future<void> save({required bool server, required bool fcm}) async {
    if (!server) await store.delete(_token);
    if (!server && !fcm) {
      await store.delete(_marker);
      return;
    }
    final held = await _read();
    await _write(
      server: server,
      fcm: fcm,
      tokenAt: server ? (held.tokenAt ?? _nowMs) : null,
    );
  }

  Future<void> clear() => save(server: false, fcm: false);

  Future<void> _write({
    required bool server,
    required bool fcm,
    required int? tokenAt,
  }) => store.write(
    _marker,
    jsonEncode({'server': server, 'fcm': fcm, 'token_at': ?tokenAt}),
  );

  Future<_Marker> _read() async {
    final raw = await store.read(_marker);
    if (raw == null || raw.isEmpty) return const _Marker.none();
    Object? v;
    try {
      v = jsonDecode(raw);
    } on FormatException {
      v = null;
    }
    final map = v is Map ? v : const <String, Object?>{};
    final at = map['token_at'];
    return _Marker(
      server: map['server'] == true,
      fcm: map['fcm'] != false,
      tokenAt: at is int ? at : null,
    );
  }
}

final class _Marker {
  const _Marker({required this.server, required this.fcm, this.tokenAt})
    : found = true;
  const _Marker.none()
    : server = false,
      fcm = false,
      tokenAt = null,
      found = false;

  final bool found;
  final bool server;
  final bool fcm;
  final int? tokenAt;
}

/// Sends a pending sign-out's server part with the old session's token, on
/// the app's HTTP client but outside its session: no token is read from the
/// store and a 401 never signs anyone out (the session it names is gone).
final cleanupSignOutProvider = Provider<Future<void> Function(String token)>((
  ref,
) {
  final kind = ref.watch(appEnvironmentProvider).kind;
  return (token) async {
    final http = ref.read(zinweHttpProvider);
    final auth = {'Authorization': '${kind.authScheme.headerPrefix} $token'};
    switch (kind) {
      case AppKind.member:
        await http.request(
          'POST',
          '/api/member/auth/logout/',
          authenticate: false,
          headers: auth,
        );
      case AppKind.business:
        await http.request(
          'DELETE',
          '/api/push/device/',
          body: {
            'app': AppKind.business.apiName,
            'install_id': await ref.read(installIdProvider).get(),
          },
          authenticate: false,
          headers: auth,
        );
    }
  };
});
