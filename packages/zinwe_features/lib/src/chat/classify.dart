// MB9b smart bubbles: a port of the web's `dashboard/chat/classify.ts` and
// `lib/linkify.ts` (CHAT-03, DECISIONS L44, L66), so the phone finds the
// same links, phones, e-mails, sign-in codes, addresses and code blocks as
// the browser and the Windows tray. Pure: no widgets here. Only http(s),
// mailto: and tel: links come out.
import 'package:flutter/foundation.dart';

/// The kind of a piece of text.
enum SmartTokenKind { text, mention, task, url, email, phone }

/// One piece of a line's text, in order.
@immutable
final class SmartToken {
  const SmartToken(this.kind, this.text, {this.href, this.taskId});

  final SmartTokenKind kind;
  final String text;

  /// url / email / phone: `https://…`, `mailto:…`, `tel:…`.
  final String? href;

  /// task: the id in "task #12".
  final int? taskId;

  @override
  bool operator ==(Object other) =>
      other is SmartToken &&
      other.kind == kind &&
      other.text == text &&
      other.href == href &&
      other.taskId == taskId;

  @override
  int get hashCode => Object.hash(kind, text, href, taskId);

  @override
  String toString() => 'SmartToken(${kind.name}, "$text")';
}

/// The kind of a card under a line.
enum SmartCardKind { link, phone, email, otp, address, code }

/// A card under a line: a link to preview, a chip, or a code block.
@immutable
final class SmartCard {
  const SmartCard.link(this.url, this.host)
    : kind = SmartCardKind.link,
      label = '',
      value = '',
      raw = '',
      actLabel = '',
      actHref = '',
      big = false,
      code = '';

  const SmartCard.chip(
    this.kind, {
    required this.label,
    required this.value,
    required this.raw,
    required this.actLabel,
    required this.actHref,
    this.big = false,
  }) : url = '',
       host = '',
       code = '';

  const SmartCard.code(this.code)
    : kind = SmartCardKind.code,
      url = '',
      host = '',
      label = '',
      value = '',
      raw = '',
      actLabel = '',
      actHref = '',
      big = false;

  final SmartCardKind kind;

  /// link
  final String url;
  final String host;

  /// chips: "Phone number" and the shown value ("482 913"); [raw] is what
  /// Copy copies ("482913").
  final String label;
  final String value;
  final String raw;

  /// "Call" / "Email" / "Open map"; empty for a sign-in code.
  final String actLabel;
  final String actHref;
  final bool big;

  /// code
  final String code;

  bool get isChip => kind != SmartCardKind.link && kind != SmartCardKind.code;

  @override
  bool operator ==(Object other) =>
      other is SmartCard &&
      other.kind == kind &&
      other.url == url &&
      other.value == value &&
      other.raw == raw &&
      other.code == code;

  @override
  int get hashCode => Object.hash(kind, url, value, raw, code);

  @override
  String toString() => 'SmartCard(${kind.name})';
}

/// What a line holds.
@immutable
final class Smart {
  const Smart({
    required this.tokens,
    required this.cards,
    required this.chipped,
  });

  /// The line's text in order, with fenced code blocks taken out.
  final List<SmartToken> tokens;

  /// Links, then chips in the order they appear, then code.
  final List<SmartCard> cards;

  /// `phone<text>` / `email<text>` of inline tokens that got a chip: the
  /// bubble shows those as plain text.
  final List<String> chipped;
}

/// At most this many chips and link cards per bubble.
const int maxChips = 4;
const int maxLinkCards = 2;

/// At most this many fenced blocks become code cards.
const int maxFences = 3;

final RegExp _linkPattern = RegExp(
  [
    r'''(?<url>\bhttps?:\/\/[^\s<>"'`]+|\bwww\.[^\s<>"'`]+)''',
    r'(?<email>\b[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}\b)',
    // 10 to 15 digits, "+<country>" maybe, spaces or dashes between.
    r'(?<phone>(?<![\w+/.-])\+?\d(?:[\s-]?\d){9,14}(?![\w/.-]?\d))',
  ].join('|'),
);

