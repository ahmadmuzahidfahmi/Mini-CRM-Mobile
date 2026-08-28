// Basic smoke test: the app boots without throwing. It can't be pushed
// any further than the startup spinner under `flutter test` — ApiClient
// talks to a real FlutterSecureStorage instance with no test seam to
// inject a fake, and that plugin's calls never resolve inside the plain
// (non-integration) test harness, so AuthProvider.checkExistingSession()
// never completes here. That's a pre-existing gap in this app's
// testability, not something to work around with a one-off hack in a
// smoke test — worth revisiting with proper DI if real test coverage is
// ever wanted.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mini_crm_mobile/main.dart';

void main() {
  testWidgets('App boots without throwing', (WidgetTester tester) async {
    await tester.pumpWidget(const MiniCrmApp());
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
