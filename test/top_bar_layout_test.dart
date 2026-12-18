import 'package:flutter_test/flutter_test.dart';

import 'package:kwaainet_gui/src/ui/pages/main_page.dart';

void main() {
  double x(double bar, {double tabs = 140}) =>
      topBarTabsX(barWidth: bar, leading: 240, tabs: tabs, trailing: 100);

  test('the tab strip centres on a wide bar', () {
    expect(x(1200), (1200 - 140) / 2);
  });

  test('a narrow bar slides it right of the leading group', () {
    // Centred would start at 210, inside the 240 + 24 leading group.
    expect(x(560), 264);
  });

  test('it is kept off the trailing group too', () {
    // Leading clamps nothing here; the trailing group pushes it left.
    expect(
      topBarTabsX(barWidth: 800, leading: 100, tabs: 140, trailing: 400),
      800 - 400 - 24 - 140,
    );
  });

  test('with no room either side it sits right of the leading group', () {
    expect(x(400), 264);
  });
}
