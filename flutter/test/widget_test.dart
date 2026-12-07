import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zenzora/main.dart';

void main() {
  testWidgets('Zenzora home screen renders core sections', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: ZenzoraApp()));
    await tester.pumpAndSettle();

    expect(find.text('Your food don land.'), findsOneWidget);
    expect(find.text('Vibe Picks'), findsOneWidget);
    expect(find.text('Friday Drop 🔥'), findsOneWidget);
    expect(find.text('Squad Order'), findsOneWidget);
  });
}
