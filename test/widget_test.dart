import 'package:flutter_test/flutter_test.dart';
import 'package:bloop/main.dart';

void main() {
  testWidgets('WAYV app starts', (WidgetTester tester) async {
    await tester.pumpWidget(const WayvApp());

    expect(find.text('WAYV'), findsOneWidget);
  });
}
