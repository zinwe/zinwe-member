import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_core/zinwe_core.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import 'router.dart';
import 'routes.dart';

/// Zinwe, the member app.
class ZinweApp extends ConsumerStatefulWidget {
  const ZinweApp({super.key});

  @override
  ConsumerState<ZinweApp> createState() => _ZinweAppState();
}

class _ZinweAppState extends ConsumerState<ZinweApp> {
  @override
  void initState() {
    super.initState();
    // MB7: is this version still allowed? (A 426 on any call also counts.)
    unawaited(ref.read(versionGateProvider.notifier).check());
  }

  @override
  Widget build(BuildContext context) {
    final environment = ref.watch(appEnvironmentProvider);
    final router = ref.watch(appRouterProvider);
    return LiveLifecycle(
      // MB11: waiting uploads resume when the app opens and comes back.
      child: UploadsLifecycle(
        // MB6: push on this phone; a tapped notification opens its screen
        // (§3.2) once the gates let the person in.
        child: PushHost(
          onOpen: (target) => router.go(pushLocation(target)),
          child: MaterialApp.router(
            title: environment.displayName,
            theme: ZinweTheme.light(),
            debugShowCheckedModeBanner: false,
            routerConfig: router,
          ),
        ),
      ),
    );
  }
}
