import 'package:flutter_test/flutter_test.dart';
import 'package:mix_juice/main.dart';

void main() {
  testWidgets('Tap increments the confirmation count', (tester) async {
    await tester.pumpWidget(const MixJuiceApp());
    expect(find.text('決定 0回'), findsOneWidget);
    await tester.tap(find.text('決定'));
    await tester.pumpAndSettle();
    expect(find.text('決定 1回'), findsOneWidget);
  });
}
