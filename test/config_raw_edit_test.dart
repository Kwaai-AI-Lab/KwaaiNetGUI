import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kwaainet_gui/src/daemon/config_file.dart';
import 'package:kwaainet_gui/src/daemon/features_state.dart';
import 'package:kwaainet_gui/src/daemon/paths.dart';
import 'package:kwaainet_gui/src/ui/theme/theme_variants.dart';
import 'package:kwaainet_gui/src/ui/widgets/config_editor_dialog.dart';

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
}
