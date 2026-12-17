import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kwaainet_gui/src/daemon/config_file.dart';
import 'package:kwaainet_gui/src/daemon/features_state.dart';
import 'package:kwaainet_gui/src/daemon/paths.dart';
import 'package:kwaainet_gui/src/settings.dart';
import 'package:kwaainet_gui/src/ui/pages/settings_page.dart';
import 'package:kwaainet_gui/src/ui/theme/theme_variants.dart';
import 'package:kwaainet_gui/src/ui/widgets/config_editor_dialog.dart';
import 'package:kwaainet_gui/src/ui/widgets/kwaai_button.dart';

/// Seeds the settings draft the way the always-mounted Network and
/// Contribute tabs do.
class _SeedingTab extends ConsumerWidget {
  const _SeedingTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(featuresProvider)
        .when(
          loading: () => const SizedBox.shrink(),
          error: (e, _) => Text('$e'),
          data: (snapshot) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              ref.read(featuresDraftProvider.notifier).seed(snapshot);
            });
            return const SizedBox.shrink();
          },
        );
  }
}

final _theme = buildKwaaiTheme(ThemeVariantKey.kwaai, Brightness.dark);

void main() {
  late Directory home;

  setUp(() {
    home = Directory.systemTemp.createTempSync('kwaai-raw-config-');
    KwaainetPaths.debugOverrideHome(home.path);
  });

  tearDown(() {
    KwaainetPaths.debugResetHomeCache();
    home.deleteSync(recursive: true);
  });

  group('validateRaw', () {
    test('accepts a mapping', () {
      expect(ConfigFile.validateRaw('port: 8080\nmodel: x\n'), isNull);
    });

    test('rejects broken YAML with its position', () {
      expect(ConfigFile.validateRaw('port: [8080\n'), contains('line'));
    });

    test('rejects an empty file and a non-mapping top level', () {
      expect(ConfigFile.validateRaw(''), isNotNull);
      expect(ConfigFile.validateRaw('- a\n- b\n'), isNotNull);
    });
  });

  test('writeRaw round-trips verbatim and leaves no temp file', () {
    const text = '# kept\nport: 8080   # trailing\n';
    expect(ConfigFile.readRaw(), '');
    ConfigFile.writeRaw(text);
    expect(ConfigFile.readRaw(), text);
    expect(File('${ConfigFile.path}.tmp').existsSync(), isFalse);
  });

  test('writeRaw writes through a symlinked config.yaml', () {
    final real = File('${home.path}/real.yaml')..writeAsStringSync('a: 1\n');
    Link(ConfigFile.path).createSync(real.path);
    ConfigFile.writeRaw('a: 2\n');
    expect(FileSystemEntity.isLinkSync(ConfigFile.path), isTrue);
    expect(real.readAsStringSync(), 'a: 2\n');
  }, skip: Platform.isWindows);

  testWidgets('saving refuses a file changed on disk meanwhile', (
    tester,
  ) async {
    File(ConfigFile.path).writeAsStringSync('port: 1\n');
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: _theme,
          home: const Scaffold(body: ConfigEditorDialog()),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'port: 2\n');
    await tester.pump();
    File(ConfigFile.path).writeAsStringSync('port: 3\n');
    await tester.tap(find.text('Save'));
    await tester.pump();

    expect(File(ConfigFile.path).readAsStringSync(), 'port: 3\n');
    expect(find.text('Reload'), findsOneWidget);
    expect(container.read(restartNeededProvider), isFalse);
  });

  testWidgets('saving writes the text and asks for a restart', (tester) async {
    File(ConfigFile.path).writeAsStringSync('port: 1\n');
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: _theme,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showConfigEditor(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'port: [2\n');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(File(ConfigFile.path).readAsStringSync(), 'port: 1\n');

    await tester.enterText(find.byType(TextField), 'port: 2\n');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(File(ConfigFile.path).readAsStringSync(), 'port: 2\n');
    expect(container.read(restartNeededProvider), isTrue);
    expect(find.byType(ConfigEditorDialog), findsNothing);
  });

  testWidgets('opens with the caret at the top of the file', (tester) async {
    File(ConfigFile.path).writeAsStringSync('a: 1\nb: 2\n');
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: _theme,
          home: const Scaffold(body: ConfigEditorDialog()),
        ),
      ),
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(
      field.controller!.selection,
      const TextSelection.collapsed(offset: 0),
    );
  });

  for (final external in [false, true]) {
    testWidgets('Edit Config… enabled=${!external} when external=$external', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: _theme,
          home: Scaffold(body: ConfigFileSection(external: external)),
        ),
      );
      final button = tester.widget<KwaaiButton>(find.byType(KwaaiButton));
      expect(button.onPressed == null, external);
      expect(
        find.textContaining('managed externally'),
        external ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('a secondary button keeps readable contrast in dark mode', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: _theme,
        home: Scaffold(
          body: KwaaiButton(
            label: 'Cancel',
            variant: KwaaiButtonVariant.secondary,
            onPressed: () {},
          ),
        ),
      ),
    );
    final style = tester.widget<FilledButton>(find.byType(FilledButton)).style!;
    final bg = style.backgroundColor!.resolve({})!;
    final fg = style.foregroundColor!.resolve({})!;
    final contrast =
        (fg.computeLuminance() + 0.05) / (bg.computeLuminance() + 0.05);
    expect(
      contrast.abs() > 3 || 1 / contrast > 3,
      isTrue,
      reason: 'fg $fg on bg $bg',
    );
  });

  testWidgets('after Save the settings form holds the new values', (
    tester,
  ) async {
    File(ConfigFile.path).writeAsStringSync('port: 1111\n');
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: _theme,
          home: Scaffold(
            body: Column(
              children: [
                const _SeedingTab(),
                Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showConfigEditor(context),
                    child: const Text('open'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(container.read(featuresDraftProvider)?.port, 1111);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'port: 2222\n');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final onDisk = container.read(featuresProvider).valueOrNull!;
    expect(onDisk.port, 2222);
    expect(container.read(featuresDraftProvider)?.port, 2222);
    expect(
      container.read(featuresDraftProvider.notifier).isDirty(onDisk),
      isFalse,
    );
  });

  testWidgets('the Chat tab keeps its fields when its own save reads back', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await Settings.load();
    File(ConfigFile.path).writeAsStringSync('model: m\n');
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: _theme,
          home: Scaffold(body: ChatSettingsTab(settings: settings)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final maxTokens = find
        .descendant(
          of: find.byType(ChatSettingsTab),
          matching: find.byType(TextField),
        )
        .first;
    await tester.enterText(maxTokens, '300');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(maxTokens).controller!.text, '300');

    await tester.tap(find.byType(Switch).first);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final chat = await ConfigFile.loadChat();
    expect(chat.maxTokens, 300);
    expect(chat.forwardChainOriginate, isTrue);
    expect(tester.widget<TextField>(maxTokens).controller!.text, '300');
  });

  testWidgets('an unsaved Chat edit survives a refresh', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await Settings.load();
    File(ConfigFile.path).writeAsStringSync('shard:\n  max_tokens: 100\n');
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: _theme,
          home: Scaffold(body: ChatSettingsTab(settings: settings)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final maxTokens = find
        .descendant(
          of: find.byType(ChatSettingsTab),
          matching: find.byType(TextField),
        )
        .first;
    await tester.enterText(maxTokens, '250');
    await tester.pump(const Duration(milliseconds: 100));
    // Another reader refreshes before the edit's save fires.
    container.invalidate(chatConfigProvider);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget<TextField>(maxTokens).controller!.text, '250');

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect((await ConfigFile.loadChat()).maxTokens, 250);
  });

  testWidgets('the Chat tab saves on top of a raw edit, not over it', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await Settings.load();
    File(ConfigFile.path).writeAsStringSync(
      'shard:\n  max_tokens: 100\n  forward_chain:\n    originate: true\n',
    );
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: _theme,
          home: Scaffold(
            body: Column(
              children: [
                Expanded(child: ChatSettingsTab(settings: settings)),
                Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showConfigEditor(context),
                    child: const Text('open'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(ConfigEditorDialog),
        matching: find.byType(TextField),
      ),
      'shard:\n  max_tokens: 100\n  forward_chain:\n    originate: false\n',
    );
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final maxTokens = find
        .descendant(
          of: find.byType(ChatSettingsTab),
          matching: find.byType(TextField),
        )
        .first;
    expect(tester.widget<TextField>(maxTokens).controller!.text, '100');
    await tester.enterText(maxTokens, '200');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final chat = await ConfigFile.loadChat();
    expect(chat.maxTokens, 200);
    expect(chat.forwardChainOriginate, isFalse);
  });

  testWidgets('leaving the Chat tab mid-pause saves and refreshes readers', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await Settings.load();
    File(ConfigFile.path).writeAsStringSync('shard:\n  max_tokens: 100\n');
    final container = ProviderContainer();
    addTearDown(container.dispose);
    // Another reader, like the chat's max-tokens label.
    final sub = container.listen(chatConfigProvider, (_, _) {});
    addTearDown(sub.close);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: _theme,
          home: Scaffold(body: ChatSettingsTab(settings: settings)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find
          .descendant(
            of: find.byType(ChatSettingsTab),
            matching: find.byType(TextField),
          )
          .first,
      '400',
    );
    await tester.pump(const Duration(milliseconds: 100));
    // Leave before the save timer fires: dispose starts the save.
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SizedBox()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect((await ConfigFile.loadChat()).maxTokens, 400);
    expect(
      (await tester.runAsync(() => container.read(chatConfigProvider.future)))!
          .maxTokens,
      400,
    );
  });
}
