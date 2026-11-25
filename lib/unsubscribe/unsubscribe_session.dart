import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../analysis/analysis_models.dart';
import '../analysis/header_parsing.dart';
import '../core/models/unsubscribe_method.dart';
import '../core/models/unsubscribe_record.dart';
import '../onboarding/link_opener.dart';
import '../providers/imap/imap_reader_service.dart';
import 'one_click_client.dart';

/// What the app does for one sender, decided from fresh headers.
enum UnsubscribeAction {
  /// RFC 8058 POST, sent in the background.
  oneClick,

  /// Open the HTTPS unsubscribe page in an in-app browser tab.
  openLink,

  /// Open a prefilled email in the device's mail app (never sent by us).
  openEmail,

  /// No usable unsubscribe option.
  unavailable,
}

/// Picks the best method from freshly fetched unsubscribe headers:
/// one-click only when both an HTTPS `List-Unsubscribe` URL and
/// `List-Unsubscribe-Post: List-Unsubscribe=One-Click` are present, then the
/// HTTPS link, then `mailto`.
({UnsubscribeAction action, Uri? target}) chooseUnsubscribeAction(
  ParsedUnsubscribe fresh,
) {
  final https = fresh.primaryHttpsUrl;
  if (https != null && fresh.hasOneClickPost) {
    return (action: UnsubscribeAction.oneClick, target: https);
  }
  if (https != null) {
    return (action: UnsubscribeAction.openLink, target: https);
  }
  final mailto = fresh.primaryMailtoUri;
  if (mailto != null) {
    return (action: UnsubscribeAction.openEmail, target: mailto);
  }
  return (action: UnsubscribeAction.unavailable, target: null);
}

/// Supplies fresh unsubscribe headers for a sender at execution time.
abstract interface class FreshUnsubscribeSource {
  /// Parsed unsubscribe options of the sender's newest message, or `null`
  /// when no message from the sender is left. Throws when the mailbox
  /// cannot be read.
  Future<ParsedUnsubscribe?> fetch(SenderAnalysis sender);
}

/// [FreshUnsubscribeSource] reading the mailbox read-only over IMAP.
final class ImapFreshUnsubscribeSource implements FreshUnsubscribeSource {
  /// Creates an [ImapFreshUnsubscribeSource].
  ImapFreshUnsubscribeSource(this._reader);

  final ImapReaderService _reader;

  @override
  Future<ParsedUnsubscribe?> fetch(SenderAnalysis sender) async {
    final header = await _reader.fetchLatestUnsubscribeHeaders(
      listId: sender.listId,
      // A domain matches every sender at a consumer mail domain, so those
      // are looked up by their full address.
      from: sender.listId != null
          ? null
          : isConsumerMailDomain(sender.senderDomain) &&
                  sender.primaryAddress.contains('@')
              ? sender.primaryAddress
              : sender.senderDomain,
    );
    if (header == null) {
      return null;
    }
    return parseListUnsubscribe(
      header.listUnsubscribe,
      header.listUnsubscribePost,
    );
  }
}

/// Source used when no mailbox is connected: every fetch fails.
final class UnavailableUnsubscribeSource implements FreshUnsubscribeSource {
  /// Creates an [UnavailableUnsubscribeSource].
  const UnavailableUnsubscribeSource();

  @override
  Future<ParsedUnsubscribe?> fetch(SenderAnalysis sender) =>
      Future<ParsedUnsubscribe?>.error(StateError('No mailbox connected.'));
}

/// Opens a prefilled `mailto:` link in the device's mail app.
abstract interface class MailtoOpener {
  /// Returns whether the mail app opened.
  Future<bool> openMailto(Uri mailto);
}

/// [MailtoOpener] using the platform mail app. The app never sends mail.
final class UrlLauncherMailtoOpener implements MailtoOpener {
  /// Creates a [UrlLauncherMailtoOpener].
  const UrlLauncherMailtoOpener();

