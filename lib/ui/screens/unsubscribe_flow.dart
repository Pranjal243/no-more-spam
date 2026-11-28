import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../analysis/analysis_models.dart';
import '../../core/app_config.dart';
import '../../core/models/unsubscribe_method.dart';
import '../../core/models/unsubscribe_record.dart';
import '../../l10n/app_localizations.dart';
import '../../unsubscribe/unsubscribe_session.dart';
import '../review/review_dashboard_controller.dart';
import '../review/review_formatters.dart';

/// Localized status label for [record]; [waitingForUser] tells a link or
/// email that is ready to open apart from a plain Pending.
String unsubscribeStatusLabel(
  AppLocalizations l10n,
  UnsubscribeRecord record, {
  bool waitingForUser = false,
}) {
  return switch (record.status) {
    UnsubscribeStatus.none => '',
    UnsubscribeStatus.pending =>
      waitingForUser ? l10n.unsubStatusWaiting : l10n.unsubStatusPending,
    UnsubscribeStatus.requested => l10n.unsubStatusRequested,
    UnsubscribeStatus.openedLink => record.method == UnsubscribeMethod.mailto
        ? l10n.unsubStatusOpenedEmail
        : l10n.unsubStatusOpenedLink,
    UnsubscribeStatus.needsAttention => l10n.unsubStatusNeedsAttention,
    UnsubscribeStatus.stillReceiving => l10n.unsubStatusStillReceiving,
  };
}

/// Status with its date when known, for badges on sender cards.
String unsubscribeStatusWithDate(
  AppLocalizations l10n,
  UnsubscribeRecord record,
) {
  final label = unsubscribeStatusLabel(l10n, record);
  final at = record.requestedAt;
  if (at == null) {
    return label;
  }
  return l10n.unsubStatusWithDate(label, formatShortDate(at));
}

/// Plain-language reason for a Needs attention record (never a URL).
String? unsubscribeReasonText(
  AppLocalizations l10n,
  UnsubscribeRecord record,
) {
  final reason = record.reason;
  if (record.status != UnsubscribeStatus.needsAttention || reason == null) {
    return null;
  }
  return switch (reason) {
    UnsubscribeAttentionReason.headersUnavailable =>
      l10n.unsubReasonHeadersUnavailable,
    UnsubscribeAttentionReason.noUnsubscribeOption => l10n.unsubReasonNoOption,
    UnsubscribeAttentionReason.serverRejected => record.httpStatus == null
        ? l10n.unsubReasonServerRejectedNoCode
        : l10n.unsubReasonServerRejected(record.httpStatus!),
    UnsubscribeAttentionReason.noResponse => l10n.unsubReasonNoResponse,
    UnsubscribeAttentionReason.tooManyRedirects =>
      l10n.unsubReasonTooManyRedirects,
    UnsubscribeAttentionReason.insecureTarget => l10n.unsubReasonInsecure,
    UnsubscribeAttentionReason.couldNotOpen => l10n.unsubReasonCouldNotOpen,
  };
}

/// Shows the confirmation sheet for [senders]. Resolves `true` to proceed.
///
/// Methods shown are those from the last scan; the action re-reads each
/// sender's latest email and may use a different option.
Future<bool> showUnsubscribeConfirmation(
  BuildContext context,
  List<SenderAnalysis> senders,
) async {
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _UnsubscribeConfirmSheet(senders: senders),
  );
  return confirmed ?? false;
}

class _UnsubscribeConfirmSheet extends StatelessWidget {
  const _UnsubscribeConfirmSheet({required this.senders});

