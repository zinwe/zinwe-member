// MB9b: the web's classify tests (tests/v17-classify.test.ts and
// v17-classify-f6.test.ts), ported one for one, so the phone reads a line
// exactly as the browser and the Windows tray do (L44, L66).
import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_features/src/chat/classify.dart';

List<SmartCardKind> kinds(String t, [List<String> names = const []]) => [
  for (final c in classify(t, mentionNames: names).cards) c.kind,
];

String text(String t, {bool fences = true}) =>
    classify(t, fences: fences).tokens.map((x) => x.text).join();

void main() {
  group('v17-classify', () {
    test('plain text has no cards and no special tokens', () {
      final s = classify('See you at the stand-up, 9 people coming.');
      expect(isPlain(s), isTrue);
      expect(s.cards, isEmpty);
    });

    test('phone and email each get a chip, in the order they appear, and '
        'stay in the text', () {
      final s = classify(
        'Front desk if we run late: +1 512 555 0142, events@bluepeak.example',
      );
      expect(s.cards.map((c) => c.kind), [
        SmartCardKind.phone,
        SmartCardKind.email,
      ]);
      final phone = s.cards[0];
      expect(phone.actHref, 'tel:+15125550142');
      expect(phone.actLabel, 'Call');
      expect(s.cards[1].actHref, 'mailto:events@bluepeak.example');
      expect(s.chipped, [
        'phone+1 512 555 0142',
        'emailevents@bluepeak.example',
      ]);
      expect(
        s.tokens.map((t) => t.text).join(),
        'Front desk if we run late: +1 512 555 0142, events@bluepeak.example',
      );
    });

    test('the same phone twice is one chip', () {
      expect(kinds('Call 98100 00000 or 98100 00000'), [SmartCardKind.phone]);
    });

    test('sign-in code: needs a keyword, groups 6 digits, copies the raw '
        'digits', () {
      final s = classify('Staging sign-in code: 482913. Works for 10 minutes.');
      final c = s.cards[0];
      expect(c.kind, SmartCardKind.otp);
      expect(c.value, '482 913');
      expect(c.raw, '482913');
      expect(c.big, isTrue);
      expect(c.actHref, '');
      expect(kinds('OTP is 4821'), [SmartCardKind.otp]);
      expect(kinds('I need 482913 apples'), isEmpty);
      expect(kinds('Your code is 123456789'), isEmpty);
      expect(groupOtp('12345678'), '1234 5678');
      expect(groupOtp('1234'), '1234');
    });

    test('a fenced code block becomes a code card and leaves the text', () {
      final s = classify(
        'Run this once the fix is merged:\n```sh\n'
        'npm run migrate -- --env=staging\n```',
      );
      expect(s.cards, [
        const SmartCard.code('npm run migrate -- --env=staging'),
      ]);
      expect(
        s.tokens.map((t) => t.text).join(),
        'Run this once the fix is merged:',
      );
      expect(kinds('```\n```'), isEmpty);
    });

    test('address: street + number + postal code or commas; label and last '
        'full stop dropped; map link', () {
      final s = classify(
        'Demo address: BluePeak, 410 Congress Ave, Floor 6, Austin, TX 78701',
      );
      final a = s.cards[0];
      expect(a.kind, SmartCardKind.address);
      expect(a.value, 'BluePeak, 410 Congress Ave, Floor 6\nAustin, TX 78701');
      expect(a.actLabel, 'Open map');
      expect(
        a.actHref,
        startsWith(
          'https://www.google.com/maps/search/?api=1&query=BluePeak%2C%20410',
        ),
      );
      expect(
        findAddress('Meet at 12 Park Street 560001.'),
        '12 Park Street 560001',
      );
      expect(findAddress('Take 2 cups of water'), isNull);
      expect(findAddress('I live on Main Street'), isNull);
    });

    test('links give a card to try (max 2, no repeats); plain link text '
        'stays a url token', () {
      final s = classify(
        'a https://x.example/a b https://x.example/a c https://y.example/b '
        'd https://z.example/c',
      );
      expect(s.cards.map((c) => c.host), ['x.example', 'y.example']);
      expect(s.tokens.where((t) => t.kind == SmartTokenKind.url), hasLength(4));
    });

    test('@Name only for known names; task #12 is a task mention', () {
      final s = classify(
        '@Priya please look at task #12, @nobody too',
        mentionNames: ['Priya'],
      );
      expect(
        [
          for (final t in s.tokens)
            if (t.kind != SmartTokenKind.text) (t.kind, t.text),
        ],
        [(SmartTokenKind.mention, '@Priya'), (SmartTokenKind.task, 'task #12')],
      );
      expect(s.tokens.any((t) => t.taskId == 12), isTrue);
      expect(
        classify(
          'mail a@b.example',
          mentionNames: ['b'],
        ).tokens.any((t) => t.kind == SmartTokenKind.mention),
        isFalse,
      );
    });

    test('every kind in one line stays under the chip cap', () {
      final s = classify(
        'code 482913, 98100 00000, a@b.example, c@d.example, e@f.example, '
        '12 Park Street 560001',
      );
      expect(s.cards.length, lessThanOrEqualTo(maxChips));
    });
  });

  group('v17-classify-f6', () {
    test('one-line fences: no text is lost, a language tag needs a line '
        'break after it', () {
      expect(classify('run ```npm install``` please').cards, [
        const SmartCard.code('npm install'),
      ]);
      expect(text('run ```npm install``` please'), 'run please');
      expect(classify('text with ```a``` and more').cards, [
        const SmartCard.code('a'),
      ]);
      expect(text('text with ```a``` and more'), 'text with and more');
      expect(classify('```sh\nls -la```').cards, [
        const SmartCard.code('ls -la'),
      ]);
      expect(classify('```js\nlet a = 1\n```').cards, [
        const SmartCard.code('let a = 1'),
      ]);
    });

    test('an empty fence stays in the text; fences:false leaves the whole '
        'text alone', () {
      expect(text('keep ``` ``` this'), 'keep ``` ``` this');
      expect(text('a\n```\n```'), 'a\n```\n```');
      expect(classify('see ```x = 1``` ok', fences: false).cards, isEmpty);
      expect(text('see ```x = 1``` ok', fences: false), 'see ```x = 1``` ok');
    });

    test('several fences each get a card, up to the cap; the rest stay as '
        'written', () {
      final s = classify('```a``` mid ```b``` and ```c``` then ```d``` end');
      expect(s.cards.map((c) => c.code), ['a', 'b', 'c']);
      expect(maxFences, 3);
      expect(
        text('```a``` mid ```b``` and ```c``` then ```d``` end'),
        contains('```d```'),
      );
    });

    test('sign-in code: not for postal, zip, pin, promo, error or invoice '
        'codes, nor inside a link', () {
      for (final t in [
        'PIN code 560001',
        'Karnataka, PIN 560001',
        'promo code 2024',
        'error code 5003',
        'zip code 78701',
        'Zip code 400001',
        'invoice code 2024',
        'My code 123456',
      ]) {
        expect(
          kinds(t).where((k) => k == SmartCardKind.otp),
          isEmpty,
          reason: t,
        );
      }
      expect(
        kinds('open https://x.example/cb?code=123456 now')
            .where((k) => k == SmartCardKind.otp),
        isEmpty,
      );
      expect(kinds('Your login code is 482913'), [SmartCardKind.otp]);
      expect(kinds('Your verification code: 7391'), [SmartCardKind.otp]);
      expect(kinds('security code 123-456'), [SmartCardKind.otp]);
    });

    test('a pin code in an address gives the address chip only', () {
      expect(
        kinds('Ship to 12 MG Road, Bangalore, Karnataka, PIN code 560001'),
        [SmartCardKind.address],
      );
      expect(kinds('OTP 560001 for 12 MG Road, Bangalore 560001'), [
        SmartCardKind.address,
      ]);
    });

    test('address: everyday lines with short street words are not '
        'addresses', () {
      for (final t in [
        'Pick 3 items on the way, then call me, ok',
        'We had 2 dr visits today, tomorrow, and Friday',
        'Got 5 ct of paper, 3 boxes, done',
        'Add 2 cups, 1 lane, and a st of ideas',
      ]) {
        expect(kinds(t), isEmpty, reason: t);
      }
    });

    test('address starts at the house number; a short venue name before it '
        'stays, prose does not', () {
      expect(
        findAddress(
          'My pin code is 560001, ship to 12 MG Road, Bangalore 560001',
        ),
        '12 MG Road, Bangalore 560001',
      );
      expect(
        findAddress('Venue: BluePeak, 410 Congress Ave, Austin 78701'),
        'BluePeak\n410 Congress Ave, Austin 78701',
      );
      expect(
        findAddress('Ship to 410 Congress Ave, Floor 6, Austin, TX 78701'),
        '410 Congress Ave, Floor 6\nAustin, TX 78701',
      );
      expect(findAddress('12 mg road, 560001'), isNull);
    });

    test('bubbleView: a link card shows only with a preview; a link with no '
        'card keeps its inline link', () {
      final s = classify('see https://x.example/a and call +1 512 555 0142');
      final none = bubbleView(s, {'https://x.example/a': null}, cards: true);
      expect(none.shown.map((c) => c.kind), [SmartCardKind.phone]);
      expect(none.carded, isEmpty);
      expect(none.chipped, contains('phone+1 512 555 0142'));
      final some = bubbleView(s, {
        'https://x.example/a': {'title': 'T', 'site': 'x.example'},
      }, cards: true);
      expect(some.shown.map((c) => c.kind), [
        SmartCardKind.link,
        SmartCardKind.phone,
      ]);
      expect(some.carded, contains('https://x.example/a'));
      final caption = bubbleView(s, {
        'https://x.example/a': {'title': 'T'},
      }, cards: false);
      expect(
        [caption.shown.length, caption.carded.length, caption.chipped.length],
        [0, 0, 0],
      );
    });

    test("L66: the tray's address rule: ordinal house number, up to 4 name "
        'words that may end in a comma', () {
      final a = findAddress(
        'Office is at 4th Floor, Prestige Tower, MG Road, Bengaluru 560001',
      );
      expect(
        a?.replaceAll('\n', ', '),
        '4th Floor, Prestige Tower, MG Road, Bengaluru 560001',
      );
      expect(findAddress('Meet at 22nd Main Road 560001'), isNotNull);
      expect(findAddress('Come to 3rd Cross Rd 560001'), isNotNull);
      expect(
        findAddress('Deliver to 12B Green Park Extension Sector, Delhi 110016'),
        isNotNull,
      );
      expect(findAddress('2 dr visits, 3 tests, 4 follow ups'), isNull);
      expect(findAddress('We need 5 ct of paper, glue, tape'), isNull);
      expect(
        findAddress('Pick 3rd party tools, then 4th Floor, Tower, Delhi'),
        isNull,
      );
    });

    test('L66: street words and ordinal suffixes match in any casing, like '
        "the tray's (?i:)", () {
      expect(findAddress('Deliver to 12 MG sTreet, Pune 411001'), isNotNull);
      expect(findAddress('Come to 3rd Cross rD 560001'), isNotNull);
      expect(findAddress('Meet at 22Nd Main ROAD 560001'), isNotNull);
      expect(findAddress('2 dR visits, 3 tests, 4 follow ups'), isNull);
    });
  });

  group('phone extras', () {
    test('links keep the full stop out; www gets https', () {
      final t = linkTokens('see www.zinwe.io. and https://zinwe.io/a).');
      final urls = [
        for (final x in t)
          if (x.kind == SmartTokenKind.url) (x.text, x.href),
      ];
      expect(urls, [
        ('www.zinwe.io', 'https://www.zinwe.io'),
        ('https://zinwe.io/a', 'https://zinwe.io/a'),
      ]);
      expect(
        t.map((x) => x.text).join(),
        'see www.zinwe.io. and https://zinwe.io/a).',
      );
    });

    test('C43: never ask a preview for a private host or a secret-looking '
        'parameter', () {
      expect(mayPreview('https://zinwe.io/pricing'), isTrue);
      expect(mayPreview('https://zinwe.io:8443/a'), isTrue);
      for (final u in [
        'http://localhost/a',
        'http://printer.local/',
        'http://192.168.1.4/admin',
        'http://10.0.0.2/',
        'https://8.8.8.8/',
        'http://[::1]/',
        'http://intranet/',
        'https://a:b@zinwe.io/',
        'https://zinwe.io/cb?code=1234',
        'https://zinwe.io/reset?token=abc',
        'https://zinwe.io/#access_token=abc',
        'https://zinwe.io:22/',
        'ftp://zinwe.io/',
      ]) {
        expect(mayPreview(u), isFalse, reason: u);
      }
    });
  });
}
