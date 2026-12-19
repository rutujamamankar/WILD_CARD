import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wildhack/widgets/tiger_reference_image.dart';

void main() {
  group('TigerReferenceImage Widget', () {
    testWidgets('renders fallback icon when imagePath is null', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TigerReferenceImage(imagePath: null),
          ),
        ),
      );

      expect(find.byIcon(Icons.pets_rounded), findsOneWidget);
    });

    testWidgets('renders fallback icon and tiger ID when imagePath is empty', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TigerReferenceImage(
              imagePath: '',
              tigerId: 'T-02',
              commonName: 'Maya',
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.pets_rounded), findsOneWidget);
      expect(find.text('T-02'), findsOneWidget);
    });

    testWidgets('renders fallback when imagePath is generic placeholder', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TigerReferenceImage(
              imagePath: 'assets/images/tiger.jpeg',
              tigerId: 'T-05',
              commonName: 'Wagdoh',
              flankSide: 'LEFT',
            ),
          ),
        ),
      );

      // Should NOT show the generic placeholder image; should show the fallback with tiger metadata
      expect(find.byIcon(Icons.pets_rounded), findsOneWidget);
      expect(find.text('T-05'), findsOneWidget);
      expect(find.text('LEFT'), findsOneWidget);
    });

    testWidgets('renders asset image provider when imagePath is a real asset', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TigerReferenceImage(
              imagePath: 'assets/tiger_db_photo/WhatsApp Image 2026-10-16 at 9.24.24 PM (1).jpeg',
            ),
          ),
        ),
      );

      expect(find.byType(Image), findsOneWidget);
    });
  });
}