/// Punctuation that ends a sentence, not a link: "see https://zinwe.io."
final RegExp _trailing = RegExp(r'''[.,;:!?)\]}'"]+$''');

/// Links, e-mail addresses and phone numbers in plain text (web
/// `linkTokens`, FR-12).
List<SmartToken> linkTokens(String text) {
  final out = <SmartToken>[];
  var last = 0;
  for (final m in _linkPattern.allMatches(text)) {
    var value = m[0]!;
    final SmartTokenKind kind;
    if (m.namedGroup('url') != null) {
      kind = SmartTokenKind.url;
      value = value.replaceFirst(_trailing, '');
    } else if (m.namedGroup('email') != null) {
      kind = SmartTokenKind.email;
    } else {
      kind = SmartTokenKind.phone;
    }
    final start = m.start;
    // A match that starts inside the punctuation a link gave back.
    if (start < last) continue;
    if (start > last) {
      out.add(SmartToken(SmartTokenKind.text, text.substring(last, start)));
    }
    final href = switch (kind) {
      SmartTokenKind.url => value.startsWith('www.') ? 'https://$value' : value,
      SmartTokenKind.email => 'mailto:$value',
      _ => 'tel:${value.replaceAll(RegExp(r'[\s-]'), '')}',
    };
    out.add(SmartToken(kind, value, href: href));
    last = start + value.length;
  }
  if (last < text.length) {
    out.add(SmartToken(SmartTokenKind.text, text.substring(last)));
  }
  return out;
}

/// A fenced block. A language tag counts only when a line break follows it.
final RegExp _fence = RegExp(
  r'```(?:[A-Za-z0-9_-]+[ \t]*\r?\n|[ \t]*\r?\n)?([\s\S]*?)```',
);

/// Only words that say "sign-in code"; bare "code" / "pin" are zip, postal,
/// promo and error codes too.
final RegExp _otp = RegExp(
  r'\b(?:otp|passcode|verification(?:\s+code)?|(?:sign[ -]?in|log[ -]?in|security|auth(?:entication)?|one[ -]time|access|confirmation)\s+(?:code|pin|password))\b[^\d\n]{0,24}?(\d{3}[ -]?\d{3}|\d{4,8})\b(?![\d-]?\d)',
  caseSensitive: false,
);

const List<String> _streetWords = [
  'street',
  'st',
  'road',
  'rd',
  'avenue',
  'ave',
  'lane',
  'ln',
  'boulevard',
  'blvd',
  'drive',
  'dr',
  'marg',
  'nagar',
  'colony',
  'sector',
  'plaza',
  'highway',
  'hwy',
  'way',
  'court',
  'ct',
];

// Every casing, like the tray's (?i:...): each letter a [xX] class.
String _cases(String w) =>
    [for (final c in w.split('')) '[$c${c.toUpperCase()}]'].join();

/// A house number ("4th", "12B", "221"), a street NAME of 1 to 4 words that
/// start with a capital or a digit (each may end in a comma), then a street
/// word (Windows tray SmartBubbles.cs Street, DECISIONS L66).
final RegExp _street = RegExp(
  r'\b\d{1,5}(?:[sS][tT]|[nN][dD]|[rR][dD]|[tT][hH]|[A-Za-z])?,?[ \t]+'
  r"(?:[A-Z0-9][A-Za-z0-9.'&-]*,?[ \t]+){1,4}?"
  '(?:${_streetWords.map(_cases).join('|')})'
  r'\b',
);
final RegExp _venuePrefix = RegExp(
  r"^(?:[A-Z][\w&.'-]*[ \t]+){0,3}[A-Z][\w&.'-]*,[ \t]*$",
);
final RegExp _postal = RegExp(r'\b\d{5,6}\b');
final RegExp _mentionOrTask = RegExp(
  r'(@[A-Za-z][\w-]*)|(\btask\s*#(\d{1,8})\b)',
  caseSensitive: false,
);