  final List<SenderAnalysis> senders;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    int count(UnsubscribeMethod method) =>
        senders.where((s) => s.unsubscribeMethod == method).length;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Padding(
          key: const Key('unsub_confirm_sheet'),
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Semantics(
                header: true,
                child: Text(
                  l10n.unsubConfirmTitle(senders.length),
                  style: theme.textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.unsubConfirmMethodSummary(
                  count(UnsubscribeMethod.oneClick),
                  count(UnsubscribeMethod.https),
                  count(UnsubscribeMethod.mailto),
                  count(UnsubscribeMethod.none),
                ),
                key: const Key('unsub_confirm_method_summary'),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: senders.length,
                  itemBuilder: (context, index) {
                    final sender = senders[index];
                    final host = sender.unsubscribeInfo.targetHost;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(senderDisplayTitle(sender)),
                      subtitle: Text(
                        host == null
                            ? localizedUnsubscribeLabel(
                                l10n,
                                sender.unsubscribeMethod,
                              )
                            : '${localizedUnsubscribeLabel(
                                l10n,
                                sender.unsubscribeMethod,
                              )} · $host',
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.unsubConfirmNothingDeleted(AppConfig.appName),
                      key: const Key('unsub_confirm_nothing_deleted'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.unsubConfirmLinkNote,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 8,
                overflowSpacing: 8,
                overflowAlignment: OverflowBarAlignment.end,
                children: <Widget>[
                  TextButton(
                    key: const Key('unsub_confirm_cancel'),
                    onPressed: () => Navigator.of(context).pop(false),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    child: Text(l10n.unsubConfirmCancel),
                  ),
                  FilledButton(
                    key: const Key('unsub_confirm_proceed'),
                    onPressed: () => Navigator.of(context).pop(true),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    child: Text(l10n.unsubConfirmProceed(senders.length)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-screen results of an [UnsubscribeSession]: per-sender status with
/// open and retry actions. Starts the session and disposes it on close, which
/// drops the in-memory unsubscribe targets.
class UnsubscribeResultsPage extends StatefulWidget {
  /// Creates an [UnsubscribeResultsPage].
  const UnsubscribeResultsPage({required this.session, super.key});

  /// The batch to run and show.
  final UnsubscribeSession session;

  @override
  State<UnsubscribeResultsPage> createState() => _UnsubscribeResultsPageState();
}

class _UnsubscribeResultsPageState extends State<UnsubscribeResultsPage> {
  UnsubscribeSession get _session => widget.session;

  @override
  void initState() {
    super.initState();
    _session.addListener(_changed);
    // Start after the first frame: status updates notify the Review screen,
    // which must not rebuild while this page is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_session.run());
      }
    });
  }

  void _changed() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _session
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tasks = _session.tasks;

    return Scaffold(
      key: const Key('unsub_results_page'),
      appBar: AppBar(title: Text(l10n.unsubResultsTitle)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_session.running) const LinearProgressIndicator(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Semantics(
              liveRegion: true,
              child: Text(
                l10n.unsubResultsSummary(
                  _session.countWhere(UnsubscribeStatus.requested),
                  _session.countWhere(UnsubscribeStatus.openedLink),
                  _session.countWhere(UnsubscribeStatus.needsAttention),
                ),
                key: const Key('unsub_results_summary'),
                style: theme.textTheme.titleSmall,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              l10n.unsubResultsHonestNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: tasks.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) =>
                  _ResultRow(session: _session, task: tasks[index]),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                key: const Key('unsub_results_done'),
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(l10n.unsubResultsDone),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.session, required this.task});

  final UnsubscribeSession session;
  final UnsubscribeTask task;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final record = task.record;
    final status = unsubscribeStatusLabel(
      l10n,
      record,
      waitingForUser: task.readyToOpen,
    );
    final reason = unsubscribeReasonText(l10n, record);
    final host = task.host;
    final key = task.sender.senderKey;
    final attention = record.status == UnsubscribeStatus.needsAttention;

    return Padding(
      key: Key('unsub_result_$key'),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  senderDisplayTitle(task.sender),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (task.busy)
                const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Text(
                  status,
                  key: Key('unsub_status_$key'),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: attention ? scheme.error : scheme.primary,
                  ),
                ),
            ],
          ),
          if (reason != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              reason,
              key: Key('unsub_reason_$key'),
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (task.readyToOpen && host != null) ...<Widget>[
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              key: Key('unsub_open_$key'),
              onPressed: () => unawaited(session.open(task)),
              icon: Icon(
                task.action == UnsubscribeAction.openEmail
                    ? Icons.mail_outline
                    : Icons.open_in_browser,
              ),
              label: Text(
                task.action == UnsubscribeAction.openEmail
                    ? l10n.unsubOpenEmailButton(host)
                    : l10n.unsubOpenLinkButton(host),
              ),
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            ),
          ],
          if (attention && !task.busy) ...<Widget>[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: Key('unsub_retry_$key'),
              onPressed: () => unawaited(session.retry(task)),
              icon: const Icon(Icons.refresh),
              label: Text(l10n.unsubRetryButton),
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
            ),
          ],
        ],
      ),
    );
  }
}

