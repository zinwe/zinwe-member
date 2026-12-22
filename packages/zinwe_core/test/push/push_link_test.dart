// MB6 / specs/v20.md §3.2: data.link → screen. The router maps only the
// table and never opens a URL from push data.
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_core/zinwe_core.dart';

void main() {
  PushTarget member(String? link, [String? kind]) =>
      resolvePushLink(AppKind.member, link, pushKind: kind);
  PushTarget biz(String? link, [String? kind]) =>
      resolvePushLink(AppKind.business, link, pushKind: kind);

  test('member app: the §3.2 table', () {
    expect(member('/chat/g/12'), const ChatThreadTarget(12));
    expect(member('/chat/admin'), const AdminChatTarget());
    expect(member('/tasks/812'), const TaskTarget(812));
    expect(member('/app/tasks?task=812'), const TaskTarget(812));
    expect(member('/tasks?view=day'), const TasksTodayTarget());
    expect(member('/work'), const WorkTarget());
    expect(member('/work/alerts'), const WorkTarget(alerts: true));
  });

  test('business app: the §3.2 table', () {
    expect(biz('/chat/g/12'), const ChatThreadTarget(12));
    expect(biz('/app/chat?member=34'), const AdminChatTarget(34));
    expect(biz('/app/tasks?task=812'), const TaskTarget(812));
    expect(biz('/tasks/812'), const TaskTarget(812));
    expect(biz('/tasks?view=day'), const TasksTodayTarget());
    expect(
      biz('/app/activity?member=34', 'approval'),
      const ApprovalsTarget(34),
    );
    expect(biz('/activity?member=34', 'approval'), const ApprovalsTarget(34));
    expect(biz('/app/activity?member=34', 'task'), const MemberDayTarget(34));
    expect(biz('/app/alerts'), const AlertsTarget());
  });

  test('a link for the other app opens the start screen', () {
    expect(member('/app/chat?member=34'), const HomeTarget());
    expect(member('/app/activity?member=34'), const HomeTarget());
    expect(member('/app/alerts'), const HomeTarget());
    expect(biz('/chat/admin'), const HomeTarget());
    expect(biz('/work'), const HomeTarget());
  });

  test('anything else, http… included, opens the start screen and never a '
      'URL', () {
    for (final link in [
      null,
      '',
      '   ',
      'https://evil.example/chat/g/12',
      'http://zinwe.io/tasks/1',
      '//evil.example/chat/g/12',
      'intent://x#Intent;end',
      'javascript:alert(1)',
      'chat/g/12',
      '/chat/g/abc',
      '/chat/g/-4',
      '/tasks/0',
      '/settings',
      '/chat/g/12/../../x',
      '/%zz',
    ]) {
      expect(member(link), const HomeTarget(), reason: '$link');
      expect(biz(link), const HomeTarget(), reason: '$link');
    }
  });
}