/// Google Maps search for an address chip's "Open map".
const String mapsSearch = 'https://www.google.com/maps/search/?api=1&query=';

/// `482913` → `482 913`; 8 digits in fours.
String groupOtp(String digits) {
  if (digits.length == 6) {
    return '${digits.substring(0, 3)} ${digits.substring(3)}';
  }
  if (digits.length == 8) {
    return '${digits.substring(0, 4)} ${digits.substring(4)}';
  }
  return digits;
}

/// The address in a line: a street with a house number, plus a postal code
/// or 2+ commas; null when none. It starts at the house number (a short
/// capitalised venue name before it, "BluePeak,", is kept).
String? findAddress(String text) {
  for (final line in text.split(RegExp(r'\r?\n'))) {
    var value = line.trim();
    final colon = value.indexOf(':');
    if (colon > 0 && colon < 40) {
      final head = value.substring(0, colon);
      if (!RegExp(r'\d').hasMatch(head) &&
          head.split(RegExp(r'\s+')).length <= 5) {
        value = value.substring(colon + 1).trim();
      }
    }
    final m = _street.firstMatch(value);
    if (m == null) continue;
    final prefix = value.substring(0, m.start);
    value = (_venuePrefix.hasMatch(prefix) ? value : value.substring(m.start))
        .replaceFirst(RegExp(r'[.\s]+$'), '');
    final from = value.substring(value.indexOf(m[0]!));
    final commas = ','.allMatches(from).length;
    if (!_postal.hasMatch(from) && commas < 2) continue;
    if (value.length < 8 || value.length > 200) continue;
    final parts = value.split(RegExp(r',\s*'));
    return parts.length >= 3
        ? '${parts.sublist(0, parts.length - 2).join(', ')}\n'
              '${parts.sublist(parts.length - 2).join(', ')}'
        : value;
  }
  return null;
}

List<SmartToken> _splitInline(String text, Set<String> known) {
  final out = <SmartToken>[];
  var last = 0;
  for (final m in _mentionOrTask.allMatches(text)) {
    SmartToken? tok;
    final mention = m[1];
    if (mention != null) {
      if (known.contains(mention.substring(1).toLowerCase())) {
        tok = SmartToken(SmartTokenKind.mention, mention);
      }
    } else if (m[2] != null) {
      tok = SmartToken(SmartTokenKind.task, m[2]!, taskId: int.parse(m[3]!));
    }
    if (tok == null) continue;
    if (m.start > last) {
      out.add(SmartToken(SmartTokenKind.text, text.substring(last, m.start)));
    }
    out.add(tok);
    last = m.end;
  }
  if (last < text.length) {
    out.add(SmartToken(SmartTokenKind.text, text.substring(last)));
  }
  return out;
}

