// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:film_stock/main.dart';

void main() {
  testWidgets('Film stock app renders correctly', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const FilmStockApp());

    // Verify the app title is shown
    expect(find.text('Film Stock Simulator'), findsOneWidget);

    // Verify the image preview placeholder is shown
    expect(find.byIcon(Icons.photo_camera), findsOneWidget);

    // Verify at least one film stock is shown
    expect(find.text('APX 25'), findsOneWidget);
  });
}
