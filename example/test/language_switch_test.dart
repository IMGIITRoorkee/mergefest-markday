// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markday_example/main.dart';

void main() {
  testWidgets('language switch changes between English and Hindi',
      (tester) async {
    await tester.pumpWidget(const ExampleApp());

    // App starts in English.
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).locale,
      const Locale('en'),
    );

    // Open the language menu.
    await tester.tap(find.byIcon(Icons.language));
    await tester.pumpAndSettle();

    // Select Hindi.
    final hindiOption = find.byWidgetPredicate(
      (widget) =>
          widget is PopupMenuItem<Locale> &&
          widget.value == const Locale('hi'),
    );

    expect(hindiOption, findsOneWidget);
    await tester.tap(hindiOption);
    await tester.pumpAndSettle();

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).locale,
      const Locale('hi'),
    );

    // Switch back to English.
    await tester.tap(find.byIcon(Icons.language));
    await tester.pumpAndSettle();

    final englishOption = find.byWidgetPredicate(
      (widget) =>
          widget is PopupMenuItem<Locale> &&
          widget.value == const Locale('en'),
    );

    await tester.tap(englishOption);
    await tester.pumpAndSettle();

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).locale,
      const Locale('en'),
    );
  });
}