  @override
  Future<bool> openMailto(Uri mailto) async {
    if (mailto.scheme.toLowerCase() != 'mailto') {
      return false;
    }
    try {
      return await launchUrl(mailto, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }
}

/// Free-tier cap hook (enforced in Step 9).
abstract interface class UnsubscribeQuota {
  /// How many of [requested] senders may be processed now.
  int allowedCount(int requested);
}

/// No cap (until Step 9).
final class UnlimitedUnsubscribeQuota implements UnsubscribeQuota {
  /// Creates an [UnlimitedUnsubscribeQuota].
  const UnlimitedUnsubscribeQuota();

  @override
  int allowedCount(int requested) => requested;
}

/// One sender in an [UnsubscribeSession].
final class UnsubscribeTask {
  UnsubscribeTask._(this.sender);

  /// The sender.
  final SenderAnalysis sender;

  /// Current state (Pending until an outcome is known).
  UnsubscribeRecord record =
      const UnsubscribeRecord(status: UnsubscribeStatus.pending);

  /// Action chosen from fresh headers, once fetched.
  UnsubscribeAction? action;

  /// Whether the free-tier cap held this sender back.
  bool deferredByQuota = false;

  /// Whether work is in progress for this sender.
  bool busy = false;

  // Full target, in memory for this action only. Never stored or shown.
  Uri? _target;

  /// Host of the target (the only part that may be shown).
  String? get host {
    final target = _target;
    if (target == null) {
      return sender.unsubscribeInfo.targetHost;
    }
    return action == UnsubscribeAction.openEmail
        ? unsubscribeMailtoDomain(target)
        : target.host.toLowerCase();
  }

  /// Waiting for the user to open the link or email.
  bool get readyToOpen =>
      _target != null &&
      record.status == UnsubscribeStatus.pending &&
      (action == UnsubscribeAction.openLink ||
          action == UnsubscribeAction.openEmail);
}

/// Runs one unsubscribe batch for the selected senders.
///
/// Fresh headers are fetched per sender at execution time; full unsubscribe
/// targets live only on the tasks, in memory, and are cleared when the action
/// finishes or the session is disposed. Every status change is passed to
/// [onRecords] to be stored (no URLs).
final class UnsubscribeSession extends ChangeNotifier {
  /// Creates an [UnsubscribeSession].
  UnsubscribeSession({
    required List<SenderAnalysis> senders,
    required FreshUnsubscribeSource source,
    required Future<void> Function(Map<String, UnsubscribeRecord> records)
        onRecords,
    OneClickUnsubscribeClient? oneClickClient,
    LinkOpener linkOpener = const UrlLauncherLinkOpener(),
    MailtoOpener mailtoOpener = const UrlLauncherMailtoOpener(),
    UnsubscribeQuota quota = const UnlimitedUnsubscribeQuota(),
    this.concurrency = 2,
    this.spacing = const Duration(milliseconds: 400),
    DateTime Function()? now,
  })  : tasks = List<UnsubscribeTask>.unmodifiable(
          senders.map(UnsubscribeTask._),
        ),
        _source = source,
        _onRecords = onRecords,
        _oneClick = oneClickClient ?? OneClickUnsubscribeClient(),
        _linkOpener = linkOpener,
        _mailtoOpener = mailtoOpener,
        _quota = quota,
        _now = now ?? DateTime.now;

  /// One task per selected sender, in selection order.
  final List<UnsubscribeTask> tasks;

  /// Senders processed at the same time.
  final int concurrency;

  /// Pause after each sender, per worker.
  final Duration spacing;

  final FreshUnsubscribeSource _source;
  final Future<void> Function(Map<String, UnsubscribeRecord>) _onRecords;
  final OneClickUnsubscribeClient _oneClick;
  final LinkOpener _linkOpener;
  final MailtoOpener _mailtoOpener;
  final UnsubscribeQuota _quota;
  final DateTime Function() _now;

  bool _running = false;
  bool _disposed = false;

  /// Whether the batch is still running.
  bool get running => _running;

  /// Tasks with the given [status].
  int countWhere(UnsubscribeStatus status) =>
      tasks.where((t) => t.record.status == status).length;

  /// Runs the batch: marks everyone Pending, then fetches fresh headers and
  /// sends one-click requests with limited concurrency. Link and email
  /// senders become ready to open; the user opens them one at a time.
  Future<void> run() async {
    if (_running) {
      return;
    }
    _running = true;
    final allowed = _quota.allowedCount(tasks.length).clamp(0, tasks.length);
    for (final task in tasks.skip(allowed)) {
      task.deferredByQuota = true;
    }
    _notify();
    await _onRecords(<String, UnsubscribeRecord>{
      for (final task in tasks.take(allowed))
        task.sender.senderKey: task.record,
    });

    await _pool(tasks.take(allowed).toList(), _process);
    _running = false;
    _notify();
  }

  /// Tries one sender again.
  Future<void> retry(UnsubscribeTask task) async {
    if (task.busy) {
      return;
    }
    task
      ..record = const UnsubscribeRecord(status: UnsubscribeStatus.pending)
      ..action = null
      .._target = null;
    _notify();
    await _process(task);
  }

  /// Opens the link or email of a ready task. Returns whether it opened.
  Future<bool> open(UnsubscribeTask task) async {
    final target = task._target;
    if (!task.readyToOpen || target == null) {
      return false;
    }
    task.busy = true;
    _notify();
    final isEmail = task.action == UnsubscribeAction.openEmail;
    final opened = isEmail
        ? await _mailtoOpener.openMailto(target)
        : await _linkOpener.openInAppBrowser(target);
    task.busy = false;
    await _finish(
      task,
      opened
          ? UnsubscribeRecord(
              status: UnsubscribeStatus.openedLink,
              requestedAt: _now().toUtc(),
              method:
                  isEmail ? UnsubscribeMethod.mailto : UnsubscribeMethod.https,
            )
          : const UnsubscribeRecord(
              status: UnsubscribeStatus.needsAttention,
              reason: UnsubscribeAttentionReason.couldNotOpen,
            ),
    );
    return opened;
  }

  Future<void> _process(UnsubscribeTask task) async {
    task.busy = true;
    _notify();
    try {
      ParsedUnsubscribe? fresh;
      try {
        fresh = await _source.fetch(task.sender);
      } on Object {
        await _attention(task, UnsubscribeAttentionReason.headersUnavailable);
        return;
      }
      if (fresh == null) {
        await _attention(task, UnsubscribeAttentionReason.noUnsubscribeOption);
        return;
      }

      final choice = chooseUnsubscribeAction(fresh);
      task
        ..action = choice.action
        .._target = choice.target;
      switch (choice.action) {
        case UnsubscribeAction.unavailable:
          await _attention(
            task,
            UnsubscribeAttentionReason.noUnsubscribeOption,
          );
        case UnsubscribeAction.openLink:
        case UnsubscribeAction.openEmail:
          _notify(); // Ready for the user to open.
        case UnsubscribeAction.oneClick:
          final outcome = await _oneClick.send(choice.target!);
          await _finish(task, _recordFor(outcome));
      }
    } finally {
      task.busy = false;
      _notify();
    }
  }

  UnsubscribeRecord _recordFor(OneClickOutcome outcome) {
    UnsubscribeRecord attention(UnsubscribeAttentionReason reason) =>
        UnsubscribeRecord(
          status: UnsubscribeStatus.needsAttention,
          method: UnsubscribeMethod.oneClick,
          reason: reason,
          httpStatus: outcome.httpStatus,
        );
    return switch (outcome.result) {
      // 2xx means requested, not done.
      OneClickResult.accepted => UnsubscribeRecord(
          status: UnsubscribeStatus.requested,
          requestedAt: _now().toUtc(),
          method: UnsubscribeMethod.oneClick,
        ),
      OneClickResult.rejected =>
        attention(UnsubscribeAttentionReason.serverRejected),
      OneClickResult.noResponse =>
        attention(UnsubscribeAttentionReason.noResponse),
      OneClickResult.tooManyRedirects =>
        attention(UnsubscribeAttentionReason.tooManyRedirects),
      OneClickResult.insecureTarget =>
        attention(UnsubscribeAttentionReason.insecureTarget),
    };
  }

  Future<void> _attention(
    UnsubscribeTask task,
    UnsubscribeAttentionReason reason,
  ) =>
      _finish(
        task,
        UnsubscribeRecord(
          status: UnsubscribeStatus.needsAttention,
          reason: reason,
        ),
      );

  Future<void> _finish(UnsubscribeTask task, UnsubscribeRecord record) async {
    task
      ..record = record
      .._target = null; // The full target is no longer needed.
    _notify();
    await _onRecords(<String, UnsubscribeRecord>{
      task.sender.senderKey: record,
    });
  }

  Future<void> _pool(
    List<UnsubscribeTask> items,
    Future<void> Function(UnsubscribeTask) work,
  ) async {
    var next = 0;
    Future<void> worker() async {
      while (!_disposed) {
        final index = next++;
        if (index >= items.length) {
          return;
        }
        await work(items[index]);
        if (next < items.length) {
          await Future<void>.delayed(spacing);
        }
      }
    }

    await Future.wait(<Future<void>>[
      for (var i = 0; i < math.min(concurrency, items.length); i++) worker(),
    ]);
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final task in tasks) {
      task._target = null;
    }
    super.dispose();
  }
}
