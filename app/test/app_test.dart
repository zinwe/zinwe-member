import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Icons;
import 'package:zinwe_app/src/data.dart';
import 'package:zinwe_app/src/platform/outside.dart';

import 'support.dart';

const _code = '/api/member/auth/code/';
const _verify = '/api/member/auth/verify/';
const _select = '/api/member/auth/select/';
const _consent = '/api/member/consent/';
const _me = '/api/member/me/';
const _sessions = '/api/member/sessions/';

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  group('sign in (MB2)', () {
    testWidgets('signed out shows the email step from the board', (
      tester,
    ) async {
      await Rig().pump(tester);
      expect(find.text('Sign in with your work email'), findsOneWidget);
      expect(find.text('Send code'), findsOneWidget);
      expect(find.text('Zinwe Dev · dev.backend.zinwe.io'), findsOneWidget);
    });

    testWidgets('a bad email never leaves the phone', (tester) async {
      final rig = Rig();
      await rig.pump(tester);
      await tester.enterText(find.byType(EditableText), 'karan');
      await _tapText(tester, 'Send code');
      expect(
        find.text('Enter your work email, like name@company.com'),
        findsOneWidget,
      );
      expect(rig.adapter.sent('POST', _code), isEmpty);
    });

    testWidgets('email → code → wrong code → right code → home', (
      tester,
    ) async {
      final rig = Rig();
      rig.adapter
        ..on('POST', _code, 200, {'detail': 'sent', 'retry_after': 60})
        ..on('POST', _verify, 400, {'code': 'invalid_code'})
        ..on('POST', _verify, 200, signedInJson());
      await rig.pump(tester);

      await tester.enterText(find.byType(EditableText), 'karan@acme.in');
      await _tapText(tester, 'Send code');
      expect(find.text('Enter the 6-digit code'), findsOneWidget);
      expect(find.textContaining('Sent to karan@acme.in'), findsOneWidget);
      expect(find.text('Send a new code in 1:00'), findsOneWidget);

      // Six digits submit by themselves (board: no extra tap needed).
      await tester.enterText(find.byType(EditableText), '111111');
      await tester.pumpAndSettle();
      expect(
        find.text(
          'That code is not right or has run out. Try again or send a new '
          'one.',
        ),
        findsOneWidget,
      );

      await tester.enterText(find.byType(EditableText), '48291');
      await _tapText(tester, 'Sign in');
      expect(rig.adapter.sent('POST', _verify), hasLength(1));
      await tester.enterText(find.byType(EditableText), '482913');
      await tester.pumpAndSettle();
      expect(find.text("You're signed in"), findsOneWidget);
      expect(await rig.tokens.read(), 'zm_new');
      final body = rig.adapter.sent('POST', _verify).last.data as Map;
      expect(body['code'], '482913');
      expect((body['client'] as Map)['device_name'], 'Pixel 8');
    });

    testWidgets('two teams → pick one → home', (tester) async {
      final rig = Rig();
      rig.adapter
        ..on('POST', _code, 200, {'detail': 'sent'})
        ..on('POST', _verify, 200, {
          'choose': [
            {
              'member_id': 34,
              'company': 'Kitecrest Digital',
              'owner_first_name': 'Ananya',
            },
            {
              'member_id': 51,
              'company': {'name': 'Blue Fox Labs'},
              'owner_first_name': 'Rohit',
            },
          ],
          'pick_token': 'pk_1',
        })
        ..on('POST', _select, 200, signedInJson());
      await rig.pump(tester);
      await tester.enterText(find.byType(EditableText), 'karan@acme.in');
      await _tapText(tester, 'Send code');
      await tester.enterText(find.byType(EditableText), '482913');
      await tester.pumpAndSettle();

      expect(find.text('Which team?'), findsOneWidget);
      expect(find.text("Rohit's team"), findsOneWidget);
      await _tapText(tester, 'Blue Fox Labs');
      expect(find.text("You're signed in"), findsOneWidget);
      final body = rig.adapter.sent('POST', _select).single.data as Map;
      expect(body['member_id'], 51);
      expect(body['pick_token'], 'pk_1');
    });
  });

  // Review a1a #11: after the server ends the session, the sign-in screen
  // says why (core §3.13), in the server's words when it sent some.
  group('signed out by the server', () {
    testWidgets('app access off → sign-in with the reason line', (
      tester,
    ) async {
      final rig = Rig(token: 'zm_1');
      rig.adapter.on('GET', _me, 401, {
        'code': 'app_access_off',
        'detail': 'Asha turned the Zinwe app off for you.',
      });
      await rig.pump(tester);
      expect(find.text('Sign in with your work email'), findsOneWidget);
      expect(
        find.text('Asha turned the Zinwe app off for you.'),
        findsOneWidget,
      );
      expect(await rig.tokens.read(), isNull);
    });

    testWidgets('removed from the team with no detail → the plain line', (
      tester,
    ) async {
      final rig = Rig(token: 'zm_1');
      rig.adapter.on('GET', _me, 401, {'code': 'member_inactive'});
      await rig.pump(tester);
      expect(
        find.text('Your account is turned off. Ask your owner.'),
        findsOneWidget,
      );
    });

    testWidgets('signing out yourself shows no line', (tester) async {
      await Rig().pump(tester);
      expect(find.byIcon(Icons.info_outline), findsNothing);
    });
  });

  group('member notice (L49)', () {
    testWidgets('sign-in that needs the notice shows it; I agree → home', (
      tester,
    ) async {
      final rig = Rig();
      rig.adapter
        ..on('POST', _code, 200, {'detail': 'sent'})
        ..on('POST', _verify, 200, signedInJson(needs: true))
        ..on('POST', _consent, 200, {
          'consent': {
            'version': '2026-10-22',
            'current_version': '2026-10-22',
            'needs_acceptance': false,
          },
        });
      await rig.pump(tester);
      await tester.enterText(find.byType(EditableText), 'karan@acme.in');
      await _tapText(tester, 'Send code');
      await tester.enterText(find.byType(EditableText), '482913');
      await tester.pumpAndSettle();

      expect(find.text('Before you start'), findsOneWidget);
      await _tapText(tester, 'I agree');
      expect(find.text("You're signed in"), findsOneWidget);
      final body = rig.adapter.sent('POST', _consent).single.data as Map;
      expect(body['version'], '2026-10-22');
    });

    testWidgets('Not now signs out', (tester) async {
      final rig = Rig(token: 'zm_1');
      rig.adapter
        ..on('GET', _me, 200, meJson(needs: true))
        ..on('POST', '/api/member/auth/logout/', 204);
      await rig.pump(tester);
      expect(find.text('Before you start'), findsOneWidget);
      await _tapText(tester, 'Not now (sign out)');
      expect(find.text('Sign in with your work email'), findsOneWidget);
      expect(await rig.tokens.read(), isNull);
    });
  });

  group('update (MB7)', () {
    testWidgets('version check says required → the Update screen; the '
        'button runs the Play update', (tester) async {
      final rig = Rig(token: 'zm_1');
      rig.adapter.on('GET', '/api/app/version/', 200, {
        'app': 'zinwe',
        'platform': 'android',
        'min_version': '2.0.0',
        'latest_version': '2.0.1',
        'update': 'required',
        'store_url': memberAppStoreUrl.toString(),
      });
      await rig.pump(tester);
      expect(find.text('Update Zinwe'), findsNWidgets(2));
      expect(find.textContaining('This version (0.1.0)'), findsOneWidget);

      await tester.tap(find.text('Update Zinwe').last);
      await tester.pumpAndSettle();
      expect(rig.updater.calls.single, memberAppStoreUrl);
    });

    // Review a1a #6: a server store_url that is not an https Play link
    // (or does not parse) opens our own Play page; the button never spins.
    testWidgets('a strange store_url opens our own Play page', (tester) async {
      for (final bad in [
        'http://[::1',
        'https://evil.example/zinwe.apk',
        'market://details?id=io.zinwe.app',
      ]) {
        final rig = Rig(token: 'zm_1');
        rig.adapter.on('GET', _me, 426, {
          'code': 'update_required',
          'store_url': bad,
        });
        await rig.pump(tester);
        await tester.tap(find.text('Update Zinwe').last);
        await tester.pumpAndSettle();
        expect(rig.updater.calls.single, memberAppStoreUrl, reason: bad);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a 426 on any call shows Update; store failure says so', (
      tester,
    ) async {
      final rig = Rig(token: 'zm_1');
      rig.updater.outcome = UpdateOutcome.failed;
      rig.adapter.on('GET', _me, 426, {'code': 'update_required'});
      await rig.pump(tester);
      expect(find.text('Update Zinwe'), findsNWidgets(2));
      await tester.tap(find.text('Update Zinwe').last);
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Could not open the Play Store. Open it and update Zinwe there.',
        ),
        findsOneWidget,
      );
    });
  });

  group('profile (MB2)', () {
    Future<Rig> openProfile(WidgetTester tester) async {
      final rig = Rig(token: 'zm_1');
      rig.adapter
        ..on('GET', _me, 200, meJson())
        ..on('GET', _me, 200, meJson());
      await rig.pump(tester);
      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();
      return rig;
    }

    testWidgets('shows who is signed in and opens the member notice', (
      tester,
    ) async {
      final rig = await openProfile(tester);
      expect(find.text('Karan Mehta'), findsOneWidget);
      expect(find.text('Designer · Kitecrest Digital'), findsOneWidget);
      expect(find.text('Pixel 8 · this phone'), findsOneWidget);
      await _tapText(tester, 'Member notice');
      expect(
        rig.opener.opened.single.toString(),
        'https://dev.frontend.zinwe.io/legal/member-notice',
      );
    });

    testWidgets('sign out of this phone → sign-in', (tester) async {
      final rig = await openProfile(tester);
      rig.adapter.on('POST', '/api/member/auth/logout/', 204);
      await _tapText(tester, 'Sign out');
      expect(find.text('Sign out?'), findsOneWidget);
      await _tapText(tester, 'Sign out of this phone');
      expect(find.text('Sign in with your work email'), findsOneWidget);
      expect(await rig.tokens.read(), isNull);
      expect(
        rig.adapter.sent('POST', '/api/member/auth/logout/'),
        hasLength(1),
      );
    });

    testWidgets('sign out everywhere: a server error keeps you signed in '
        'and says so; then it works', (tester) async {
      final rig = await openProfile(tester);
      rig.adapter
        ..on('POST', '/api/member/sessions/sign-out-all/', 502, {
          'detail': 'Try again in a moment.',
        })
        ..on('POST', '/api/member/sessions/sign-out-all/', 200, {
          'signed_out': 3,
        });
      await _tapText(tester, 'Sign out');
      await _tapText(tester, 'Sign out everywhere');
      expect(find.text('Try again in a moment.'), findsOneWidget);
      expect(await rig.tokens.read(), 'zm_1');

      await _tapText(tester, 'Sign out everywhere');
      expect(find.text('Sign in with your work email'), findsOneWidget);
      expect(await rig.tokens.read(), isNull);
    });

    testWidgets('signed-in phones: this phone first, sign another out', (
      tester,
    ) async {
      final rig = await openProfile(tester);
      rig.adapter
        ..on('GET', _sessions, 200, [
          {
            'id': 'c3d4',
            'platform': 'web',
            'device_name': 'Chrome on Windows',
            'last_used_at': '2026-12-09T08:00:00Z',
          },
          {'id': 's-1', 'current': true, 'device_name': 'Pixel 8'},
        ])
        ..on('DELETE', '/api/member/sessions/c3d4/', 204)
        ..on('GET', _sessions, 200, [
          {'id': 's-1', 'current': true, 'device_name': 'Pixel 8'},
        ]);
      await _tapText(tester, 'Signed-in phones');
      expect(find.text('This phone'), findsOneWidget);
      expect(find.text('Last used yesterday'), findsOneWidget);
      final pixel = tester.getTopLeft(find.text('Pixel 8')).dy;
      final chrome = tester.getTopLeft(find.text('Chrome on Windows')).dy;
      expect(pixel, lessThan(chrome));

      await _tapText(tester, 'Sign out');
      expect(find.text('Chrome on Windows'), findsNothing);
      expect(
        rig.adapter.sent('DELETE', '/api/member/sessions/c3d4/'),
        hasLength(1),
      );
    });
  });

  test('last used in plain words', () {
    final now = DateTime(2026, 12, 10, 15);
    expect(lastUsedLabel(null, now), 'Not used yet');
    expect(
      lastUsedLabel(now.subtract(const Duration(minutes: 1)), now),
      'Active now',
    );
    expect(
      lastUsedLabel(now.subtract(const Duration(minutes: 20)), now),
      '20 min ago',
    );
    expect(
      lastUsedLabel(now.subtract(const Duration(hours: 3)), now),
      '3 h ago',
    );
    expect(lastUsedLabel(DateTime(2026, 12, 9, 20), now), 'Yesterday');
    expect(lastUsedLabel(DateTime(2026, 11, 2), now), '2 Nov');
    expect(lastUsedLabel(DateTime(2025, 11, 2), now), '2 Nov 2025');
  });

  // Review a1a #16: no "Last used active now", months keep their capital.
  test('the other-phone subtitle reads as a sentence', () {
    final now = DateTime(2026, 12, 10, 15);
    expect(lastUsedLine(null, now), 'Not used yet');
    expect(
      lastUsedLine(now.subtract(const Duration(minutes: 1)), now),
      'Active now',
    );
    expect(
      lastUsedLine(now.subtract(const Duration(minutes: 20)), now),
      'Last used 20 min ago',
    );
    expect(
      lastUsedLine(now.subtract(const Duration(hours: 3)), now),
      'Last used 3 h ago',
    );
    expect(lastUsedLine(DateTime(2026, 12, 9, 20), now), 'Last used yesterday');
    expect(lastUsedLine(DateTime(2026, 12, 3), now), 'Last used 3 Dec');
    expect(lastUsedLine(DateTime(2025, 11, 2), now), 'Last used 2 Nov 2025');
  });
}
