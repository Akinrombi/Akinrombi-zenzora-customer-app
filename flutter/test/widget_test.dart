import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zenzora/main.dart';

void main() {
  testWidgets('Zenzora home screen renders core sections without layout overflow', (tester) async {
    await tester.view.setPhysicalSize(const Size(390, 844));
    await tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: ZenzoraApp()));
    await tester.pumpAndSettle();

    expect(find.text('Your food don land.'), findsOneWidget);
    expect(find.text('Vibe Picks'), findsOneWidget);
    expect(find.textContaining('Friday Drop'), findsOneWidget);
    expect(find.text('Squad Order'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
