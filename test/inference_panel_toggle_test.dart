import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kwaainet_gui/src/settings.dart';
import 'package:kwaainet_gui/src/ui/theme/theme_variants.dart';
import 'package:kwaainet_gui/src/ui/widgets/inference_panel.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Settings settings;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await Settings.load();
    container = ProviderContainer(
      overrides: [settingsProvider.overrideWithValue(settings)],
    );
  });
  tearDown(() => container.dispose());

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildKwaaiTheme(ThemeVariantKey.kwaai, Brightness.dark),
        home: const Scaffold(body: InferencePanelToggle()),
      ),
    ),
  );

  testWidgets('absent while the panel is disabled in Settings', (tester) async {
    await pump(tester);
    expect(find.byType(IconButton), findsNothing);
    expect(container.read(inferencePanelVisibleProvider), isFalse);
  });

  testWidgets('hides and shows the panel, and remembers it', (tester) async {
    container.read(inferencePanelEnabledProvider.notifier).state = true;
    await pump(tester);
    expect(container.read(inferencePanelVisibleProvider), isTrue);

    await tester.tap(find.byTooltip('Hide inference panel'));
    await tester.pump();
    expect(container.read(inferencePanelVisibleProvider), isFalse);
    expect(settings.inferencePanelOpen, isFalse);
    // Still enabled: hiding is not turning the feature off.
    expect(container.read(inferencePanelEnabledProvider), isTrue);

    await tester.tap(find.byTooltip('Show inference panel'));
    await tester.pump();
    expect(container.read(inferencePanelVisibleProvider), isTrue);
    expect(settings.inferencePanelOpen, isTrue);
  });
}
