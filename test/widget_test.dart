// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:esp_grabacion/main.dart';

void main() {
  testWidgets('Serial ports screen renders', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('Available Serial Ports'), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsOneWidget);

    await tester.pumpAndSettle();

    final noPortsText = find.text('No serial ports available');
    final errorText = find.textContaining('Could not read serial ports.');

    expect(
      noPortsText.evaluate().isNotEmpty || errorText.evaluate().isNotEmpty,
      isTrue,
    );
  });
}
