// MB11 / MB10b in the member app: `files_send` and the company name come
// from GET /api/member/me/ into the shared file pieces, and the Day board
// has its own route.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_app/src/router.dart';
import 'package:zinwe_app/src/routes.dart';
import 'package:zinwe_features/zinwe_features.dart';

import 'support.dart';

const _me = '/api/member/me/';

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first));

Future<void> _settleDrift(WidgetTester tester) async {
  // Drift closes its watch queries on a zero timer: let it run.
  await tester.pumpWidget(const SizedBox());
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 1));
  }
}

void main() {
  testWidgets('files_send and the company name come from /me', (tester) async {
    final rig = Rig(token: 'zm_1');
    rig.adapter
      ..on('GET', _me, 200, meJson(filesSend: 'drive'))
      ..on('GET', _me, 200, meJson(filesSend: 'drive'));
    await rig.pump(tester);
    final c = _container(tester);
    // A screen keeps it live; /me answers, then the value follows.
    final sub = c.listen(filesSendProvider, (_, _) {});
    final name = c.listen(companyNameProvider, (_, _) {});
    await tester.pumpAndSettle();
    expect(sub.read(), FilesSend.drive);
    expect(name.read(), 'Kitecrest Digital');
    sub.close();
    name.close();
    expect(c.read(filesSendProvider), FilesSend.drive);
    expect(c.read(companyNameProvider), 'Kitecrest Digital');
    await _settleDrift(tester);
  });

  testWidgets('no files_send in /me: the phone sends no files', (tester) async {
    final rig = Rig(token: 'zm_1');
    rig.adapter.on('GET', _me, 200, meJson());
    await rig.pump(tester);
    final sub = _container(tester).listen(filesSendProvider, (_, _) {});
    await tester.pumpAndSettle();
    expect(sub.read(), FilesSend.none);
    sub.close();
    await _settleDrift(tester);
  });

  testWidgets('/tasks/day opens the Day board, not a task', (tester) async {
    final rig = Rig(token: 'zm_1');
    rig.adapter.on('GET', _me, 200, meJson());
    await rig.pump(tester);
    unawaited(
      _container(tester).read(appRouterProvider).push(AppRoutes.dayBoard),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DayBoardScreen), findsOneWidget);
    expect(find.byType(TaskOpenScreen), findsNothing);
    await _settleDrift(tester);
  });
}
