import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../onboarding/link_opener.dart';
import '../../onboarding/mailbox_connection_tester.dart';
import '../../onboarding/provider_domain_matcher.dart';
import '../../onboarding/provider_guides.dart';
import '../../onboarding/wizard_progress_store.dart';
import '../../providers/imap/imap_config.dart';
import '../onboarding/guide_icon_mapper.dart';
import '../onboarding/imap_error_mapper.dart';

/// Step-by-step guided onboarding wizard displaying one [GuideStep] per screen.
class GuideWizardScreen extends StatefulWidget {
  /// Creates a [GuideWizardScreen] for [guide] starting at [initialStepIndex].
  const GuideWizardScreen({
    required this.guide,
    required this.progressStore,
    required this.linkOpener,
    required this.connectionTester,
    required this.onExitToProviders,
    this.initialStepIndex = 0,
    this.initialEmail = '',
    this.onEmailChanged,
    this.onConnected,
    this.onContinueToReview,
    super.key,
  });

  /// Active provider guide being walked through.
  final ProviderGuide guide;

  /// Non-sensitive store persisting only `(guideId, stepIndex)`.
  final WizardProgressStore progressStore;

  /// In-app browser opener for `openUrl` steps.
  final LinkOpener linkOpener;

  /// Connection verifier and secure credential writer for the final step.
  final MailboxConnectionTester connectionTester;

  /// Invoked when the user taps Back from the first step.
  final VoidCallback onExitToProviders;

  /// Restored zero-based step index.
  final int initialStepIndex;

  /// Optional session email prefilled from [ProviderTilesScreen].
  final String initialEmail;

  /// Notified whenever the user edits the email on the final step.
  final ValueChanged<String>? onEmailChanged;

  /// Notified once [connectionTester.testAndSave] succeeds.
  final ValueChanged<ProviderGuide>? onConnected;

  /// Optional shortcut button on success to open the Review tab.
  final VoidCallback? onContinueToReview;

  @override
  State<GuideWizardScreen> createState() => _GuideWizardScreenState();
}

class _GuideWizardScreenState extends State<GuideWizardScreen> {
  late int _stepIndex;
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  late final FocusNode _emailFocusNode;

