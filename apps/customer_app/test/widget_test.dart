import 'package:customer_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('customer app root renders its configured MaterialApp', (
    tester,
  ) async {
    await tester.pumpWidget(const FoodDeliveryApp());
    await tester.pump();

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).title,
      isNotEmpty,
    );
  });
}
