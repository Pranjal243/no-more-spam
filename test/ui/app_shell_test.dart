import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/app.dart';

void main() {
  group('InboxResetApp shell', () {
    testWidgets('navigates between Connect, Review, and Finish tabs', (
      tester,
    ) async {
      await tester.pumpWidget(InboxResetApp());
      await tester.pumpAndSettle();

      expect(find.text('Connect a Mailbox'), findsOneWidget);

      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      expect(find.text('Review Senders'), findsOneWidget);

      await tester.tap(find.text('Finish'));
      await tester.pumpAndSettle();
      expect(find.text('Finish & Clean Up'), findsOneWidget);
    });

    testWidgets('configures both light and dark themes', (tester) async {
      await tester.pumpWidget(InboxResetApp());

      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.theme?.brightness, Brightness.light);
      expect(materialApp.darkTheme?.brightness, Brightness.dark);
    });
  });
}
