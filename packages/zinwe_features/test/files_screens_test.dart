// MB9b / MB10b / MB11 on the screens: smart chips and the Secret card on a
// line, the voice-note player, the task checklist and attachments, the
// attach sheet, `/drive` in the composer, upload bubbles and the Day board.
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';
import 'package:zinwe_features/zinwe_features.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import 'fakes.dart';

void main() {
  final now = DateTime(2026, 12, 22, 15);
  final chats = [
    ChatSummary(
      key: 'g12',
      title: 'Design team',
      group: true,
      lastAt: DateTime(2026, 12, 22, 14),
    ),
    ChatSummary(
      key: 'g13',
      title: 'Karan Mehta',
      lastAt: DateTime(2026, 12, 22, 13),
    ),
  ];

  Future<FakeChatRepo> openThread(
    WidgetTester tester, {
    List<ChatLineView> lines = const [],
    String key = 'g12',
    String title = 'Design team',
    FakeFilesRepo? files,
    FakePicking? picking,
    FakeVoice? voice,
    FilesSend send = FilesSend.drive,
    ValueChanged<Uri>? onOpenLink,
    ValueChanged<int>? onOpenSecret,
  }) async {
    final repo = FakeChatRepo(chats: chats, lines: lines);
    await tester.pumpWidget(
      host(
        ChatThreadScreen(
          chatKey: key,
          title: title,
          now: () => now,
          onOpenLink: onOpenLink,
          onOpenSecret: onOpenSecret,
        ),
        [chatRepoProvider.overrideWithValue(repo)],
        files: files,
        picking: picking,
        voice: voice,
        send: send,
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  group('smart lines and the Secret card (MB9b)', () {
    testWidgets('a phone number gets a "Phone number" chip; Call opens '
        'tel:', (tester) async {
      final opened = <Uri>[];
      await openThread(
        tester,
        lines: [
          ChatLineView(
            id: 40,
            body: 'Call me on +91 98765 43210',
            at: DateTime(2026, 12, 22, 14),
            sender: 'Karan Mehta',
          ),
        ],
        onOpenLink: opened.add,
      );
      expect(find.text('Phone number'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Call'));
      await tester.pumpAndSettle();
      expect(opened.single.scheme, 'tel');
      expect(opened.single.toString(), contains('9876543210'));
    });

    testWidgets('a plain line has no smart content', (tester) async {
      await openThread(
        tester,
        lines: [
          ChatLineView(
            id: 40,
            body: 'On it',
            at: DateTime(2026, 12, 22, 14),
            sender: 'Karan Mehta',
          ),
        ],
      );
      expect(find.byType(SmartLine), findsNothing);
      expect(find.byType(ZinweSmartChip), findsNothing);
    });

    testWidgets('a Secret card line shows its title only and opens in '
        'Notes', (tester) async {
      final opened = <int>[];
      await openThread(
        tester,
        lines: [
          ChatLineView(
            id: 41,
            body: '',
            at: DateTime(2026, 12, 22, 14),
            sender: 'Karan Mehta',
            secret: const SecretCardRef(noteId: 77, title: 'Wi-Fi password'),
          ),
        ],
        onOpenSecret: opened.add,
      );
      expect(
        find.bySemanticsLabel('Secret card, Wi-Fi password. Opens in Notes'),
        findsOneWidget,
      );
      await tester.tap(find.byType(ZinweSecretCardBubble));
      await tester.pumpAndSettle();
      expect(opened, [77]);
    });
  });

  group('voice-note player (MB9b, C46)', () {
    ChatLineView voiceLine(ChatFile f) => ChatLineView(
      id: 50,
      body: '',
      at: DateTime(2026, 12, 22, 14),
      sender: 'Asha Rao',
      file: f,
    );

    testWidgets('play fetches, loads and plays; speed goes 1× → 1.5× → 2× '
        '→ 1× on a 48 dp pill', (tester) async {
      final files = FakeFilesRepo();
      final voice = FakeVoice();
      await openThread(
        tester,
        lines: [
          voiceLine(
            chatFile('v-1', name: 'note.webm', kind: 'audio', durationS: 31),
          ),
        ],
        files: files,
        voice: voice,
      );
      expect(find.text('0:31'), findsOneWidget);
      expect(find.text('1×'), findsOneWidget);
      final pill = tester.getSize(find.byKey(const ValueKey('voice-speed')));
      expect(pill.width, greaterThanOrEqualTo(48));
      expect(pill.height, greaterThanOrEqualTo(48));
      await tester.tap(find.bySemanticsLabel('Play voice note'));
      await tester.pumpAndSettle();
      expect(files.calls, ['fetch v-1']);
      expect(voice.calls, [
        'load /cache/opened/v-1-note.webm',
        'speed 1.0',
        'play',
      ]);
      voice.pos.add(const Duration(seconds: 12));
      await tester.pumpAndSettle();
      expect(find.text('0:12 / 0:31'), findsOneWidget);
      expect(find.bySemanticsLabel('Pause voice note'), findsOneWidget);
      for (final want in ['1.5×', '2×', '1×']) {
        await tester.tap(find.byKey(const ValueKey('voice-speed')));
        await tester.pump();
        expect(find.text(want), findsOneWidget);
      }
      expect(voice.calls.where((c) => c.startsWith('speed')).toList(), [
        'speed 1.0',
        'speed 1.5',
        'speed 2.0',
        'speed 1.0',
      ]);
      await tester.tap(find.bySemanticsLabel('Pause voice note'));
      await tester.pump();
      expect(voice.calls.last, 'pause');
    });

    testWidgets('PC-held note with the holder offline says so and checks '
        'again every 30 s', (tester) async {
      final files = FakeFilesRepo(online: false);
      final voice = FakeVoice();
      await openThread(
        tester,
        lines: [
          voiceLine(
            chatFile(
              'v-2',
              name: 'note.webm',
              kind: 'audio',
              store: 'pc',
              drive: 'none',
              durationS: 9,
            ),
          ),
        ],
        files: files,
        voice: voice,
      );
      await tester.tap(find.bySemanticsLabel('Play voice note'));
      await tester.pumpAndSettle();
      expect(
        find.text('Asha’s PC is off. This plays when it is on again.'),
        findsOneWidget,
      );
      expect(voice.calls, isEmpty);
      files.online = true;
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(files.calls, ['online v-2', 'online v-2']);
      expect(
        find.text('Asha’s PC is off. This plays when it is on again.'),
        findsNothing,
      );
    });

    testWidgets('a note no longer shared cannot play', (tester) async {
      final files = FakeFilesRepo()
        ..refuseFetch = const FileRefusal('gone', gone: true);
      await openThread(
        tester,
        lines: [
          voiceLine(
            chatFile('v-3', name: 'note.webm', kind: 'audio', durationS: 9),
          ),
        ],
        files: files,
        voice: FakeVoice(),
      );
      await tester.tap(find.bySemanticsLabel('Play voice note'));
      await tester.pumpAndSettle();
      expect(find.text(voiceGone), findsOneWidget);
    });

    test('waveBars matches the web (voiceNote.ts)', () {
      final bars = waveBars('3f2a9c1e-0b7d-4e55-9a31-2c8f6d0e4b12', 8);
      expect(bars.map((b) => (b * 100).round() / 100).toList(), [
        0.21,
        0.22,
        0.41,
        0.2,
        0.55,
        0.3,
        0.22,
        0.24,
      ]);
      expect(waveBars('', 4).map((b) => (b * 100).round() / 100).toList(), [
        0.2,
        0.28,
        0.47,
        0.2,
      ]);
    });
  });

  group('files in a chat (MB10b / MB11)', () {
    testWidgets('a Drive file opens through the ticket in another app', (
      tester,
    ) async {
      final files = FakeFilesRepo();
      await openThread(
        tester,
        lines: [
          ChatLineView(
            id: 60,
            body: '',
            at: DateTime(2026, 12, 22, 14),
            sender: 'Asha Rao',
            file: chatFile('f-1', name: 'quote.pdf', kind: 'pdf'),
          ),
        ],
        files: files,
      );
      expect(find.text('quote.pdf'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Open'));
      await tester.pumpAndSettle();
      expect(files.calls, ['fetch f-1', 'open /cache/opened/f-1-quote.pdf']);
    });

    testWidgets('a file no longer shared says so and does not open', (
      tester,
    ) async {
      final files = FakeFilesRepo();
      await openThread(
        tester,
        lines: [
          ChatLineView(
            id: 60,
            body: '',
            at: DateTime(2026, 12, 22, 14),
            sender: 'Asha Rao',
            file: chatFile(
              'f-2',
              name: 'old.pdf',
              kind: 'pdf',
              available: false,
            ),
          ),
        ],
        files: files,
      );
      expect(find.text("This file isn't shared any more."), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Open'), findsNothing);
      expect(files.calls, isEmpty);
    });

    testWidgets('the attach sheet: Camera uploads to the group with its '
        'chat key; the footer names the company Drive', (tester) async {
      final files = FakeFilesRepo();
      final picking = FakePicking();
      await openThread(tester, files: files, picking: picking);
      await tester.tap(find.byKey(const ValueKey('composer-plus')));
      await tester.pumpAndSettle();
      expect(find.text('Add to this chat'), findsOneWidget);
      expect(
        find.text(
          'Photos and files you send go to Kitecrest’s Google Drive, so '
          'everyone can open them.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('attach-camera')));
      await tester.pumpAndSettle();
      expect(picking.calls, ['camera']);
      expect(files.calls, ['upload site.jpg {"kind":"group","id":12} g12']);
    });

    testWidgets('a direct chat refuses phone uploads (DR7) but keeps Google '
        'Drive', (tester) async {
      final files = FakeFilesRepo();
      final picking = FakePicking();
      await openThread(
        tester,
        key: 'g13',
        title: 'Karan Mehta',
        files: files,
        picking: picking,
      );
      await tester.tap(find.byKey(const ValueKey('composer-plus')));
      await tester.pumpAndSettle();
      expect(find.text(refusalText('direct_chat')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('attach-camera')));
      await tester.pumpAndSettle();
      expect(picking.calls, isEmpty);
      expect(files.calls, isEmpty);
      final drive = tester.widget<ZinweAttachTile>(
        find.byKey(const ValueKey('attach-drive')),
      );
      expect(drive.onTap, isNotNull);
    });

    testWidgets('files_send none: Camera / Gallery / Files and Google Drive '
        'are off; /drive is plain text (v20 §1.1)', (tester) async {
      final files = FakeFilesRepo();
      await openThread(tester, send: FilesSend.none, files: files);
      await tester.enterText(
        find.byKey(const ValueKey('composer-field')),
        '/drive inv',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('composer-drive')), findsNothing);
      expect(files.calls, isEmpty, reason: 'no Drive search');
      expect(find.byKey(const ValueKey('composer-send')), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('composer-field')), '');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('composer-plus')));
      await tester.pumpAndSettle();
      for (final k in [
        'attach-camera',
        'attach-gallery',
        'attach-files',
        'attach-drive',
      ]) {
        expect(
          tester.widget<ZinweAttachTile>(find.byKey(ValueKey(k))).onTap,
          isNull,
        );
      }
      expect(
        find.text('Add files from the Zinwe app on your PC.'),
        findsOneWidget,
      );
    });

    testWidgets('a chat whose kind is not known yet counts as direct: phone '
        'uploads are refused (DR7), not sent to a 404', (tester) async {
      final files = FakeFilesRepo();
      final picking = FakePicking();
      await openThread(
        tester,
        key: 'g99',
        title: 'Someone',
        files: files,
        picking: picking,
      );
      await tester.tap(find.byKey(const ValueKey('composer-plus')));
      await tester.pumpAndSettle();
      expect(find.text(refusalText('direct_chat')), findsOneWidget);
      expect(
        tester
            .widget<ZinweAttachTile>(
              find.byKey(const ValueKey('attach-camera')),
            )
            .onTap,
        isNull,
      );
    });

    testWidgets('/drive while replying: the file goes as the reply', (
      tester,
    ) async {
      final files = FakeFilesRepo(
        hits: [FileSearchHit(file: chatFile('f-9', name: 'invoice-dec.pdf'))],
      );
      final repo = await openThread(
        tester,
        files: files,
        lines: [
          ChatLineView(
            id: 40,
            body: 'Which invoice?',
            at: DateTime(2026, 12, 22, 14),
            sender: 'Karan Mehta',
          ),
        ],
      );
      await tester.longPress(find.text('Which invoice?'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reply'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('composer-field')),
        '/drive inv',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('drive-f-9')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('composer-send')));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('drive g12 f-9 "" reply:40'));
      expect(find.text('Replying to Karan Mehta'), findsNothing);
    });

    testWidgets('/drive in the composer: search, pick, the chip, send by '
        'file_ref', (tester) async {
      final files = FakeFilesRepo(
        hits: [
          FileSearchHit(
            file: chatFile('f-9', name: 'invoice-dec.pdf', kind: 'pdf'),
            place: const FilePlace(kind: 'group', id: 3, name: 'Accounts'),
          ),
          FileSearchHit(file: chatFile('f-8', name: 'logo.png')),
        ],
      );
      final repo = await openThread(tester, files: files);
      await tester.enterText(
        find.byKey(const ValueKey('composer-field')),
        '/drive inv',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('composer-drive')), findsOneWidget);
      expect(files.calls.last, 'search "inv"');
      expect(find.byKey(const ValueKey('drive-f-9')), findsOneWidget);
      expect(find.byKey(const ValueKey('drive-f-8')), findsNothing);
      expect(find.byKey(const ValueKey('composer-send')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('drive-f-9')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('composer-drive')), findsNothing);
      expect(find.byKey(const ValueKey('composer-drive-file')), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('composer-field')),
        'This one',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('composer-send')));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('drive g12 f-9 "This one"'));
      expect(find.byKey(const ValueKey('composer-drive-file')), findsNothing);
    });

    testWidgets('an upload on its way shows as my bubble with Cancel; a '
        'stopped one has Try again', (tester) async {
      final files = FakeFilesRepo();
      final at = DateTime.utc(2026, 12, 22, 9);
      files.held = [
        UploadJob(
          id: 'u-1',
          path: '/tmp/site.jpg',
          name: 'site.jpg',
          size: 2400000,
          target: const FileTarget.group(12),
          createdAt: at,
          convKey: 'g12',
          phase: UploadPhase.uploading,
          sent: 1200000,
        ),
        UploadJob(
          id: 'u-2',
          path: '/tmp/plan.pdf',
          name: 'plan.pdf',
          size: 1000,
          target: const FileTarget.group(12),
          createdAt: at,
          convKey: 'g12',
          phase: UploadPhase.failed,
          problem: "Couldn't upload this. Try again.",
        ),
        UploadJob(
          id: 'u-3',
          path: '/tmp/other.pdf',
          name: 'other.pdf',
          size: 1000,
          target: const FileTarget.group(14),
          createdAt: at,
          convKey: 'g14',
        ),
      ];
      await openThread(tester, files: files);
      expect(find.text('site.jpg'), findsOneWidget);
      expect(find.text('plan.pdf'), findsOneWidget);
      expect(find.text('other.pdf'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      await tester.tap(find.byTooltip('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Try again'));
      await tester.pumpAndSettle();
      expect(files.calls, ['cancel u-1', 'retry u-2']);
      expect(find.text('Not sent · Tap to retry'), findsNothing);
    });

    testWidgets('a waiting upload that hit a problem (Google busy) shows why '
        'and Try again, with no bar', (tester) async {
      final files = FakeFilesRepo();
      files.held = [
        UploadJob(
          id: 'u-4',
          path: '/tmp/site.jpg',
          name: 'site.jpg',
          size: 2400000,
          target: const FileTarget.group(12),
          createdAt: DateTime.utc(2026, 12, 22, 9),
          convKey: 'g12',
          sent: 1200000,
          problem: 'Waiting for the connection to send this file.',
        ),
      ];
      await openThread(tester, files: files);
      expect(
        find.text('Waiting for the connection to send this file.'),
        findsOneWidget,
      );
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await tester.tap(find.widgetWithText(TextButton, 'Try again'));
      await tester.pumpAndSettle();
      expect(files.calls, ['retry u-4']);
    });
  });

  group('TaskOpen checklist and attachments (MB10b)', () {
    Future<void> openTask(
      WidgetTester tester,
      FakeTasksRepo repo, {
      FakeFilesRepo? files,
      FakePicking? picking,
    }) async {
      await tester.pumpWidget(
        host(
          const TaskOpenScreen(
            taskId: 9,
            ownerName: 'Vishal',
            tick: Duration(days: 1),
          ),
          [tasksRepoProvider.overrideWithValue(repo)],
          files: files,
          picking: picking,
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('header "Checklist · N of M done", who ticked, "Your turn" '
        'in order, only me.can_tick may be ticked', (tester) async {
      final at = DateTime.now().toUtc().toIso8601String();
      final repo = FakeTasksRepo([
        task(
          9,
          kind: 'assigned',
          inOrder: true,
          me: {
            'member_id': 4,
            'can_tick': [52],
          },
          steps: [
            {
              'id': 51,
              'title': 'Draft',
              'done': true,
              'done_by_id': 4,
              'done_at': at,
            },
            {'id': 52, 'title': 'Check', 'done': false},
            {'id': 53, 'title': 'Send', 'done': false},
          ],
        ),
      ]);
      await openTask(tester, repo);
      expect(find.text('CHECKLIST · 1 OF 3 DONE'), findsOneWidget);
      expect(find.textContaining('You · '), findsOneWidget);
      expect(find.text('Your turn'), findsOneWidget);
      final step53 = find.byKey(const ValueKey('step-53'));
      await tester.ensureVisible(step53);
      await tester.tap(step53);
      await tester.pumpAndSettle();
      expect(repo.calls, isEmpty);
      final step52 = find.byKey(const ValueKey('step-52'));
      await tester.tap(step52);
      await tester.pumpAndSettle();
      expect(repo.calls, ['tick 9 52 true']);
    });

    Map<String, Object?> att(String id, String name, {int? by}) => {
      'id': id,
      'name': name,
      'size': 1000,
      'kind': 'pdf',
      'store': 'drive',
      'drive': {'state': 'ready'},
      'state': 'ready',
      'available': true,
      'added_by': 'member',
      'by_member_id': ?by,
    };

    testWidgets('attachments: Open fetches and opens; Remove on my own '
        'file only', (tester) async {
      final files = FakeFilesRepo();
      final repo = FakeTasksRepo([
        task(
          9,
          kind: 'assigned',
          attachments: [att('f-1', 'brief.pdf', by: 4), att('f-2', 'spec.pdf')],
        ),
      ]);
      await openTask(tester, repo, files: files);
      final head = find.byKey(const ValueKey('task-attachments'));
      await tester.ensureVisible(head);
      expect(find.text('brief.pdf'), findsOneWidget);
      expect(find.text('spec.pdf'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('att-f-2')),
          matching: find.widgetWithText(TextButton, 'Open'),
        ),
      );
      await tester.pumpAndSettle();
      expect(files.calls, ['fetch f-2', 'open /cache/opened/f-2-spec.pdf']);
      final mine = find.descendant(
        of: find.byKey(const ValueKey('att-f-1')),
        matching: find.byTooltip('Remove'),
      );
      final theirs = find.descendant(
        of: find.byKey(const ValueKey('att-f-2')),
        matching: find.byTooltip('Remove'),
      );
      expect(theirs, findsNothing);
      await tester.ensureVisible(mine);
      await tester.tap(mine);
      await tester.pumpAndSettle();
      expect(repo.calls, ['detach 9 f-1']);
    });

    testWidgets('Add on a shared task uploads to the task; Google Drive '
        'attaches by file_ref', (tester) async {
      final files = FakeFilesRepo(
        hits: [FileSearchHit(file: chatFile('f-9', name: 'rate-card.pdf'))],
      );
      final repo = FakeTasksRepo([task(9, kind: 'assigned')]);
      await openTask(tester, repo, files: files);
      final add = find.byKey(const ValueKey('task-add-file'));
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(find.text('Add to this task'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('attach-files')));
      await tester.pumpAndSettle();
      expect(files.calls, ['upload site.jpg {"kind":"task","id":9} null']);

      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('attach-drive')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('drive-search')),
        'rate',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('drive-f-9')));
      await tester.pumpAndSettle();
      expect(repo.calls, ['attach 9 f-9']);
    });

    testWidgets('a private personal task keeps files on the PC (DR7)', (
      tester,
    ) async {
      final files = FakeFilesRepo();
      final picking = FakePicking();
      final repo = FakeTasksRepo([task(9)]);
      await openTask(tester, repo, files: files, picking: picking);
      final add = find.byKey(const ValueKey('task-add-file'));
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(find.text(refusalText('private_task')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('attach-gallery')));
      await tester.pumpAndSettle();
      expect(picking.calls, isEmpty);
      expect(files.calls, isEmpty);
    });
  });

  testWidgets('AddTask: the board words "Attachments · optional"; Google '
      'Drive is off with files_send none', (tester) async {
    await tester.pumpWidget(
      host(
        Scaffold(
          body: SingleChildScrollView(
            child: AddTaskSheet(repo: FakeTasksRepo([]), ownerName: 'Vishal'),
          ),
        ),
        const [],
        files: FakeFilesRepo(),
        send: FilesSend.none,
      ),
    );
    expect(find.text('Attachments · optional'), findsOneWidget);
    expect(find.text('Files'), findsNothing);
    final add = tester.widget<TextButton>(
      find.byKey(const ValueKey('add-drive')),
    );
    expect(add.onPressed, isNull);
  });

  testWidgets('AddTask: files from Google Drive go as attachment_refs; one '
      'can be taken off again', (tester) async {
    final files = FakeFilesRepo(
      hits: [
        FileSearchHit(file: chatFile('f-9', name: 'rate-card.pdf')),
        FileSearchHit(file: chatFile('f-8', name: 'rates-old.pdf')),
      ],
    );
    final repo = FakeTasksRepo([]);
    await tester.pumpWidget(
      host(
        Scaffold(
          body: SingleChildScrollView(
            child: AddTaskSheet(repo: repo, ownerName: 'Vishal'),
          ),
        ),
        const [],
        files: files,
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('add-title')),
      'Send the rates',
    );
    for (final id in ['f-9', 'f-8']) {
      final add = find.byKey(const ValueKey('add-drive'));
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('drive-search')),
        'rate',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('drive-$id')));
      await tester.pumpAndSettle();
    }
    final off = find.descendant(
      of: find.byKey(const ValueKey('add-file-f-8')),
      matching: find.byTooltip('Remove'),
    );
    await tester.ensureVisible(off);
    await tester.tap(off);
    await tester.pumpAndSettle();
    final save = find.byKey(const ValueKey('add-save'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repo.created.single.attachmentRefs, ['f-9']);
    expect(repo.created.single.toJson()['attachment_refs'], ['f-9']);
  });

  group('Day board (MB10b, tasks §6.3)', () {
    Future<FakeTasksRepo> openBoard(WidgetTester tester) async {
      final repo = FakeTasksRepo([], now: now)
        ..board = [
          task(1, title: 'Call the printer', board: {'lane': 'today'}),
          task(2, title: 'Order chairs', board: {'lane': 'today'}),
          task(3, title: 'Plan offsite', board: {'lane': 'next'}),
          task(
            4,
            title: 'Pay rent',
            status: 'done',
            board: {'lane': 'done'},
            undo: {'activity_id': 88, 'seconds_left': 200},
          ),
        ];
      await tester.pumpWidget(
        host(DayBoardScreen(ownerName: 'Vishal', now: () => now), [
          tasksRepoProvider.overrideWithValue(repo),
        ]),
      );
      await tester.pumpAndSettle();
      return repo;
    }

    test('a tile part-way through its checklist says "Checklist" (L43, '
        'L69c), not "Step"', () {
      final t = task(
        5,
        status: 'progress',
        steps: [
          {'id': 1, 'title': 'a', 'done': true},
          {'id': 2, 'title': 'b', 'done': false},
          {'id': 3, 'title': 'c', 'done': false},
        ],
      );
      expect(dayStatus(t, 'Vishal'), 'Checklist · 1 of 3 done');
    });

    testWidgets('lanes with counts; Today shows its tiles', (tester) async {
      final repo = await openBoard(tester);
      expect(find.text('Day board'), findsOneWidget);
      expect(find.text('Tue 22 Dec'), findsOneWidget);
      expect(find.text('Today 2'), findsOneWidget);
      expect(find.text('Next 1'), findsOneWidget);
      expect(find.text('Done 1'), findsOneWidget);
      expect(find.text('Call the printer'), findsOneWidget);
      expect(find.text('Plan offsite'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('lane-1')));
      await tester.pumpAndSettle();
      expect(find.text('Plan offsite'), findsOneWidget);
      expect(repo.calls, ['day']);
    });

    testWidgets('hold a tile, tap Next: placed there (due date untouched)', (
      tester,
    ) async {
      final repo = await openBoard(tester);
      await tester.longPress(find.text('Order chairs'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('day-holding')), findsOneWidget);
      expect(find.textContaining('Holding “Order chairs”'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('lane-1')));
      await tester.pumpAndSettle();
      expect(repo.calls, ['day', 'place 2 next after:null', 'day']);
      expect(find.byKey(const ValueKey('day-holding')), findsNothing);
    });

    testWidgets('to Done marks it done; out of Done undoes it', (tester) async {
      final repo = await openBoard(tester);
      await tester.longPress(find.text('Call the printer'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lane-2')));
      await tester.pumpAndSettle();
      expect(repo.calls, ['day', 'done 1', 'day']);
      expect(find.text('Marked done.'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('lane-2')));
      await tester.pumpAndSettle();
      await tester.longPress(find.text('Pay rent'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lane-0')));
      await tester.pumpAndSettle();
      expect(repo.calls.sublist(3), ['undo 4 88', 'day']);
    });

    testWidgets('a locked undo says so and nothing reloads', (tester) async {
      final repo = await openBoard(tester);
      repo.undoAnswer = UndoOutcome.locked;
      await tester.tap(find.byKey(const ValueKey('lane-2')));
      await tester.pumpAndSettle();
      await tester.longPress(find.text('Pay rent'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lane-1')));
      await tester.pumpAndSettle();
      expect(repo.calls, ['day', 'undo 4 88']);
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('screen readers get Move actions on each tile', (tester) async {
      final handle = tester.ensureSemantics();
      final repo = await openBoard(tester);
      await tester.tap(find.byKey(const ValueKey('lane-1')));
      await tester.pumpAndSettle();
      final tile = find.byKey(const ValueKey('day-3'));
      final data = tester.getSemantics(tile).getSemanticsData();
      final actions = {
        for (final id in data.customSemanticsActionIds ?? const <int>[])
          CustomSemanticsAction.getAction(id)!.label: id,
      };
      expect(actions.keys, containsAll(['Move to Today', 'Move to Done']));
      expect(actions.keys, isNot(contains('Move to Next')));
      final node = tester.getSemantics(tile);
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        actions['Move to Today'],
      );
      await tester.pumpAndSettle();
      expect(repo.calls, ['day', 'place 3 today after:null', 'day']);
      handle.dispose();
    });
  });
}