/// Reads one line. [mentionNames]: the people of the chat (only they make
/// an @mention). [fences] false leaves code fences as written (a caption).
Smart classify(
  String input, {
  List<String> mentionNames = const [],
  bool fences = true,
}) {
  var text = input;
  final codeCards = <SmartCard>[];
  if (fences && text.contains('```')) {
    final out = StringBuffer();
    var last = 0;
    var taken = 0;
    for (final f in _fence.allMatches(text)) {
      if (taken >= maxFences) break;
      final code = f[1]!
          .replaceFirst(RegExp(r'\s+$'), '')
          .replaceFirst(RegExp(r'^\r?\n'), '');
      if (code.trim().isEmpty) continue;
      var before = text.substring(last, f.start);
      final after = text.substring(f.end);
      if (RegExp(r'[ \t]$').hasMatch(before) &&
          RegExp(r'^[ \t]').hasMatch(after)) {
        before = before.substring(0, before.length - 1);
      }
      out.write(before);
      last = f.end;
      codeCards.add(SmartCard.code(code));
      taken++;
    }
    if (taken > 0) {
      text = '$out${text.substring(last)}'
          .replaceAll(RegExp(r'\n{3,}'), '\n\n')
          .trim();
    }
  }

  final known = {for (final n in mentionNames) n.toLowerCase()};
  final tokens = <SmartToken>[];
  for (final t in linkTokens(text)) {
    if (t.kind == SmartTokenKind.text) {
      tokens.addAll(_splitInline(t.text, known));
    } else {
      tokens.add(t);
    }
  }

  final links = <SmartCard>[];
  final chips = <({int at, SmartCard card, String? key})>[];
  final seen = <String>{};
  final addr = findAddress(text);
  ({int at, String digits})? otp;
  var pos = 0;
  for (final t in tokens) {
    final at = pos;
    pos += t.text.length;
    final href = t.href;
    if (t.kind == SmartTokenKind.url && href != null) {
      if (links.length < maxLinkCards && !seen.contains('u$href')) {
        seen.add('u$href');
        final String host;
        try {
          host = Uri.parse(href).host.replaceFirst(RegExp(r'^www\.'), '');
        } on FormatException {
          continue;
        }
        if (host.isEmpty) continue;
        links.add(SmartCard.link(href, host));
      }
    } else if ((t.kind == SmartTokenKind.phone ||
            t.kind == SmartTokenKind.email) &&
        href != null &&
        !seen.contains('${t.kind.name}${t.text}')) {
      final key = '${t.kind.name}${t.text}';
      seen.add(key);
      final phone = t.kind == SmartTokenKind.phone;
      chips.add((
        at: at,
        key: key,
        card: SmartCard.chip(
          phone ? SmartCardKind.phone : SmartCardKind.email,
          label: phone ? 'Phone number' : 'Email address',
          value: t.text,
          raw: t.text,
          actLabel: phone ? 'Call' : 'Email',
          actHref: href,
        ),
      ));
    } else if (t.kind == SmartTokenKind.text && otp == null) {
      // Plain text only: never inside a link, and not a number the address
      // already holds (a postal code).
      final m = _otp.firstMatch(t.text);
      final digits = m == null ? '' : m[1]!.replaceAll(RegExp(r'\D'), '');
      if (m != null &&
          !(addr != null &&
              addr
                  .replaceAll(RegExp(r'\D'), ' ')
                  .split(RegExp(r'\s+'))
                  .contains(digits))) {
        otp = (at: at + m.start, digits: digits);
      }
    }
  }

  final code = otp;
  if (code != null) {
    chips.add((
      at: code.at,
      key: null,
      card: SmartCard.chip(
        SmartCardKind.otp,
        label: 'Sign-in code',
        value: groupOtp(code.digits),
        raw: code.digits,
        actLabel: '',
        actHref: '',
        big: true,
      ),
    ));
  }
  if (addr != null) {
    final first = text.indexOf(addr.split('\n').first);
    final flat = addr.replaceAll('\n', ', ');
    chips.add((
      at: first < 0 ? 0 : first,
      key: null,
      card: SmartCard.chip(
        SmartCardKind.address,
        label: 'Address',
        value: addr,
        raw: flat,
        actLabel: 'Open map',
        actHref: '$mapsSearch${Uri.encodeComponent(flat)}',
      ),
    ));
  }

  // A stable sort, like the web's Array.sort.
  final ordered = [for (var i = 0; i < chips.length; i++) (i: i, c: chips[i])]
    ..sort((a, b) {
      final by = a.c.at.compareTo(b.c.at);
      return by != 0 ? by : a.i.compareTo(b.i);
    });
  final kept = ordered.take(maxChips).map((e) => e.c).toList();
  return Smart(
    tokens: tokens,
    cards: [...links, for (final c in kept) c.card, ...codeCards],
    chipped: [
      for (final c in kept)
        if (c.key != null) c.key!,
    ],
  );
}

