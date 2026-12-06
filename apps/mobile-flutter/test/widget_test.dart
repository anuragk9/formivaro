import 'package:flutter_test/flutter_test.dart';
import 'package:formivaro/main.dart';
void main() {
  testWidgets('shows foundation screen', (tester) async {
    await tester.pumpWidget(const FormivaroApp());
    expect(find.text('Formivaro'), findsOneWidget);
    expect(find.text('Check connection'), findsOneWidget);
  });
}
