import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';
import 'package:zinwe_features/zinwe_features.dart';

/// The signed-in member, company and this session (core §4.3).
final memberMeProvider = FutureProvider.autoDispose<MemberMe>(
  (ref) => ref.watch(memberSessionsApiProvider).me(),
);

/// MB11: what the shared file pieces read from `GET /api/member/me/`:
/// `files_send` (none until /me answers) and the company name for the
/// attach sheet's Drive line. main.dart and the tests put these in the
/// root scope.
final List<Override> memberFileOverrides = [
  filesSendProvider.overrideWith(
    (ref) => ref.watch(memberMeProvider).value?.filesSend ?? FilesSend.none,
  ),
  companyNameProvider.overrideWith(
    (ref) => ref.watch(memberMeProvider).value?.company.name ?? '',
  ),
];

/// Signed-in phones and browsers (core §4.3), this phone first.
final memberSessionsProvider = FutureProvider.autoDispose<List<MemberSession>>((
  ref,
) async {
  final list = await ref.watch(memberSessionsApiProvider).list();
  return [...list]..sort((a, b) {
    if (a.current != b.current) return a.current ? -1 : 1;
    final at = a.lastUsedAt ?? a.signedInAt;
    final bt = b.lastUsedAt ?? b.signedInAt;
    if (at == null || bt == null) return 0;
    return bt.compareTo(at);
  });
});

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "Last used" in plain words: now, minutes, hours, yesterday, a date.
String lastUsedLabel(DateTime? at, DateTime now) {
  if (at == null) return 'Not used yet';
  final local = at.toLocal();
  final diff = now.difference(local);
  if (diff.inMinutes < 2) return 'Active now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24 && local.day == now.day) return '${diff.inHours} h ago';
  final yesterday = DateTime(now.year, now.month, now.day - 1);
  if (local.year == yesterday.year &&
      local.month == yesterday.month &&
      local.day == yesterday.day) {
    return 'Yesterday';
  }
  final date = '${local.day} ${_months[local.month - 1]}';
  return local.year == now.year ? date : '$date ${local.year}';
}

/// The subtitle of another phone in "Signed-in phones": "Active now" and
/// "Not used yet" stand alone; the rest read "Last used 5 min ago",
/// "Last used yesterday", "Last used 3 Dec" (month keeps its capital).
String lastUsedLine(DateTime? at, DateTime now) {
  final label = lastUsedLabel(at, now);
  if (at == null || label == 'Active now') return label;
  if (label == 'Yesterday') return 'Last used yesterday';
  return 'Last used $label';
}
