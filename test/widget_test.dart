import 'package:flutter_test/flutter_test.dart';
import 'package:minh/main.dart';

void main() {
  testWidgets('App loads correctly', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const TravelApp());

    // Verify app loads
    await tester.pump();
  });
}
