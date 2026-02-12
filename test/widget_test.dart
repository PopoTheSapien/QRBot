import 'package:flutter_test/flutter_test.dart';
import 'package:qrbot/main.dart';

void main() {
  testWidgets('App renders', (WidgetTester tester) async {
    await tester.pumpWidget(const QRBotApp());
    expect(find.text('QRBot'), findsOneWidget);
  });
}