/// Shows the Still receiving view: senders that emailed after a request,
/// with Scan again and Unsubscribe again. [focus] shows one sender's status
/// first (from the per-sender button).
Future<void> showStillReceivingSheet(
  BuildContext context, {
  required ReviewDashboardController controller,
  required Future<void> Function() onRescan,
  SenderAnalysis? focus,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _StillReceivingSheet(
      controller: controller,
      onRescan: onRescan,
      focus: focus,
    ),
  );
}

class _StillReceivingSheet extends StatelessWidget {
  const _StillReceivingSheet({
    required this.controller,
    required this.onRescan,
    this.focus,
  });

  final ReviewDashboardController controller;
  final Future<void> Function() onRescan;
  final SenderAnalysis? focus;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final still = controller.stillReceivingSenders;
    final focused = focus;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Padding(
          key: const Key('still_receiving_sheet'),
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (focused != null) ...<Widget>[
                Text(
                  l10n.stillReceivingSenderStatus,
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  senderDisplayTitle(focused),
                  style: theme.textTheme.titleMedium,
                ),
                Text(
                  focused.unsubscribeRecord.status == UnsubscribeStatus.none
                      ? l10n.stillReceivingNoRequestYet
                      : unsubscribeStatusWithDate(
                          l10n,
                          focused.unsubscribeRecord,
                        ),
                  key: const Key('still_receiving_focus_status'),
                ),
                if (unsubscribeReasonText(l10n, focused.unsubscribeRecord)
                    case final reason?)
                  Text(reason, style: theme.textTheme.bodySmall),
                const Divider(height: 24),
              ],
              Semantics(
                header: true,
                child: Text(
                  l10n.stillReceivingTitle,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                still.isEmpty
                    ? l10n.stillReceivingEmpty
                    : l10n.stillReceivingBody,
                key: const Key('still_receiving_message'),
              ),
              if (still.isNotEmpty)
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: still.length,
                    itemBuilder: (context, index) {
                      final sender = still[index];
                      final requested = sender.unsubscribeRecord.requestedAt;
                      return ListTile(
                        key: Key('still_receiving_${sender.senderKey}'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(senderDisplayTitle(sender)),
                        subtitle: Text(
                          l10n.stillReceivingDetail(
                            requested == null
                                ? '–'
                                : formatShortDate(requested),
                            formatShortDate(sender.lastSeen),
                          ),
                        ),
                        trailing: TextButton(
                          key: Key('still_receiving_retry_${sender.senderKey}'),
                          onPressed: () {
                            controller.setSenderSelection(
                              sender.senderKey,
                              SenderSelectionState.unsubscribe,
                            );
                            Navigator.of(context).pop();
                          },
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          child: Text(l10n.stillReceivingTryAgain),
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('still_receiving_rescan'),
                onPressed: controller.canScan
                    ? () {
                        Navigator.of(context).pop();
                        unawaited(onRescan());
                      }
                    : null,
                icon: const Icon(Icons.refresh),
                label: Text(l10n.stillReceivingRescan),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
