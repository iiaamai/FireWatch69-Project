import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:responder_mobile/app.dart';

void main() {
  testWidgets('Responder login screen smoke test', (WidgetTester tester) async {
    dotenv.testLoad(fileInput: 'USE_MOCK=true');
    await tester.pumpWidget(const ResponderApp());

    expect(find.text('Sign in'), findsWidgets);
    expect(find.text('Fire incident response'), findsOneWidget);
  });
}
