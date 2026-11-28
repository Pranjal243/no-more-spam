import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';
import 'package:inbox_reset/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/in_memory_local_data_store.dart';

final class _EmptyCredentialStore implements CredentialStore {
  @override
  Future<bool> hasAny() async => false;

  @override
  Future<ProviderCredentials?> read(String providerId) async => null;

  @override
  Future<void> write(String providerId, ProviderCredentials c) async {}

  @override
  Future<void> delete(String providerId) async {}

  @override
  Future<void> clearAll() async {}
}

/// Aggregate store whose saved file cannot be read.
final class _UnreadableStore implements SenderAggregateStore {
  @override
  Future<List<SenderAggregate>> loadAll() async =>
      throw const FormatException('corrupt');

  @override
  Future<void> saveAll(List<SenderAggregate> aggregates) async {}

  @override
  Future<void> clearAll() async {}
}

Widget _wrap(ReviewDashboardController controller, {VoidCallback? onConnect}) {
  return MaterialApp(
    theme: AppTheme.light(),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: ReviewScreen(controller: controller, onOpenConnect: onConnect),
    ),
  );
}

void main() {
  testWidgets('no stored password: says no mailbox is connected, not expired',
      (tester) async {
    final store = InMemoryLocalDataStore();
    final controller = ReviewDashboardController(
      aggregateStore: store,
      syncStateRepository: store,
      credentialStore: _EmptyCredentialStore(),
      analysisEngine: const InboxAnalysisEngine(useIsolate: false),
      initialHasCredentials: true,
    );
    addTearDown(controller.dispose);
    var connectTaps = 0;

    await tester.pumpWidget(_wrap(controller, onConnect: () => connectTaps++));
    await controller.scanInbox();
    await tester.pumpAndSettle();

    expect(controller.scanIssue, ReviewScanIssue.noCredentials);
    expect(controller.hasStoredCredentials, isFalse);
    expect(find.byKey(const Key('review_error_no_credentials')), findsOne);
    expect(find.text('No mailbox connected'), findsOneWidget);
    expect(find.text('App password expired or rejected'), findsNothing);
    final scanButton = tester.widget<FilledButton>(
      find.byKey(const Key('review_scan_inbox_button')),
    );
    expect(scanButton.onPressed, isNull, reason: 'Scan stays disabled');
  });

  testWidgets('unreadable saved results show a localized load error',
      (tester) async {
    final controller = ReviewDashboardController(
      aggregateStore: _UnreadableStore(),
      syncStateRepository: InMemoryLocalDataStore(),
      analysisEngine: const InboxAnalysisEngine(useIsolate: false),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(controller));
    await controller.loadFromAggregateStore();
    await tester.pumpAndSettle();

    expect(controller.scanIssue, ReviewScanIssue.loadFailed);
    expect(find.byKey(const Key('review_error_load_failed')), findsOneWidget);
    expect(find.text("Couldn't open saved results"), findsOneWidget);
  });

  testWidgets('an unexpected scan error shows a scan-specific message',
      (tester) async {
    final controller = ReviewDashboardController(
      aggregateStore: InMemoryLocalDataStore(),
      analysisEngine: const InboxAnalysisEngine(useIsolate: false),
      scanMailbox: () async => throw StateError('boom'),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(_wrap(controller));
    await controller.scanInbox();
    await tester.pumpAndSettle();

    expect(controller.scanIssue, ReviewScanIssue.otherError);
    expect(find.byKey(const Key('review_error_generic')), findsOneWidget);
    expect(find.text("The scan didn't finish"), findsOneWidget);
    expect(find.textContaining('testing your connection'), findsNothing);
  });
}
