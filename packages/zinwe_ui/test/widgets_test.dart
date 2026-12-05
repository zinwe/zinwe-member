import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

Widget _host(Widget child) => MaterialApp(
  theme: ZinweTheme.light(),
  home: Scaffold(
    body: Padding(padding: const EdgeInsets.all(16), child: child),
  ),
);

void main() {
  group('ZinwePrimaryButton', () {
    testWidgets('calls onPressed and is at least 44 tall', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(ZinwePrimaryButton(label: 'Send code', onPressed: () => taps++)),
      );
      await tester.tap(find.text('Send code'));
      expect(taps, 1);
      expect(
        tester.getSize(find.byType(FilledButton)).height,
        greaterThanOrEqualTo(44),
      );
    });

    testWidgets('loading shows a spinner and ignores taps', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          ZinwePrimaryButton(
            label: 'Send code',
            loading: true,
            onPressed: () => taps++,
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.bySemanticsLabel('Send code'), findsOneWidget);
      await tester.tap(find.byType(FilledButton));
      expect(taps, 0);
    });

    testWidgets('null onPressed disables it', (tester) async {
      await tester.pumpWidget(
        _host(const ZinwePrimaryButton(label: 'Send code', onPressed: null)),
      );
      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.onPressed, isNull);
    });
  });

  group('ZinweTextField', () {
    testWidgets('shows its label, takes text and shows an error', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          ZinweTextField(
            label: 'Work email',
            hint: 'you@company.com',
            controller: controller,
            errorText: 'Enter a valid email',
          ),
        ),
      );
      expect(find.text('Work email'), findsOneWidget);
      expect(find.text('Enter a valid email'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'karan@acme.in');
      expect(controller.text, 'karan@acme.in');
      // Screen readers announce the visible label on the field itself.
      final node = tester.getSemantics(find.byType(TextField));
      expect(node.label, startsWith('Work email'));
    });
  });

  group('state views', () {
    testWidgets('empty state shows title, message and action', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          ZinweEmptyState(
            title: 'No chats yet',
            message: 'Messages from your team show up here.',
            actionLabel: 'Start a chat',
            onAction: () => taps++,
          ),
        ),
      );
      expect(find.text('No chats yet'), findsOneWidget);
      expect(
        find.text('Messages from your team show up here.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Start a chat'));
      expect(taps, 1);
    });

    testWidgets('loading state shows a spinner and message', (tester) async {
      await tester.pumpWidget(
        _host(const ZinweLoadingState(message: 'Loading')),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Loading'), findsOneWidget);
    });

    testWidgets('error state retries', (tester) async {
      var retries = 0;
      await tester.pumpWidget(_host(ZinweErrorState(onRetry: () => retries++)));
      expect(find.text('Something went wrong'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      expect(retries, 1);
    });

    testWidgets('offline state retries and hides the action without one', (
      tester,
    ) async {
      var retries = 0;
      await tester.pumpWidget(
        _host(ZinweOfflineState(onRetry: () => retries++)),
      );
      expect(find.text("You're offline"), findsOneWidget);
      await tester.tap(find.text('Try again'));
      expect(retries, 1);

      await tester.pumpWidget(_host(const ZinweOfflineState()));
      expect(find.text('Try again'), findsNothing);
    });
  });
}
