import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenzora/main.dart';

void main() {
  testWidgets('Zenzora home screen renders core sections without layout overflow', (tester) async {
    SharedPreferences.setMockInitialValues({});
    // Set a realistic phone viewport. These are synchronous test-view setters.
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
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
