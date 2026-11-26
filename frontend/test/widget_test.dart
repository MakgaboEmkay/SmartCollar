import 'package:flutter_test/flutter_test.dart';
import 'package:smartcollar_frontend/app/smartcollar_app.dart';

void main() {
  testWidgets('application starts with SmartCollar identity', (tester) async {
    await tester.pumpWidget(const SmartCollarApp());

    expect(find.text('SmartCollar'), findsOneWidget);
    expect(find.text('LIVESTOCK CARE, CONNECTED'), findsOneWidget);
  });
}
