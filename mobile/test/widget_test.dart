import 'package:flutter_test/flutter_test.dart';
import 'package:sama_sagnse_mobile/main.dart';

void main() {
  testWidgets('Sama Sagnsé affiche le portail à 3 choix', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SamaSagnseMobileApp());
    expect(find.text('Je veux acheter'), findsOneWidget);
    expect(find.text('Je suis livreur'), findsOneWidget);
    expect(find.text('Je travaille chez Sama Sagnsé'), findsOneWidget);
  });
}
