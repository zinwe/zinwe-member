// MB9a: ChatList and ChatThread against the app boards (ChatList-all,
// ChatList-chatMenu, ChatThread-thread, ChatThread-reply), L43 (Seen) and
// L45 (no emoji).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_api/zinwe_api.dart';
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
    expect(find.text('Chat'), findsOneWidget);
    expect(find.text('Design team'), findsOneWidget);
    expect(find.text('2:05 PM'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('15 Dec'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('chat-g12')),
        matching: find.byIcon(Icons.push_pin_outlined),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('chat-g13')),
        matching: find.byIcon(Icons.notifications_off_outlined),
      ),
      findsOneWidget,
    );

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

  testWidgets('a1c #19 ChatList: "You:" and a tick on my last line, who is '
      'typing in the row, the hold hint at the foot', (tester) async {
    final repo = FakeChatRepo(
      chats: [
        ...chats.take(2),
        ChatSummary(
          key: 'g13',
          title: 'Karan Mehta',
          lastText: 'Sent it',
          lastMine: true,
          lastSeen: true,
          lastAt: DateTime(2026, 12, 15, 9),
        ),
      ],
    );
    await tester.pumpWidget(
      host(ChatListScreen(onOpen: (_) {}, now: () => now), [
        chatRepoProvider.overrideWithValue(repo),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('You: Sent it'), findsOneWidget);
    expect(find.byKey(const ValueKey('chat-tick-g13')), findsOneWidget);
    expect(find.byKey(const ValueKey('chat-tick-g12')), findsNothing);
    expect(find.byKey(const ValueKey('chat-hint')), findsOneWidget);
    expect(
      find.text('Hold a chat to mute, pin or mark it read'),
      findsOneWidget,
    );

    repo.typingAll.add({
      'g12': ['Priya Shah'],
    });
    await tester.pump();
    await tester.pump();
    expect(find.text('Priya is typing…'), findsOneWidget);
    expect(find.text('Priya: Photos are resized'), findsNothing);
    repo.typingAll.add(const {});
    await tester.pump();
    await tester.pump();
    expect(find.text('Priya: Photos are resized'), findsOneWidget);
  });

  testWidgets('a1c #9: a refused pin says the server\'s pin_limit sentence', (
    tester,
  ) async {
    final repo = FakeChatRepo(chats: chats)
      ..pinError = const HttpStatusError(statusCode: 409, code: 'pin_limit');
    await tester.pumpWidget(
      host(ChatListScreen(onOpen: (_) {}, now: () => now), [
        chatRepoProvider.overrideWithValue(repo),
      ]),
    );
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Karan Mehta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pin to the top'));
    await tester.pumpAndSettle();
    expect(repo.calls, ['pin g13 true']);
    expect(find.text('You can pin up to 3 chats.'), findsOneWidget);
    expect(
      chatChangeRefused(
        const HttpStatusError(
          statusCode: 409,
          code: 'pin_limit',
          detail: 'Only 3 pinned chats.',
        ),
      ),
      'Only 3 pinned chats.',
    );
    expect(chatChangeRefused(Exception('x')), "Couldn't change that.");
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

  testWidgets('a1c #19 thread header: the bell mutes, "…" pins and marks '
      'read', (tester) async {
    final repo = await openThread(
      tester,
      on: FakeChatRepo(chats: chats, lines: lines),
    );
    await tester.tap(find.byKey(const ValueKey('thread-bell')));
    await tester.pumpAndSettle();
    expect(repo.calls.last, 'mute g12 true');
    await tester.tap(find.byKey(const ValueKey('thread-more')));
    await tester.pumpAndSettle();
    expect(find.text('Unpin from the top'), findsOneWidget);
    await tester.tap(find.text('Unpin from the top'));
    await tester.pumpAndSettle();
    expect(repo.calls.last, 'pin g12 false');
  });

  testWidgets('a1c #5 #20: a line from someone else arriving while the '
      'thread is open is marked read; leaving marks it too', (tester) async {
    final repo = await openThread(tester);
    expect(repo.calls.where((c) => c == 'read g12'), hasLength(1));
    repo.thread.add([
      ...lines,
      ChatLineView(
        id: 42,
        body: 'And the banner?',
        at: DateTime(2026, 12, 22, 14, 6),
        sender: 'Karan Mehta',
      ),
    ]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(repo.calls.where((c) => c == 'read g12'), hasLength(2));
    // My own line does not need a read mark.
    repo.thread.add([
      ...lines,
      ChatLineView(
        id: 43,
        body: 'Mine',
        at: DateTime(2026, 12, 22, 14, 7),
        mine: true,
      ),
    ]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(repo.calls.where((c) => c == 'read g12'), hasLength(2));
  });

  testWidgets('a1c #8: a failed edit keeps the text and edit mode; a failed '
      'send puts the text back', (tester) async {
    final repo = FakeChatRepo(lines: lines)
      ..editError = Exception('offline')
      ..sendError = Exception('disk full');
    await openThread(tester, on: repo, at: DateTime(2026, 12, 22, 14, 10));
    await tester.longPress(find.text('On it'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('composer-field')),
      'On it now',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('composer-send')));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('edit g12 41 "On it now"'));
    expect(find.text('Editing your message'), findsOneWidget);
    expect(find.text("Couldn't save that change. Try again."), findsOneWidget);
    final field = tester.widget<TextField>(
      find.byKey(const ValueKey('composer-field')),
    );
    expect(field.controller?.text, 'On it now');

    await tester.tap(find.byKey(const ValueKey('composer-cancel')));
    await tester.pumpAndSettle();
    // Let the snack bar go: it sits over the composer.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('composer-field')), 'Hi');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('composer-send')));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('send g12 "Hi" reply:null'));
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('composer-field')))
          .controller
          ?.text,
      'Hi',
    );
  });

  testWidgets('a1c #22: the 15-minute edit window counts on the server '
      'clock', (tester) async {
    Future<void> menuAt(DateTime server) async {
      final repo = FakeChatRepo(lines: lines)..now = server;
      await tester.pumpWidget(
        host(const ChatThreadScreen(chatKey: 'g12', title: 'Design team'), [
          chatRepoProvider.overrideWithValue(repo),
        ]),
      );
      await tester.pumpAndSettle();
      await tester.longPress(find.text('On it'));
      await tester.pumpAndSettle();
    }

    await menuAt(DateTime(2026, 12, 22, 14, 10));
    expect(find.text('Edit'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await menuAt(DateTime(2026, 12, 22, 14, 20));
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('a1c #8: an older page that fails offline is not the start: '
      'the next scroll asks again', (tester) async {
    final many = [
      for (var i = 0; i < 40; i++)
        ChatLineView(
          id: i + 1,
          body: 'Line ${i + 1}',
          at: DateTime(2026, 12, 22, 9, i),
          sender: 'Karan Mehta',
        ),
    ];
    final repo = FakeChatRepo(lines: many)..olderError = Exception('offline');
    await openThread(tester, on: repo);
    final list = find.byType(ListView);
    await tester.drag(list, const Offset(0, 5000));
    await tester.pumpAndSettle();
    await tester.drag(list, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.drag(list, const Offset(0, 5000));
    await tester.pumpAndSettle();
    expect(repo.life.where((l) => l == 'older g12'), hasLength(2));
  });
}
