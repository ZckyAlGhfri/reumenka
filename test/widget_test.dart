import 'package:flutter_test/flutter_test.dart';
import 'package:reumenka/main.dart';

void main() {
  testWidgets('Reumenka smoke test', (WidgetTester tester) async {
    // Memverifikasi bahwa ReumenkaApp dapat di-load tanpa crash
    await tester.pumpWidget(const ReumenkaApp());
    expect(find.text('Reumenka'), findsOneWidget);
  });
}