import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zinwe_core/zinwe_core.dart';

import 'src/app.dart';
import 'src/data.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final environment = await AppEnvironment.load(AppKind.member);
  runApp(
    ProviderScope(
      overrides: [
        appEnvironmentProvider.overrideWithValue(environment),
        // MB6: FCM when this build has a Firebase config; without one push
        // answers "unavailable" and the live channel carries everything.
        pushMessagingProvider.overrideWithValue(FirebasePushMessaging()),
        ...memberFileOverrides,
      ],
      child: const ZinweApp(),
    ),
  );
}
