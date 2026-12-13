import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kwaainet_gui/src/ui/theme/theme_variants.dart';
import 'package:kwaainet_gui/src/ui/widgets/kwaai_chat_composer.dart';

void main() {
  Widget host(TextEditingController controller, {required bool continues}) =>
      MaterialApp(
        theme: buildKwaaiTheme(ThemeVariantKey.kwaai, Brightness.dark),
        home: Scaffold(
          body: KwaaiChatComposer(
            controller: controller,
            focusNode: FocusNode(),
            enabled: true,
            onSend: () {},
            continues: continues,
          ),
        ),
      );

  testWidgets('Send shows an ellipsis while it would continue', (tester) async {
    final controller = TextEditingController();
    await tester.pumpWidget(host(controller, continues: true));
    expect(find.byIcon(Icons.more_horiz), findsOneWidget);

    double fill() {
      final b = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.more_horiz),
      );
      return b.style!.backgroundColor!.resolve({})!.a;
    }

    final dim = fill();
    await tester.pump(const Duration(milliseconds: 1500));
    expect(fill(), greaterThan(dim), reason: 'it breathes');

    controller.text = 'a new question';
    await tester.pump();
    expect(find.byIcon(Icons.more_horiz), findsNothing);
    expect(find.byIcon(Icons.arrow_upward), findsOneWidget);
  });

  testWidgets('Send keeps the arrow when there is nothing to continue', (
    tester,
  ) async {
    await tester.pumpWidget(host(TextEditingController(), continues: false));
    expect(find.byIcon(Icons.arrow_upward), findsOneWidget);
  });
}
