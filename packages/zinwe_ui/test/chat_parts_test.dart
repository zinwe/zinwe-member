// MB9b / MB10b parts as on the OK'd app boards (ChatThread, TaskOpen) and
// biz Day board: smart chips, file cards, the voice note, the Secret card,
// the attach sheet, checklist rows, lane tabs and day tiles.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

Widget _host(Widget child) => MaterialApp(
  theme: ZinweTheme.light(),
  home: Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: child,
    ),
  ),
);

void main() {
  testWidgets('smart chip: label, value, its action and Copy', (tester) async {
    final taps = <String>[];
    await tester.pumpWidget(
      _host(
        ZinweSmartChip(
          label: 'Phone number',
          value: '+91 98765 43210',
          action: 'Call',
          onAction: () => taps.add('call'),
          onCopy: () => taps.add('copy'),
        ),
      ),
    );
    expect(find.text('Phone number'), findsOneWidget);
    expect(find.text('+91 98765 43210'), findsOneWidget);
    await tester.tap(find.text('Call'));
    await tester.tap(find.byTooltip('Copy'));
    expect(taps, ['call', 'copy']);
    expect(
      find.bySemanticsLabel('Phone number, +91 98765 43210'),
      findsOneWidget,
    );
  });

  testWidgets('a sign-in code chip is big with Copy only', (tester) async {
    await tester.pumpWidget(
      _host(
        const ZinweSmartChip(
          label: 'Sign-in code',
          value: '482 913',
          big: true,
        ),
      ),
    );
    final style = tester.widget<Text>(find.text('482 913')).style!;
    expect(style.fontSize, 22);
    expect(find.byType(TextButton), findsNothing);
    expect(find.byTooltip('Copy'), findsOneWidget);
  });

  testWidgets('code and link cards', (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      _host(
        Column(
          children: [
            const ZinweCodeCard(code: 'npm run build'),
            ZinweLinkCard(
              url: 'https://zinwe.io/pricing',
              title: 'Pricing',
              onTap: () => opened++,
            ),
          ],
        ),
      ),
    );
    expect(find.text('npm run build'), findsOneWidget);
    expect(find.byTooltip('Copy code'), findsOneWidget);
    expect(find.text('zinwe.io'), findsOneWidget);
    await tester.tap(find.text('Pricing'));
    expect(opened, 1);
  });

  testWidgets('file card: Open; uploading shows a bar and Cancel; stopped '
      'shows the reason and Try again', (tester) async {
    final taps = <String>[];
    await tester.pumpWidget(
      _host(
        Column(
          children: [
            ZinweFileCard(
              name: 'lumen-hero-v3.png',
              subtitle: '2.4 MB · on Google Drive',
              kind: 'image',
              onAction: () => taps.add('open'),
            ),
            ZinweFileCard(
              key: const ValueKey('up'),
              name: 'site.jpg',
              subtitle: '3 MB · uploading',
              progress: 0.4,
              onCancel: () => taps.add('cancel'),
            ),
            ZinweFileCard(
              name: 'plan.pdf',
              subtitle: '1 MB',
              problem: "This file couldn't be sent. Try again.",
              onRetry: () => taps.add('retry'),
            ),
          ],
        ),
      ),
    );
    expect(find.byIcon(Icons.image_outlined), findsOneWidget);
    await tester.tap(find.text('Open'));
    await tester.tap(find.byTooltip('Cancel'));
    await tester.tap(find.text('Try again'));
    expect(taps, ['open', 'cancel', 'retry']);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, 0.4);
    expect(find.bySemanticsLabel('Uploading'), findsOneWidget);
  });

  testWidgets('voice note: 36 bars, the length until played, then '
      'position / length; the speed pill (1×, 48 dp)', (tester) async {
    final taps = <String>[];
    Widget bar({bool started = false, double speed = 1}) => _host(
      ZinweVoiceNoteBar(
        bars: List.filled(36, 0.5),
        duration: const Duration(seconds: 31),
        position: const Duration(seconds: 12),
        started: started,
        speed: speed,
        onToggle: () => taps.add('play'),
        onSpeed: () => taps.add('speed'),
      ),
    );
    await tester.pumpWidget(bar());
    expect(find.text('0:31'), findsOneWidget);
    expect(find.text('1×'), findsOneWidget);
    final pill = tester.getSize(find.byKey(const ValueKey('voice-speed')));
    expect(pill.width, greaterThanOrEqualTo(48), reason: '48 dp tap area');
    expect(pill.height, greaterThanOrEqualTo(48));
    await tester.tap(find.bySemanticsLabel('Play voice note'));
    await tester.tap(find.byKey(const ValueKey('voice-speed')));
    expect(taps, ['play', 'speed']);

    await tester.pumpWidget(bar(started: true, speed: 1.5));
    expect(find.text('0:12 / 0:31'), findsOneWidget);
    expect(find.text('1.5×'), findsOneWidget);
    expect(ZinweVoiceNoteBar.speedLabel(2), '2×');
    expect(ZinweVoiceNoteBar.clock(const Duration(seconds: 75)), '1:15');
  });

  testWidgets('Secret card bubble: the label only, never a value; opens in '
      'Notes', (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      _host(
        ZinweSecretCardBubble(title: 'Office Wi-Fi', onOpen: () => opened++),
      ),
    );
    expect(find.text('Secret card'), findsOneWidget);
    expect(find.text('Office Wi-Fi'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(
      find.bySemanticsLabel('Secret card, Office Wi-Fi. Opens in Notes'),
      findsOneWidget,
    );
    await tester.tap(find.text('Office Wi-Fi'));
    expect(opened, 1);
  });

  testWidgets('a bubble holds an attachment and chips under the words', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ZinweChatBubble(
          body: '',
          time: '2:36 PM',
          mine: true,
          attachment: ZinweFileCard(name: 'a.pdf', subtitle: '1 MB'),
          below: [ZinweCodeCard(code: 'x = 1')],
        ),
      ),
    );
    expect(find.text('a.pdf'), findsOneWidget);
    expect(find.text('x = 1'), findsOneWidget);
  });

  testWidgets('attach grid: six tiles, three a row, the Drive line; a tile '
      'with no action is greyed', (tester) async {
    final taps = <String>[];
    await tester.pumpWidget(
      _host(
        ZinweAttachGrid(
          footer:
              "Photos and files you send go to Kitecrest's Google Drive, so "
              'everyone can open them.',
          tiles: [
            ZinweAttachTile(
              icon: Icons.photo_camera_outlined,
              label: 'Camera',
              onTap: () => taps.add('camera'),
            ),
            const ZinweAttachTile(icon: Icons.photo_outlined, label: 'Gallery'),
            const ZinweAttachTile(icon: Icons.folder_outlined, label: 'Files'),
            const ZinweAttachTile(
              icon: Icons.add_to_drive,
              label: 'Google Drive',
            ),
            const ZinweAttachTile(icon: Icons.task_alt, label: 'New task'),
            const ZinweAttachTile(icon: Icons.sticky_note_2, label: 'A note'),
          ],
        ),
      ),
    );
    for (final l in [
      'Camera',
      'Gallery',
      'Files',
      'Google Drive',
      'New task',
      'A note',
    ]) {
      expect(find.text(l), findsOneWidget);
    }
    expect(
      tester.getTopLeft(find.text('Google Drive')).dy,
      greaterThan(tester.getTopLeft(find.text('Camera')).dy),
    );
    await tester.tap(find.text('Camera'));
    await tester.tap(find.text('Gallery'));
    expect(taps, ['camera']);
    expect(find.textContaining("Kitecrest's Google Drive"), findsOneWidget);
  });

  testWidgets('checklist rows: done with who and when; your turn; others '
      'locked', (tester) async {
    var ticks = 0;
    await tester.pumpWidget(
      _host(
        Column(
          children: [
            const ZinweChecklistRow(
              title: 'Measure the wall',
              done: true,
              meta: 'You · 11:05 AM',
            ),
            ZinweChecklistRow(
              title: 'Order the paint',
              yourTurn: true,
              onTap: () => ticks++,
            ),
            const ZinweChecklistRow(title: 'Paint'),
          ],
        ),
      ),
    );
    expect(find.text('You · 11:05 AM'), findsOneWidget);
    expect(find.text('Your turn'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
    await tester.tap(find.text('Order the paint'));
    await tester.tap(find.text('Paint'));
    expect(ticks, 1);
  });

  testWidgets('lane tabs and day tiles: counts, late in red, hold to move', (
    tester,
  ) async {
    final picked = <int>[];
    var held = 0;
    Widget board({bool dropping = false}) => _host(
      Column(
        children: [
          ZinweLaneTabs(
            lanes: const [
              ZinweLane('Today', 3),
              ZinweLane('Next', 2),
              ZinweLane('Done', 4),
            ],
            selected: 0,
            dropping: dropping,
            onSelect: picked.add,
          ),
          ZinweDayTile(
            due: 'Late · Wed',
            late: true,
            title: 'Send the Lumen invoice',
            status: 'Waiting for your OK',
            initials: 'AS',
            onLongPress: () => held++,
          ),
        ],
      ),
    );
    await tester.pumpWidget(board());
    expect(find.text('Today 3'), findsOneWidget);
    expect(find.text('Done 4'), findsOneWidget);
    final due = tester.widget<Text>(find.text('Late · Wed'));
    expect(due.style!.color, ZinweColors.danger);
    await tester.longPress(find.text('Send the Lumen invoice'));
    expect(held, 1);
    await tester.pumpWidget(board(dropping: true));
    expect(find.bySemanticsLabel('Drop on Next'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('lane-1')));
    expect(picked, [1]);
  });
}
