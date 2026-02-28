import 'package:flutter_test/flutter_test.dart';
import 'package:prestamo/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const PrestamoApp());
    expect(find.byType(PrestamoApp), findsOneWidget);
  });
}
