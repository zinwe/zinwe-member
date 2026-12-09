import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

Widget _host(Widget child) => MaterialApp(
  theme: ZinweTheme.light(),
  home: Scaffold(
    body: Padding(padding: const EdgeInsets.all(16), child: child),
  ),
);

void main() {
  test(
    'Geist is the family everywhere and its files ship in the package',
    () async {
      expect(ZinweType.body.fontFamily, 'packages/zinwe_ui/Geist');
      expect(ZinweType.phoneTitle.fontFamily, 'packages/zinwe_ui/Geist');
      final theme = ZinweTheme.light();
      expect(theme.textTheme.bodyMedium?.fontFamily, 'packages/zinwe_ui/Geist');
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        final data = await rootBundle.load(
          'packages/zinwe_ui/fonts/Geist-$weight.ttf',
        );
        expect(data.lengthInBytes, greaterThan(10000), reason: weight);
      }
    },
  );

  test('initials take the first letters of up to two words', () {
    expect(initialsOf('Kitecrest Digital'), 'KD');
    expect(initialsOf('acme'), 'A');
    expect(initialsOf('  Blue  Fox Labs '), 'BF');
    expect(initialsOf(''), '?');
  });

  testWidgets('code field keeps digits only, at most 6, and reports a full '
      'code', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    String? done;
    await tester.pumpWidget(
      _host(
        ZinweCodeField(controller: controller, onCompleted: (c) => done = c),
      ),
    );
    await tester.enterText(find.byType(TextField), '48a29');
    expect(controller.text, '4829');
    expect(done, isNull);
    await tester.enterText(find.byType(TextField), '4829135');
    expect(controller.text, '482913');
    expect(done, '482913');
  });

  testWidgets('choice row shows initials, title, subtitle and taps', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(
        ZinweChoiceRow(
          title: 'Kitecrest Digital',
          subtitle: "Ananya's team",
          onTap: () => taps++,
        ),
      ),
    );
    expect(find.text('KD'), findsOneWidget);
    expect(find.text("Ananya's team"), findsOneWidget);
    await tester.tap(find.text('Kitecrest Digital'));
    expect(taps, 1);
    expect(
      tester.getSize(find.byType(InkWell)).height,
      greaterThanOrEqualTo(44),
    );
  });
}
