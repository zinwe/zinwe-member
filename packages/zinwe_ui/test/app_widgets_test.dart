// MB8: bubbles, task cards, the sheet, the "Done · Undo" toast (L2) and the
// offline banner, as on the OK'd app boards (proto/app ChatThread, Tasks,
// AddTask).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

Widget _host(Widget child) => MaterialApp(
  theme: ZinweTheme.light(),
  home: Scaffold(
    body: Padding(padding: const EdgeInsets.all(16), child: child),
  ),
);

BoxDecoration _decorationAround(WidgetTester tester, Finder text) {
  final box = tester
      .widgetList<DecoratedBox>(
        find.ancestor(of: text, matching: find.byType(DecoratedBox)),
      )
      .first;
  return box.decoration as BoxDecoration;
}

void main() {
  group('ZinweChatBubble', () {
    testWidgets('mine: orange tint, tail bottom-right, at most 290 wide, '
        'seen by 4 (L43 words)', (tester) async {
      await tester.pumpWidget(
        _host(
          const ZinweChatBubble(
            body:
                'On it. Starting the deck cover after that, then the '
                'team photos, then the brochure, then the cover again.',
            time: '2:36 PM',
            mine: true,
            state: ZinweLineState.seen,
            seenBy: 4,
          ),
        ),
      );
      final deco = _decorationAround(tester, find.textContaining('On it'));
      expect(deco.color, ZinweColors.accentTint);
      expect(
        deco.borderRadius,
        const BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
          bottomLeft: Radius.circular(16),
          bottomRight: Radius.circular(4),
        ),
      );
      expect(
        tester.getSize(find.textContaining('On it')).width,
        lessThanOrEqualTo(290),
      );
      expect(find.text('2:36 PM'), findsOneWidget);
      expect(find.bySemanticsLabel('Seen by 4'), findsOneWidget);
      expect(ZinweChatBubble.seenLabel(1), 'Seen');
    });

    testWidgets('theirs: grey, initials and name above', (tester) async {
      await tester.pumpWidget(
        _host(
          const ZinweChatBubble(
            body: 'Use the 1200 px versions please.',
            time: '2:31 PM',
            senderName: 'Ananya',
            initials: 'AR',
          ),
        ),
      );
      expect(
        _decorationAround(
          tester,
          find.text('Use the 1200 px versions please.'),
        ).color,
        ZinweColors.surface2,
      );
      expect(find.text('Ananya'), findsOneWidget);
      expect(find.text('AR'), findsOneWidget);
    });

    testWidgets('sending shows a clock; failed retries on tap', (tester) async {
      var retries = 0;
      await tester.pumpWidget(
        _host(
          const ZinweChatBubble(
            body: 'Hi',
            time: '2:40 PM',
            mine: true,
            state: ZinweLineState.sending,
          ),
        ),
      );
      expect(find.text('Sending'), findsOneWidget);
      expect(find.byIcon(Icons.schedule), findsOneWidget);
      await tester.pumpWidget(
        _host(
          ZinweChatBubble(
            body: 'Hi',
            time: '2:40 PM',
            mine: true,
            state: ZinweLineState.failed,
            onRetry: () => retries++,
          ),
        ),
      );
      await tester.tap(find.text('Not sent · Tap to retry'));
      expect(retries, 1);
      expect(
        tester.getSize(find.bySemanticsLabel('Not sent. Tap to retry')).height,
        greaterThanOrEqualTo(44),
      );
    });

    testWidgets('a deleted line shows no text; a reply shows its quote', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const Column(
            children: [
              ZinweChatBubble(body: 'secret', time: '1:00 PM', deleted: true),
              ZinweChatBubble(
                body: 'Yes',
                time: '1:01 PM',
                replyAuthor: 'Karan',
                replyText: 'Can you send it today?',
                edited: true,
              ),
            ],
          ),
        ),
      );
      expect(find.text('secret'), findsNothing);
      expect(find.text('This message was deleted'), findsOneWidget);
      expect(find.text('Can you send it today?'), findsOneWidget);
      expect(find.text('Edited'), findsOneWidget);
    });

    testWidgets('date pill', (tester) async {
      await tester.pumpWidget(_host(const ZinweDatePill('Today')));
      expect(
        tester
            .getSize(
              find.descendant(
                of: find.byType(ZinweDatePill),
                matching: find.byType(Container),
              ),
            )
            .height,
        24,
      );
    });
  });

  group('ZinweTaskCard', () {
    testWidgets('open: 44 checkbox target marks done; tap opens; pills', (
      tester,
    ) async {
      var checks = 0;
      var opens = 0;
      await tester.pumpWidget(
        _host(
          ZinweTaskCard(
            title: 'Send the GST invoice',
            pills: const [
              ZinwePill('Today', tone: ZinwePillTone.warn),
              ZinwePill('High', tone: ZinwePillTone.danger),
            ],
            subtitle: 'From Ananya',
            onCheck: () => checks++,
            onTap: () => opens++,
          ),
        ),
      );
      final box = find.bySemanticsLabel('Mark done');
      expect(tester.getSize(box), const Size(44, 44));
      await tester.tap(box);
      await tester.tap(find.text('Send the GST invoice'));
      expect((checks, opens), (1, 1));
      expect(tester.getSize(find.byType(ZinwePill).first).height, 24);
      final today = tester.widget<Container>(
        find
            .ancestor(of: find.text('Today'), matching: find.byType(Container))
            .first,
      );
      expect(
        (today.decoration! as BoxDecoration).color,
        ZinweColors.accentTint,
      );
    });

    testWidgets('done: "Undo 4:59" while the window runs, then a lock', (
      tester,
    ) async {
      var undos = 0;
      await tester.pumpWidget(
        _host(
          ZinweTaskCard(
            title: 'Call Lumen',
            done: true,
            undoLeft: const Duration(minutes: 4, seconds: 59),
            onUndo: () => undos++,
          ),
        ),
      );
      expect(find.text('Undo 4:59'), findsOneWidget);
      expect(
        tester.getSize(find.byType(OutlinedButton)).height,
        greaterThanOrEqualTo(44),
      );
      await tester.tap(find.text('Undo 4:59'));
      expect(undos, 1);
      expect(
        tester.getSize(find.byType(ZinweTaskCard)).height,
        greaterThanOrEqualTo(64),
      );

      await tester.pumpWidget(
        _host(
          const ZinweTaskCard(title: 'Call Lumen', done: true, locked: true),
        ),
      );
      expect(find.textContaining('Undo'), findsNothing);
      expect(find.bySemanticsLabel('Locked'), findsOneWidget);
    });

    test('countdown is m:ss', () {
      expect(ZinweTaskCard.countdown(const Duration(seconds: 65)), '1:05');
      expect(ZinweTaskCard.countdown(Duration.zero), '0:00');
    });

    testWidgets('section header in capitals with its count', (tester) async {
      await tester.pumpWidget(
        _host(const ZinweSectionHeader('Open', count: 3)),
      );
      expect(find.text('OPEN · 3'), findsOneWidget);
    });
  });

  group('ZinweSheet', () {
    testWidgets('opens over the scrim with title and Close; Close pops', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ZinweTheme.light(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showZinweSheet<void>(
                    context: context,
                    title: 'New task',
                    builder: (_) => const Text('What needs doing?'),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('New task'), findsOneWidget);
      expect(find.text('What needs doing?'), findsOneWidget);
      final barrier = tester.widget<ModalBarrier>(
        find.byType(ModalBarrier).last,
      );
      expect(barrier.color, ZinweColors.scrim);
      expect(tester.getSize(find.byTooltip('Close')), const Size(44, 44));
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('New task'), findsNothing);
    });
  });

  group('undo toast (L2)', () {
    testWidgets('"Done · Undo": Undo calls back and hides; it goes after '
        '3 s by itself', (tester) async {
      var undos = 0;
      late BuildContext ctx;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) {
              ctx = context;
              return const SizedBox.expand();
            },
          ),
        ),
      );
      showZinweUndoToast(ctx, word: 'Done', onUndo: () => undos++);
      await tester.pump();
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('·'), findsOneWidget);
      final toast = tester.getRect(find.byType(ZinweUndoToast));
      expect(toast.height, 52);
      expect(toast.left, 16);
      await tester.tap(find.text('Undo'));
      await tester.pump();
      expect(undos, 1);
      expect(find.byType(ZinweUndoToast), findsNothing);

      showZinweUndoToast(ctx, word: 'Approved', onUndo: () => undos++);
      await tester.pump();
      expect(find.text('Approved'), findsOneWidget);
      // A new one replaces it.
      showZinweUndoToast(ctx, word: 'Reopened', onUndo: () => undos++);
      await tester.pump();
      expect(find.byType(ZinweUndoToast), findsOneWidget);
      expect(find.text('Reopened'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(find.byType(ZinweUndoToast), findsNothing);
      expect(undos, 1);
    });

    testWidgets('spacing as on the Tasks board: 8 px tick → word → dot → '
        '"Undo" (the board pulls the button back by its own padding)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(ZinweUndoToast(word: 'Done', onUndo: () {})),
      );
      final tick = tester.getRect(find.byIcon(Icons.check));
      final word = tester.getRect(find.text('Done'));
      final dot = tester.getRect(find.text('·'));
      final undo = tester.getRect(find.text('Undo'));
      expect(word.left - tick.right, 8);
      expect(dot.left - word.right, 8);
      expect(undo.left - dot.right, 8);
    });
  });

  testWidgets('offline banner says how many changes wait', (tester) async {
    var retries = 0;
    await tester.pumpWidget(
      _host(ZinweOfflineBanner(waiting: 2, onRetry: () => retries++)),
    );
    expect(
      find.text("You're offline. Changes send when you're back. · 2 waiting"),
      findsOneWidget,
    );
    await tester.tap(find.text('Retry'));
    expect(retries, 1);
  });

  testWidgets('empty state: orange-tint circle and the orange button', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        ZinweEmptyState(
          title: 'No tasks yet',
          message: 'Tasks from Ananya show here.',
          actionLabel: 'New task',
          onAction: () {},
        ),
      ),
    );
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(
      button.style!.backgroundColor!.resolve(const <WidgetState>{}),
      ZinweColors.accent,
    );
    expect(tester.getSize(find.byType(FilledButton)).height, 48);
  });
}
