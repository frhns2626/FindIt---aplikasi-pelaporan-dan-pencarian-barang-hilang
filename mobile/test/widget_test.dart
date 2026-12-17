import 'package:flutter_test/flutter_test.dart';
import 'package:findit/main.dart';

void main() {
  testWidgets('FindIt app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const FindItApp());
    expect(find.text('FindIt'), findsOneWidget);
    expect(find.text('Lost and Found Campus'), findsOneWidget);
  });
}
