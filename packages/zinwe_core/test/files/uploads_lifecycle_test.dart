// a1d #2 / #13: the upload queue is made when the app starts (not only on a
// chat or task screen) and resumes when the app comes back.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_core/zinwe_core.dart';

import '../support/harness.dart';

void main() {
  testWidgets('UploadsLifecycle makes the queue at once and resumes it on '
      'foreground while signed in', (tester) async {
    var cacheAsks = 0;
    final tmp = Directory.systemTemp.createTempSync('zinwe_life_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final c = makeContainer(
      tokens: MemoryTokenStore('zm_1'),
      overrides: [
        fileCacheDirProvider.overrideWithValue(() async {
          cacheAsks += 1;
          return tmp;
        }),
      ],
    );
    addTearDown(c.dispose);
    await tester.runAsync(() => c.read(sessionControllerProvider.future));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: const UploadsLifecycle(child: SizedBox()),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    // Made with the app: signed in, so it resumed (a sweep reads the cache).
    final atStart = cacheAsks;
    expect(atStart, greaterThan(0));

    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(cacheAsks, greaterThan(atStart), reason: 'resumed on foreground');
  });
}
