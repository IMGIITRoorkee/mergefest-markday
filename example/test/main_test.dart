import 'package:flutter_test/flutter_test.dart';

import 'package:markday_example/main.dart';

void main() {
  testWidgets('shows external calendar import controls', (tester) async {
    await tester.pumpWidget(const ExampleApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Import external calendar'), findsOneWidget);
    expect(find.text('iCalendar URL'), findsOneWidget);
    expect(find.text('Import URL'), findsOneWidget);
    expect(find.text('Import file'), findsOneWidget);
  });
}
