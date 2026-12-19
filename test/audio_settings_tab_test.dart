import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kwaainet_gui/src/daemon/config_file.dart';
import 'package:kwaainet_gui/src/daemon/daemon_state.dart';
import 'package:kwaainet_gui/src/daemon/features_state.dart';
import 'package:kwaainet_gui/src/daemon/paths.dart';
import 'package:kwaainet_gui/src/settings.dart';
import 'package:kwaainet_gui/src/ui/pages/settings_page.dart';
import 'package:kwaainet_gui/src/ui/theme/theme_variants.dart';

void main() {
  late Settings settings;
  late ProviderContainer container;
  late Directory home;

  setUp(() {
    home = Directory.systemTemp.createTempSync('audio_tab');
    KwaainetPaths.debugOverrideHome(home.path);
  });
  tearDown(() {
    KwaainetPaths.debugResetHomeCache();
    home.deleteSync(recursive: true);
  });

  Future<void> pump(WidgetTester tester, {double width = 560}) async {
    SharedPreferences.setMockInitialValues({});
    settings = await Settings.load();
    container = ProviderContainer(
      overrides: [
        voiceConfigProvider.overrideWith((_) async => const VoiceConfig()),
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
          home: Scaffold(
            body: SizedBox(
              width: width,
              child: AudioSettingsTab(settings: settings),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('starts unset, and each switch saves and resets', (tester) async {
    await pump(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Reading voice'), findsOneWidget);
    expect(find.text('default'), findsNWidgets(5));
    expect(settings.voiceTtsEnabled, isNull);

    await tester.tap(find.text('Enable Text-to-Speech'));
    await tester.pumpAndSettle();
    expect(settings.voiceTtsEnabled, isFalse);
    expect(container.read(voiceTtsOnProvider), isFalse);
    expect(container.read(voiceSttOnProvider), isTrue);

    await tester.tap(find.byTooltip('Use the default'));
    await tester.pumpAndSettle();
    expect(settings.voiceTtsEnabled, isNull);
    expect(container.read(voiceTtsOnProvider), isTrue);
  });

  testWidgets('conversation implies sending, and is saved', (tester) async {
    await pump(tester);
    bool timeoutEnabled() =>
        tester.widget<TextField>(find.byType(TextField).first).enabled!;
    expect(timeoutEnabled(), isFalse);
    await tester.tap(find.text('Stays off'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Always on (conversation)').last);
    await tester.pumpAndSettle();
    expect(settings.voiceMicRearm, MicRearm.always);
    expect(timeoutEnabled(), isTrue);
    expect(container.read(voiceMicRearmProvider), MicRearm.always);

    await tester.tap(
      find.text('Send dictated messages when you stop speaking'),
    );
    await tester.pumpAndSettle();
    expect(settings.voiceAutoSend, isNull, reason: 'fixed on while it applies');
    final on = tester.widget<Switch>(find.byType(Switch).at(3));
    final fixed = tester.widget<Switch>(find.byType(Switch).at(4));
    expect(fixed.value, isTrue);
    expect(fixed.onChanged, isNull);
    expect(
      fixed.activeTrackColor,
      isNot(on.activeTrackColor),
      reason: 'a disabled switch does not look live',
    );
    // _Help keeps the other options' help in the tree, hidden, to hold its
    // height; count only the text that shows.
    final headphones = find.textContaining('Use headphones');
    final hidden = find.descendant(
      of: find.byWidgetPredicate((w) => w is Visibility && !w.visible),
      matching: headphones,
    );
    expect(
      headphones.evaluate().length - hidden.evaluate().length,
      Platform.isMacOS ? 0 : 1,
    );
  });

  testWidgets('closing Settings mid-edit keeps the edit', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField).last, '60');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(); // the save refreshes its providers
    await tester.pump(const Duration(milliseconds: 1));
    expect(tester.takeException(), isNull);
    expect(
      File(ConfigFile.path).readAsStringSync(),
      contains('idle_unload_secs: 60'),
    );
  });

  testWidgets('fits a narrow window', (tester) async {
    await pump(tester, width: 380);
    expect(tester.takeException(), isNull);
  });
}