/// What a bubble draws for the previews known so far.
@immutable
final class BubbleView {
  const BubbleView({
    required this.shown,
    required this.chipped,
    required this.carded,
  });

  /// Cards to draw: a link card only when its preview is known.
  final List<SmartCard> shown;

  /// Inline phones / e-mails whose chip is shown: drawn as plain text.
  final Set<String> chipped;

  /// Links that got a card: drawn as plain text.
  final Set<String> carded;
}

/// [previews]: url → preview (null = none). [cards] false (a caption):
/// nothing under the text.
BubbleView bubbleView(
  Smart smart,
  Map<String, Object?> previews, {
  required bool cards,
}) {
  final shown = cards
      ? [
          for (final c in smart.cards)
            if (c.kind != SmartCardKind.link || previews[c.url] != null) c,
        ]
      : const <SmartCard>[];
  return BubbleView(
    shown: shown,
    chipped: cards ? smart.chipped.toSet() : const {},
    carded: {
      for (final c in shown)
        if (c.kind == SmartCardKind.link) c.url,
    },
  );
}

/// True when nothing in the text is smart (the bubble stays plain).
bool isPlain(Smart s) =>
    s.cards.isEmpty && s.tokens.every((t) => t.kind == SmartTokenKind.text);

/// Hosts a link preview must never be asked for (C43/C46): this phone's own
/// network, and links whose query looks like it carries a secret.
bool mayPreview(String url) {
  final Uri u;
  try {
    u = Uri.parse(url);
  } on FormatException {
    return false;
  }
  if (u.scheme != 'https' && u.scheme != 'http') return false;
  if (u.userInfo.isNotEmpty) return false;
  final host = u.host.toLowerCase();
  if (host.isEmpty ||
      host == 'localhost' ||
      host.endsWith('.localhost') ||
      host.endsWith('.local') ||
      host.endsWith('.internal') ||
      host.endsWith('.lan') ||
      !host.contains('.')) {
    return false;
  }
  // A numeric host is refused by the server (400) and may be private.
  if (_ipLiteral(host) || _privateIp(host)) return false;
  if (!const {0, 80, 443, 8080, 8443}.contains(u.hasPort ? u.port : 0)) {
    return false;
  }
  for (final part in [u.query, u.fragment]) {
    if (part.isEmpty) continue;
    for (final pair in part.split('&')) {
      final key = pair.split('=').first;
      if (_secretParam.hasMatch(Uri.decodeQueryComponent(key))) return false;
    }
  }
  return true;
}

bool _ipLiteral(String host) =>
    host.startsWith('[') ||
    host.contains(':') ||
    RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(host);

final RegExp _secretParam = RegExp(
  r'(token|secret|password|passwd|pwd|key|sig|signature|code|auth|session|otp|ticket|^t$)',
  caseSensitive: false,
);

bool _privateIp(String host) {
  final h = host.startsWith('[') ? host.substring(1, host.length - 1) : host;
  if (h.contains(':')) {
    // IPv6: loopback, link-local, unique local.
    return h == '::1' ||
        h.startsWith('fe80') ||
        h.startsWith('fc') ||
        h.startsWith('fd') ||
        h == '::';
  }
  final parts = h.split('.');
  if (parts.length != 4) return false;
  final n = parts.map(int.tryParse).toList();
  if (n.any((p) => p == null || p < 0 || p > 255)) return false;
  final a = n[0]!;
  final b = n[1]!;
  return a == 10 ||
      a == 127 ||
      a == 0 ||
      (a == 169 && b == 254) ||
      (a == 172 && b >= 16 && b <= 31) ||
      (a == 192 && b == 168) ||
      (a == 100 && b >= 64 && b <= 127);
}
