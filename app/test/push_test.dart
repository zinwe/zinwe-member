// MB6 in the member app: push starts with the app, the token goes to the
// server once signed in and the notice is accepted, and a tapped
// notification opens its screen (specs/v20.md §3.2).
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_app/src/routes.dart';
import 'package:zinwe_core/testing.dart';
import 'package:zinwe_core/zinwe_core.dart';
import 'package:zinwe_features/zinwe_features.dart';

import 'support.dart';

const _me = '/api/member/me/';
const _device = '/api/push/device/';

void main() {
  test('each push target has its member screen; the rest open Home', () {
    expect(pushLocation(const ChatThreadTarget(12)), '/chats/g12');
    expect(pushLocation(const AdminChatTarget()), '/chats/admin');
    expect(pushLocation(const TaskTarget(9)), '/tasks/9');
    expect(pushLocation(const TasksTodayTarget()), '/tasks');
    expect(pushLocation(const WorkTarget()), '/');
    expect(pushLocation(const WorkTarget(alerts: true)), '/');
    expect(pushLocation(const HomeTarget()), '/');
    // The member router never yields the Business targets, but a stray one
    // still lands on Home.
    expect(pushLocation(const ApprovalsTarget(3)), '/');
  });

  test('links from push data map through the §3.2 table only', () {
    String at(String? link) =>
        pushLocation(resolvePushLink(AppKind.member, link));
    expect(at('/chat/g/12'), '/chats/g12');
    expect(at('/chat/admin'), '/chats/admin');
    expect(at('/tasks/9'), '/tasks/9');
    expect(at('/app/tasks?task=9'), '/tasks/9');
    expect(at('/tasks?view=day'), '/tasks');
    expect(at('https://evil.example/tasks/9'), '/');
    expect(at('//evil.example/tasks/9'), '/');
    expect(at(null), '/');
  });

  testWidgets('signed in: the token goes to the server, and the push that '
      'started the app opens its task', (tester) async {
    final rig = Rig(token: 'zm_1')
      ..push = FakePushMessaging(
        initialPush: const PushData(
          kind: 'task',
          link: '/tasks/9',
          title: 'New task',
        ),
      );
    rig.adapter
      ..on('GET', _me, 200, meJson())
      ..on('PUT', _device, 200, {'id': 3});
    await rig.pump(tester);
    await tester.pumpAndSettle();
    expect(find.byType(TaskOpenScreen), findsOneWidget);
    final put = rig.adapter.sent('PUT', _device);
    expect(put, hasLength(1));
    final body = put.single.data as Map;
    expect((body['app'], body['fcm_token']), ('zinwe', 'fcm-1'));
    expect(rig.notify.channels.map((c) => c.id), contains('chat'));
    // Drift closes its watch queries on a zero timer: let it run.
    await tester.pumpWidget(const SizedBox());
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 1));
    }
  });

  testWidgets('the member notice is still open: no token goes out, and a '
      'tapped push waits behind the notice', (tester) async {
    final rig = Rig(token: 'zm_1')
      ..push = FakePushMessaging(
        initialPush: const PushData(kind: 'chat', link: '/chat/g/12'),
      );
    rig.adapter
      ..on('GET', _me, 200, meJson(needs: true))
      ..on('POST', '/api/member/consent/', 200, {
        'consent': {
          'version': '2026-10-22',
          'current_version': '2026-10-22',
          'needs_acceptance': false,
        },
      })
      ..on('PUT', _device, 200, {'id': 3});
    await rig.pump(tester);
    await tester.pumpAndSettle();
    expect(find.text('Before you start'), findsOneWidget);
    expect(rig.adapter.sent('PUT', _device), isEmpty);
    expect(find.byType(ChatThreadScreen), findsNothing);

    // a1c #3: the target was kept, so "I agree" lands on the thread, not
    // on Home.
    await tester.ensureVisible(find.text('I agree'));
    await tester.tap(find.text('I agree'));
    await tester.pumpAndSettle();
    expect(find.byType(ChatThreadScreen), findsOneWidget);
    expect(rig.adapter.sent('PUT', _device), hasLength(1));
    await tester.pumpWidget(const SizedBox());
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 1));
    }
  });

  testWidgets('a tapped push on a signed-out phone is dropped: signing in '
      'later opens Home, not the old target', (tester) async {
    final rig = Rig()
      ..push = FakePushMessaging(
        initialPush: const PushData(kind: 'chat', link: '/chat/g/12'),
      );
    await rig.pump(tester);
    await tester.pumpAndSettle();
    expect(find.byType(ChatThreadScreen), findsNothing);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Navigator).first),
    );
    expect(container.read(pushOpenProvider), isNull);
  });

  testWidgets('a build without Firebase runs on the live channel alone', (
    tester,
  ) async {
    final rig = Rig(token: 'zm_1');
    rig.adapter.on('GET', _me, 200, meJson());
    await rig.pump(tester);
    await tester.pumpAndSettle();
    expect(find.text("You're signed in"), findsOneWidget);
    expect(rig.adapter.sent('PUT', _device), isEmpty);
  });
}
