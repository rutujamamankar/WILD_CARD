
import 'package:flutter_test/flutter_test.dart';
import 'package:wildhack/main.dart';

void main() {
  testWidgets('WildHack app launches successfully',
      (WidgetTester tester) async {
    await tester.pumpWidget(const WildHackApp());

    // Run the splash animation without waiting for its full delay.
    await tester.pump();

    expect(find.text('WILDCARD'), findsOneWidget);
    expect(find.text('RANGER FIELD COMPANION'), findsOneWidget);
  });
}