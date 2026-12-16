import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kwaainet_gui/src/ui/pages/settings_page.dart';
import 'package:kwaainet_gui/src/ui/theme/theme_variants.dart';

/// The Settings nav must scroll, not overflow, when the window is too small
/// to show every entry — in both the side rail and the bottom bar.
Future<void> _pumpNav(WidgetTester tester, Axis axis, Size box) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildKwaaiTheme(ThemeVariantKey.kwaai, Brightness.dark),
      // The test font's square glyphs make labels too wide for the 172px
      // rail; scale them down so only the nav's own overflow is under test.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(0.5)),
        child: child!,
      ),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox.fromSize(
            size: box,
            child: SettingsNav(
              axis: axis,
              extended: true,
              selectedIndex: 0,
              onSelect: (_) {},
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('side rail scrolls on a short window', (tester) async {
    await _pumpNav(tester, Axis.vertical, const Size(172, 200));
    expect(tester.takeException(), isNull);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
  });

  testWidgets('bottom bar scrolls on a narrow window', (tester) async {
    await _pumpNav(tester, Axis.horizontal, const Size(320, 80));
    expect(tester.takeException(), isNull);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
  });

  testWidgets('bottom bar stays centred when it fits', (tester) async {
    await tester.binding.setSurfaceSize(const Size(4000, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _pumpNav(tester, Axis.horizontal, const Size(4000, 80));
    expect(tester.takeException(), isNull);
    final left = tester.getTopLeft(find.text('Status')).dx;
    final right = 4000 - tester.getTopRight(find.text('About')).dx;
    expect((left - right).abs(), lessThan(40));
  });
}
