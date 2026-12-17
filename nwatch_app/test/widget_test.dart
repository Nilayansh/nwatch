import 'package:flutter_test/flutter_test.dart';
import 'package:nwatch_app/main.dart';

void main() {
  testWidgets('App renders splash and NWatch Deck header', (WidgetTester tester) async {
    await tester.pumpWidget(const NWatchDeckApp());
    expect(find.text('NWATCH DECK'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('NWATCH DECK'), findsOneWidget);
  });
}
