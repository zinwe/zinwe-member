// MB9a: ChatList and ChatThread against the app boards (ChatList-all,
// ChatList-chatMenu, ChatThread-thread, ChatThread-reply), L43 (Seen) and
// L45 (no emoji).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
      unread: 3,
      pinned: true,
      lastText: 'Priya: Photos are resized',
      lastAt: DateTime(2026, 12, 22, 14, 5),
    ),
    ChatSummary(
      key: 'admin',
      title: 'Vishal',
      admin: true,
      lastText: 'See you tomorrow',
      lastAt: DateTime(2026, 12, 21, 18),
    ),
    ChatSummary(
      key: 'g13',
      title: 'Karan Mehta',
      muted: true,
      lastText: 'ok',
      lastAt: DateTime(2026, 12, 15, 9),
    ),
  ];

  testWidgets('ChatList: rows, times, unread badge; All / Unread N / Groups', (
    tester,
  ) async {
    final repo = FakeChatRepo(chats: chats);
    final opened = <String>[];
    await tester.pumpWidget(
      host(ChatListScreen(onOpen: opened.add, now: () => now), [
        chatRepoProvider.overrideWithValue(repo),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Chats'), findsOneWidget);
    expect(find.text('Design team'), findsOneWidget);
    expect(find.text('2:05 PM'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('15 Dec'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.byIcon(Icons.push_pin_outlined), findsOneWidget);
    expect(find.byIcon(Icons.notifications_off_outlined), findsOneWidget);

    await tester.tap(find.text('Unread 1'));
    await tester.pumpAndSettle();
    expect(find.text('Vishal'), findsNothing);
    expect(find.text('Design team'), findsOneWidget);

    await tester.tap(find.text('Groups'));
    await tester.pumpAndSettle();
    expect(find.text('Karan Mehta'), findsNothing);
    expect(find.text('Design team'), findsOneWidget);

    await tester.tap(find.text('Design team'));
    expect(opened, ['g12']);
  });

  testWidgets('ChatList long-press: Mute this chat, Unpin from the top, Mark '
      'as read', (tester) async {
    final repo = FakeChatRepo(chats: chats);
    await tester.pumpWidget(
      host(ChatListScreen(onOpen: (_) {}, now: () => now), [
        chatRepoProvider.overrideWithValue(repo),
      ]),
    );
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Design team'));
    await tester.pumpAndSettle();
    expect(find.text('Mute this chat'), findsOneWidget);
    expect(find.text('Unpin from the top'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('chat-mute')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as read'));
    await tester.pumpAndSettle();
    expect(repo.calls, ['mute g12 true', 'read g12']);
  });

  testWidgets('ChatList: empty and loading states', (tester) async {
    await tester.pumpWidget(
      host(ChatListScreen(onOpen: (_) {}), [
        chatRepoProvider.overrideWithValue(null),
      ]),
    );
    expect(find.byType(ZinweLoadingState), findsOneWidget);
    await tester.pumpWidget(
      host(ChatListScreen(onOpen: (_) {}), [
        chatRepoProvider.overrideWithValue(FakeChatRepo()),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('No chats yet'), findsOneWidget);
  });

  final lines = [
    ChatLineView(
      id: 40,
      body: 'Can you check the logo?',
      at: DateTime(2026, 12, 22, 14),
      sender: 'Karan Mehta',
    ),
    ChatLineView(
      id: 41,
      body: 'On it',
      at: DateTime(2026, 12, 22, 14, 2),
      mine: true,
      state: ZinweLineState.seen,
      seenBy: 3,
    ),
    ChatLineView(
      clientRef: 'r-1',
      body: 'Sent offline',
      at: DateTime(2026, 12, 22, 14, 3),
      mine: true,
      state: ZinweLineState.failed,
    ),
  ];

  Future<FakeChatRepo> openThread(
    WidgetTester tester, {
    FakeChatRepo? on,
    String key = 'g12',
    DateTime? at,
  }) async {
    final repo = on ?? FakeChatRepo(lines: lines);
    await tester.pumpWidget(
      host(
        ChatThreadScreen(
          chatKey: key,
          title: 'Design team',
          now: () => at ?? now,
        ),
        [chatRepoProvider.overrideWithValue(repo)],
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('ChatThread: date pill, bubbles, "Seen by 3" (L43), marks '
      'read on open; composer has +, "Message {name}", mic and no emoji '
      '(L45)', (tester) async {
    final repo = await openThread(tester);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Can you check the logo?'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Seen by 3')), findsOneWidget);
    expect(find.byKey(const ValueKey('composer-plus')), findsOneWidget);
    expect(find.byKey(const ValueKey('composer-mic')), findsOneWidget);
    expect(find.text('Message Design team'), findsOneWidget);
    expect(find.byIcon(Icons.emoji_emotions_outlined), findsNothing);
    expect(find.byIcon(Icons.emoji_emotions), findsNothing);
    expect(repo.calls, contains('read g12'));
  });

  testWidgets('typing: on at the first key, off on send; the line goes to '
      'the outbox; others typing show under the title', (tester) async {
    final repo = await openThread(tester);
    await tester.enterText(find.byKey(const ValueKey('composer-field')), 'Hi');
    await tester.pump();
    expect(find.byKey(const ValueKey('composer-send')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('composer-send')));
    await tester.pumpAndSettle();
    expect(repo.calls, [
      'read g12',
      'typing g12 on',
      'typing g12 off',
      'send g12 "Hi" reply:null',
    ]);
    repo.typers.add(['Karan']);
    await tester.pump();
    await tester.pump();
    expect(find.text('Karan is typing…'), findsOneWidget);
  });

  testWidgets('reply: long-press → Reply → "Replying to {name}" with X; the '
      'line goes with reply_to', (tester) async {
    final repo = await openThread(tester);
    await tester.longPress(find.text('Can you check the logo?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reply'));
    await tester.pumpAndSettle();
    expect(find.text('Replying to Karan Mehta'), findsOneWidget);
    expect(find.byKey(const ValueKey('composer-cancel')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('composer-field')), 'Yes');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('composer-send')));
    await tester.pumpAndSettle();
    expect(repo.calls.last, 'send g12 "Yes" reply:40');
    expect(find.text('Replying to Karan Mehta'), findsNothing);
  });

  testWidgets('own line: Edit and Delete; others: Reply only; a failed line '
      'retries', (tester) async {
    final repo = await openThread(tester, at: DateTime(2026, 12, 22, 14, 10));
    await tester.longPress(find.text('Can you check the logo?'));
    await tester.pumpAndSettle();
    expect(find.text('Edit'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.longPress(find.text('On it'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Editing your message'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('composer-field')),
      'On it now',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('composer-send')));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('edit g12 41 "On it now"'));
    expect(
      repo.calls.where((c) => c.startsWith('typing')),
      isEmpty,
      reason: 'an edit is not typing',
    );

    await tester.longPress(find.text('On it'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('delete g12 41'));

    await tester.tap(find.textContaining('Tap to retry'));
    await tester.pump();
    expect(repo.calls, contains('retry r-1'));
  });

  testWidgets('opening a thread catches up over REST (§6.3.5); leaving it '
      'says so', (tester) async {
    final repo = await openThread(tester);
    expect(repo.life, ['opened g12']);
    await tester.pumpWidget(const SizedBox());
    expect(repo.life, ['opened g12', 'closed g12']);
  });

  testWidgets('an own line older than 15 minutes can be deleted but not '
      'edited (member-api C6)', (tester) async {
    await openThread(tester, at: DateTime(2026, 12, 22, 14, 20));
    await tester.longPress(find.text('On it'));
    await tester.pumpAndSettle();
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsOneWidget);
    expect(find.text('Reply'), findsOneWidget);
  });

  testWidgets('the admin chat has no reply, edit or delete: a long-press '
      'opens nothing', (tester) async {
    final repo = await openThread(
      tester,
      key: 'admin',
      on: FakeChatRepo(lines: lines, can: const ChatAbilities()),
    );
    await tester.longPress(find.text('On it'));
    await tester.pumpAndSettle();
    expect(find.text('Message'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(repo.calls, ['read admin']);
  });

  testWidgets('scrolling to the oldest line asks for an older page once it '
      'runs out', (tester) async {
    final many = [
      for (var i = 0; i < 40; i++)
        ChatLineView(
          id: i + 1,
          body: 'Line ${i + 1}',
          at: DateTime(2026, 12, 22, 9, i),
          sender: 'Karan Mehta',
        ),
    ];
    final repo = await openThread(tester, on: FakeChatRepo(lines: many));
    expect(repo.life, ['opened g12']);
    final list = find.byType(ListView);
    await tester.drag(list, const Offset(0, 5000));
    await tester.pumpAndSettle();
    expect(find.text('Line 1'), findsOneWidget);
    expect(repo.life.where((l) => l == 'older g12'), hasLength(1));
    await tester.drag(list, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.drag(list, const Offset(0, 5000));
    await tester.pumpAndSettle();
    expect(
      repo.life.where((l) => l == 'older g12'),
      hasLength(1),
      reason: 'the start was reached: no more asks',
    );
  });
}
