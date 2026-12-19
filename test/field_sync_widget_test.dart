import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wildhack/screens/dashboard_screen.dart';

void main() {
  testWidgets('DashboardScreen switches to FieldSyncPage tab when Field Sync is tapped', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      const MaterialApp(
        home: DashboardScreen(initialIndex: 0),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    // Find "Field Sync" nav item and tap it
    final navItem = find.text('Field Sync');
    expect(navItem, findsOneWidget);
    await tester.tap(navItem);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('FIELD LAN SYNC'), findsOneWidget);
  });
}
