/// Times as the boards write them: `4:31 PM`, `Yesterday`, `Mon`, `12 Dec`.
library;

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
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// `4:31 PM` in the phone's time.
String clockTime(DateTime at) {
  final t = at.toLocal();
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  return '$h:$m ${t.hour < 12 ? 'AM' : 'PM'}';
}

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

/// The chat list's right column: today a time, then Yesterday, a weekday
/// this week, else `12 Dec`.
String listTime(DateTime at, DateTime now) {
  final t = at.toLocal();
  final days = _day(now.toLocal()).difference(_day(t)).inDays;
  if (days <= 0) return clockTime(t);
  if (days == 1) return 'Yesterday';
  if (days < 7) return _days[t.weekday - 1];
  return '${t.day} ${_months[t.month - 1]}';
}

/// A thread's date pill: Today, Yesterday, `Mon 14 Dec`.
String dayLabel(DateTime at, DateTime now) {
  final t = at.toLocal();
  final days = _day(now.toLocal()).difference(_day(t)).inDays;
  if (days == 0) return 'Today';
  if (days == 1) return 'Yesterday';
  return '${_days[t.weekday - 1]} ${t.day} ${_months[t.month - 1]}';
}

/// A due pill: `Today 4:00 PM`, `Tomorrow`, `12 Dec`, `Late · 12 Dec`.
String dueLabel(String date, String? time, DateTime now) {
  final d = DateTime.tryParse(date);
  if (d == null) return date;
  final today = _day(now.toLocal());
  final days = _day(d).difference(today).inDays;
  final day = switch (days) {
    0 => 'Today',
    1 => 'Tomorrow',
    _ => '${d.day} ${_months[d.month - 1]}',
  };
  final clock = time == null || time.isEmpty ? null : _hhmm(time);
  final text = clock == null ? day : '$day $clock';
  return days < 0 ? 'Late · $text' : text;
}

String? _hhmm(String hhmm) {
  final parts = hhmm.split(':');
  if (parts.length < 2) return null;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  if (h == null || m == null) return null;
  return clockTime(DateTime(2000, 1, 1, h, m));
}
