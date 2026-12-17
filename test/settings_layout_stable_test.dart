import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kwaainet_gui/src/daemon/daemon_state.dart';
import 'package:kwaainet_gui/src/daemon/paths.dart';
import 'package:kwaainet_gui/src/media/voice_state.dart';
import 'package:kwaainet_gui/src/settings.dart';
import 'package:kwaainet_gui/src/ui/pages/settings_page.dart';
import 'package:kwaainet_gui/src/ui/theme/theme_variants.dart';
import 'package:kwaainet_gui/src/ui/widgets/kwaai_dropdown.dart';

/// Changing a setting must not move or resize anything on its tab.
void main() {
  /// Where each control and each line of text is. The text a control shows
  /// for its own value may change; its place may not.
  Map<String, Rect> places(WidgetTester tester) {
    final out = <String, Rect>{};
    void add(String kind, Finder f) {
      for (final (i, e) in f.evaluate().indexed) {
        final box = e.renderObject! as RenderBox;
        out['$kind $i'] = box.localToGlobal(Offset.zero) & box.size;
      }
    }

    add('switch', find.byType(Switch));
    add('dropdown', find.byWidgetPredicate((w) => w is KwaaiDropdown));
    add('field', find.byType(TextField));
    add('row', find.byType(Row));
    return out;
  }

  Future<void> check(WidgetTester tester, Widget tab, double width) async {
    tester.view.physicalSize = Size(width, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        mediaStatusProvider.overrideWith((_) async => null),
        daemonStatusProvider.overrideWith((_) => const Stream.empty()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildKwaaiTheme(ThemeVariantKey.kwaai, Brightness.dark),
          // The test font's square glyphs are far wider than the real ones.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(0.6)),
            child: child!,
          ),
          home: Scaffold(body: tab),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final before = places(tester);

    void unmoved(String after) {
      final now = places(tester);
      expect(now.keys, before.keys, reason: 'controls after $after');
      for (final k in before.keys) {
        expect(now[k], before[k], reason: '$k after $after');
      }
    }

    for (var i = 0; i < find.byType(Switch).evaluate().length; i++) {
      for (final time in ['first', 'second']) {
        await tester.tap(find.byType(Switch).at(i), warnIfMissed: false);
        await tester.pumpAndSettle();
        unmoved('$time tap of switch $i');
      }
    }
    final dropdowns = find.byWidgetPredicate((w) => w is KwaaiDropdown);
    for (var i = 0; i < dropdowns.evaluate().length; i++) {
      final items = (tester.widget(dropdowns.at(i)) as KwaaiDropdown).items;
      for (final item in items.take(4)) {
        // Through the callback: the menu itself is not what is under test.
        final w = tester.widget(dropdowns.at(i)) as dynamic;
        if (!(w.enabled as bool)) continue;
        (w.onChanged as Function)(item.value);
        await tester.pumpAndSettle();
        unmoved('dropdown $i = ${item.label}');
      }
    }
    for (var i = 0; i < find.byType(TextField).evaluate().length; i++) {
      for (final text in ['x', '40', '']) {
        await tester.enterText(find.byType(TextField).at(i), text);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        unmoved('field $i = "$text"');
      }
    }
  }

  late Directory home;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    home = Directory.systemTemp.createTempSync('kwaai-layout-');
    KwaainetPaths.debugOverrideHome(home.path);
  });
  tearDown(() {
    KwaainetPaths.debugResetHomeCache();
    home.deleteSync(recursive: true);
  });

  for (final width in [420.0, 800.0]) {
    testWidgets('Audio, $width wide', (tester) async {
      final settings = await Settings.load();
      await check(tester, AudioSettingsTab(settings: settings), width);
    });
    testWidgets('Contribute, $width wide', (tester) async {
      await check(tester, const ContributeTab(), width);
    });
  }
}
