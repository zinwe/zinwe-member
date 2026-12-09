/// Event ids and cursors (core §3.6, §3.8). Ids are strings of digits
/// (outbox row ids) and can pass 2^53, so they are compared as digit strings,
/// never as numbers. Port of the web client's `ids.ts`.
library;

/// How many recent event ids the client remembers for dedupe (core §3.8).
const int dedupeSize = 500;

final RegExp _digits = RegExp(r'^\d+$');

String _trimZeros(String s) {
  final t = s.replaceFirst(RegExp('^0+'), '');
  return t.isEmpty ? '0' : t;
}

/// -1, 0 or 1. Digit strings compare by value; anything else falls back to
/// plain string order.
int cmpId(String a, String b) {
  if (_digits.hasMatch(a) && _digits.hasMatch(b)) {
    final x = _trimZeros(a);
    final y = _trimZeros(b);
    if (x.length != y.length) return x.length < y.length ? -1 : 1;
    return x.compareTo(y).sign;
  }
  return a.compareTo(b).sign;
}

/// The later of two cursors; `null` loses. Cursors only move forward except
/// on `resync`.
String? maxCursor(String? a, String? b) {
  if (a == null) return b;
  if (b == null) return a;
  return cmpId(a, b) >= 0 ? a : b;
}

/// The id window after seeing [id]: newest last, at most [size] ids. Returns
/// the same list when [id] is known.
List<String> remember(List<String> seen, String id, [int size = dedupeSize]) {
  if (seen.contains(id)) return seen;
  final next = seen.length >= size
      ? seen.sublist(seen.length - size + 1)
      : List<String>.of(seen);
  next.add(id);
  return List<String>.unmodifiable(next);
}

/// Cursors and ids are digit strings on the wire; a number (or anything
/// else) is read leniently, never trusted.
String? toCursor(Object? v) {
  if (v is String) return v.trim().isEmpty ? null : v.trim();
  if (v is int && v >= 0) return '$v';
  if (v is double && v.isFinite && v >= 0) return '${v.truncate()}';
  return null;
}