  late bool _editingEmail;
  bool _obscurePassword = true;
  bool _testing = false;
  bool _connected = false;
  bool _showClearClipboardOffer = false;
  bool _clipboardCleared = false;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    final maxIndex = widget.guide.steps.length - 1;
    _stepIndex = widget.initialStepIndex.clamp(0, maxIndex);
    _emailController = TextEditingController(text: widget.initialEmail);
    _passwordController = TextEditingController();
    _emailFocusNode = FocusNode();
    _editingEmail = widget.initialEmail.trim().isEmpty;
    unawaited(_persistStep());
  }

  @override
  void didUpdateWidget(covariant GuideWizardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.guide.id != widget.guide.id) {
      final maxIndex = widget.guide.steps.length - 1;
      _stepIndex = widget.initialStepIndex.clamp(0, maxIndex);
      _editingEmail = _emailController.text.trim().isEmpty;
      _statusMessage = null;
      _connected = false;
      _showClearClipboardOffer = false;
      _clipboardCleared = false;
      unawaited(_persistStep());
    }
  }

  @override
  void dispose() {
    _emailFocusNode.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _startEditingEmail() {
    setState(() {
      _editingEmail = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editingEmail) {
        _emailFocusNode.requestFocus();
      }
    });
  }

  Future<void> _persistStep() {
    return widget.progressStore.save(
      WizardProgress(guideId: widget.guide.id, stepIndex: _stepIndex),
    );
  }

  Future<void> _goNext() async {
    if (_stepIndex >= widget.guide.steps.length - 1) {
      return;
    }
    setState(() {
      _stepIndex += 1;
      _statusMessage = null;
      _statusIsError = false;
    });
    await _persistStep();
  }

  Future<void> _goBack() async {
    if (_stepIndex > 0) {
      setState(() {
        _stepIndex -= 1;
        _statusMessage = null;
        _statusIsError = false;
      });
      await _persistStep();
      return;
    }
    await widget.progressStore.clear();
    if (mounted) {
      widget.onExitToProviders();
    }
  }

  Future<void> _openStepUrl(Uri url) async {
    final l10n = AppLocalizations.of(context);
    final launched = await widget.linkOpener.openInAppBrowser(url);
    if (!mounted || launched) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.wizardOpenBrowserFailed)),
    );
  }

  Future<void> _pasteFromClipboard() async {
    final l10n = AppLocalizations.of(context);
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) {
      return;
    }
    final raw = data?.text ?? '';
    final normalized = ImapConfig.normalizeAppPassword(raw);
    if (normalized.isEmpty) {
      setState(() {
        _statusMessage = l10n.wizardPasteEmptyNotice;
        _statusIsError = true;
      });
      return;
    }
    setState(() {
      _passwordController.value = TextEditingValue(
        text: normalized,
        selection: TextSelection.collapsed(offset: normalized.length),
      );
      _showClearClipboardOffer = true;
      _clipboardCleared = false;
      _statusMessage = null;
      _statusIsError = false;
    });
  }

  Future<void> _clearClipboard() async {
    final l10n = AppLocalizations.of(context);
    await Clipboard.setData(const ClipboardData(text: ''));
    if (!mounted) {
      return;
    }
    setState(() {
      _showClearClipboardOffer = false;
      _clipboardCleared = true;
      _statusMessage = l10n.wizardClipboardCleared;
      _statusIsError = false;
    });
  }

  Future<void> _testConnection() async {
    final l10n = AppLocalizations.of(context);
    final email = _emailController.text.trim();
    final password = ImapConfig.normalizeAppPassword(_passwordController.text);

    if (email.isEmpty) {
      setState(() {
        _editingEmail = true;
        _statusMessage = l10n.wizardInputEmailRequired;
        _statusIsError = true;
        _connected = false;
      });
      return;
    }
    if (!ProviderDomainMatcher.isValidEmailFormat(email)) {
      setState(() {
        _editingEmail = true;
        _statusMessage = l10n.wizardInputEmailInvalid;
        _statusIsError = true;
        _connected = false;
      });
      return;
    }
    if (password.isEmpty) {
      setState(() {
        _statusMessage = l10n.wizardInputPasswordRequired;
        _statusIsError = true;
        _connected = false;
      });
      return;
    }

    setState(() {
      _testing = true;
      _statusMessage = null;
      _statusIsError = false;
    });

    try {
      await widget.connectionTester.testAndSave(
        guide: widget.guide,
        email: email,
        appPassword: password,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _testing = false;
        _connected = true;
        _statusMessage = null;
        _statusIsError = false;
      });
      widget.onConnected?.call(widget.guide);
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _testing = false;
        _connected = false;
        _statusMessage = ImapErrorMapper.messageFor(
          error: error,
          guide: widget.guide,
          l10n: l10n,
        );
        _statusIsError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final steps = widget.guide.steps;
    final step = steps[_stepIndex];
    final total = steps.length;
    final stepLabel = l10n.wizardStepCounter(_stepIndex + 1, total);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 20, 8),
              child: Row(
                children: <Widget>[
                  TextButton.icon(
                    key: const Key('wizard_back_button'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: _testing ? null : _goBack,
                    icon: const Icon(Icons.arrow_back),
                    label: Text(l10n.wizardBackLabel),
                  ),
                  const Spacer(),
                  Semantics(
                    header: true,
                    label: '${widget.guide.displayName}, $stepLabel',
                    child: Text(
                      stepLabel,
                      key: const Key('wizard_step_counter'),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Semantics(
                label: stepLabel,
                child: LinearProgressIndicator(
                  value: (_stepIndex + 1) / total,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          guideIconForName(step.icon),
                          size: 28,
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      widget.guide.displayName,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(step.title, style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 10),
                    Text(step.body, style: theme.textTheme.bodyLarge),
                    const SizedBox(height: 20),
                    _buildStepBody(step, l10n, theme),
                  ],
                ),
              ),
            ),
            if (step.type != GuideStepType.input)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: FilledButton(
                    key: const Key('wizard_done_next_button'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: _goNext,
                    child: Text(step.actionLabel),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepBody(
    GuideStep step,
    AppLocalizations l10n,
    ThemeData theme,
  ) {
    final colors = theme.colorScheme;
    switch (step.type) {
      case GuideStepType.info:
        return const SizedBox.shrink();
      case GuideStepType.openUrl:
        final url = step.url;
        if (url == null) {
          return const SizedBox.shrink();
        }
        return FilledButton.tonalIcon(
          key: const Key('wizard_open_url_button'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: () => _openStepUrl(url),
          icon: const Icon(Icons.open_in_browser),
          label: Text(step.urlLabel ?? step.actionLabel),
        );
      case GuideStepType.troubleshoot:
        final items = step.troubleshootItems.isNotEmpty
            ? step.troubleshootItems
            : widget.guide.troubleshooting;
        return Column(
          children: <Widget>[
            for (var i = 0; i < items.length; i++) ...<Widget>[
              Card(
                elevation: 0,
                color: colors.surfaceContainerLow,
                child: ExpansionTile(
                  key: Key('wizard_troubleshoot_item_$i'),
                  title: Text(items[i].question),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: <Widget>[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        items[i].answer,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
        );
      case GuideStepType.input:
        return _buildInputStep(step, l10n, theme);
    }
  }

  Widget _buildInputStep(
    GuideStep step,
    AppLocalizations l10n,
    ThemeData theme,
  ) {
    final colors = theme.colorScheme;
    final trimmedEmail = _emailController.text.trim();
    final hasEmail = trimmedEmail.isNotEmpty;
    final emailFormatValid =
        !hasEmail || ProviderDomainMatcher.isValidEmailFormat(trimmedEmail);
    final showDomainMismatchHint = hasEmail &&
        emailFormatValid &&
        !ProviderDomainMatcher.matchesGuideDomains(trimmedEmail, widget.guide);
    final String? emailErrorText;
    if (!emailFormatValid) {
      emailErrorText = l10n.wizardInputEmailInvalid;
    } else {
      emailErrorText = null;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (!_editingEmail && hasEmail) ...<Widget>[
          Semantics(
            container: true,
            label: l10n.wizardSigningInAs(trimmedEmail),
            child: Container(
              key: const Key('wizard_signing_in_as_row'),
              padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.outlineVariant),
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.email_outlined,
                    size: 20,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.wizardSigningInAs(trimmedEmail),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const Key('wizard_edit_email_button'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: _testing ? null : _startEditingEmail,
                    child: Text(l10n.wizardEditEmailLabel),
                  ),
                ],
              ),
            ),
          ),
          if (!emailFormatValid) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              l10n.wizardInputEmailInvalid,
              style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
            ),
          ],
        ] else
          TextField(
            key: const Key('wizard_input_email_field'),
            controller: _emailController,
            focusNode: _emailFocusNode,
            enabled: !_testing,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            autofillHints: const <String>[AutofillHints.email],
            onChanged: (value) {
              setState(() {
                if (_statusIsError) {
                  _statusMessage = null;
                  _statusIsError = false;
                }
              });
              widget.onEmailChanged?.call(value.trim());
            },
            decoration: InputDecoration(
              labelText: l10n.wizardInputEmailLabel,
              hintText: l10n.wizardInputEmailHint,
              border: const OutlineInputBorder(),
              prefixIcon: const Icon(Icons.email_outlined),
              errorText: emailErrorText,
              errorMaxLines: 2,
            ),
          ),
        if (showDomainMismatchHint) ...<Widget>[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Container(
              key: const Key('wizard_email_domain_hint'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: colors.secondaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.info_outline,
                    size: 18,
                    color: colors.onSecondaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.wizardEmailDomainMismatchHint(
                        ProviderDomainMatcher.indefiniteArticleFor(
                          widget.guide.displayName,
                        ),
                        widget.guide.displayName,
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        TextField(
          key: const Key('wizard_input_password_field'),
          controller: _passwordController,
          enabled: !_testing,
          obscureText: _obscurePassword,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: l10n.wizardInputPasswordLabel,
            hintText:
                widget.guide.appPasswordExample ?? l10n.wizardInputPasswordHint,
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.vpn_key_outlined),
            suffixIcon: IconButton(
              key: const Key('wizard_toggle_password_visibility'),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              tooltip: _obscurePassword
                  ? l10n.wizardShowPasswordLabel
                  : l10n.wizardHidePasswordLabel,
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              onPressed: () {
                setState(() {
                  _obscurePassword = !_obscurePassword;
                });
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const Key('wizard_paste_button'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: _testing ? null : _pasteFromClipboard,
            icon: const Icon(Icons.content_paste),
            label: Text(l10n.wizardPasteLabel),
          ),
        ),
        if (_showClearClipboardOffer) ...<Widget>[
          const SizedBox(height: 12),
          Card(
            key: const Key('wizard_clear_clipboard_banner'),
            elevation: 0,
            color: colors.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      l10n.wizardClearClipboardPrompt,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    key: const Key('wizard_clear_clipboard_button'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: _clearClipboard,
                    child: Text(l10n.wizardClearClipboardButton),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (_clipboardCleared &&
            _statusMessage != null &&
            !_statusIsError) ...<Widget>[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              _statusMessage!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.primary,
              ),
            ),
          ),
        ],
        if (_statusMessage != null && _statusIsError) ...<Widget>[
          const SizedBox(height: 16),
          Semantics(
            liveRegion: true,
            child: Container(
              key: const Key('wizard_error_banner'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(Icons.error_outline, color: colors.onErrorContainer),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _statusMessage!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onErrorContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (_connected) ...<Widget>[
          const SizedBox(height: 16),
          Semantics(
            liveRegion: true,
            child: Container(
              key: const Key('wizard_success_banner'),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.check_circle,
                        color: colors.onPrimaryContainer,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.wizardSuccessTitle(widget.guide.displayName),
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.wizardSuccessBody,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                  if (widget.onContinueToReview != null) ...<Widget>[
                    const SizedBox(height: 12),
                    FilledButton(
                      key: const Key('wizard_go_to_review_button'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: widget.onContinueToReview,
                      child: Text(l10n.wizardGoToReviewLabel),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        FilledButton.icon(
          key: const Key('wizard_test_connection_button'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: _testing ? null : _testConnection,
          icon: _testing
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.onPrimary,
                  ),
                )
              : const Icon(Icons.verified_outlined),
          label: Text(
            _testing ? l10n.wizardTestingConnectionLabel : step.actionLabel,
          ),
        ),
      ],
    );
  }
}
