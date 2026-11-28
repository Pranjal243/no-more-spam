import 'package:material_ui/material_ui.dart';

import '../../core/app_config.dart';
import '../../l10n/app_localizations.dart';
import '../../onboarding/provider_domain_matcher.dart';
import '../../onboarding/provider_guides.dart';
import '../onboarding/guide_icon_mapper.dart';

/// Provider chooser screen with domain auto-detection and privacy sheet.
class ProviderTilesScreen extends StatefulWidget {
  /// Creates a [ProviderTilesScreen].
  const ProviderTilesScreen({
    required this.catalog,
    required this.onStartGuide,
    this.initialSelectedProviderId,
    this.initialEmail = '',
    super.key,
  });

  /// Loaded and schema-validated provider guide catalog.
  final ProviderGuideCatalog catalog;

  /// Invoked when the user starts the guided setup for the chosen provider.
  final void Function(ProviderGuide guide, String email) onStartGuide;

  /// Optional initially selected provider ID.
  final String? initialSelectedProviderId;

  /// Optional initial email text.
  final String initialEmail;

  @override
  State<ProviderTilesScreen> createState() => _ProviderTilesScreenState();
}

class _ProviderTilesScreenState extends State<ProviderTilesScreen> {
  late final TextEditingController _emailController;
  String? _selectedProviderId;
  String? _autoDetectedProviderId;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
    _selectedProviderId = widget.initialSelectedProviderId;
    if (widget.initialEmail.isNotEmpty) {
      final matched = ProviderDomainMatcher.matchProviderId(
        widget.initialEmail,
        catalog: widget.catalog,
      );
      _autoDetectedProviderId = matched;
      _selectedProviderId ??= matched;
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _onEmailChanged(String value) {
    final matchedId = ProviderDomainMatcher.matchProviderId(
      value,
      catalog: widget.catalog,
    );
    setState(() {
      _autoDetectedProviderId = matchedId;
      if (matchedId != null && widget.catalog.byId(matchedId) != null) {
        _selectedProviderId = matchedId;
      }
    });
  }

  Future<void> _showWhySheet() {
    final l10n = AppLocalizations.of(context);
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  l10n.connectPrivacySheetTitle,
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.connectPrivacySheetBody1(AppConfig.appName),
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.connectPrivacySheetBody2(AppConfig.appName),
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.connectPrivacySheetBody3,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  key: const Key('why_sheet_close_button'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: Text(l10n.connectPrivacySheetClose),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final selectedGuide = _selectedProviderId == null
        ? null
        : widget.catalog.byId(_selectedProviderId!);
    final matchedGuide = _autoDetectedProviderId == null
        ? null
        : widget.catalog.byId(_autoDetectedProviderId!);
    final trimmedEmail = _emailController.text.trim();
    final hasEmail = trimmedEmail.isNotEmpty;
    final emailFormatValid =
        !hasEmail || ProviderDomainMatcher.isValidEmailFormat(trimmedEmail);
    final String? emailErrorText;
    if (!emailFormatValid) {
      emailErrorText = l10n.wizardInputEmailInvalid;
    } else {
      emailErrorText = null;
    }
    final showDomainMismatchHint = hasEmail &&
        emailFormatValid &&
        selectedGuide != null &&
        !ProviderDomainMatcher.matchesGuideDomains(
          trimmedEmail,
          selectedGuide,
        );
    final String? matchedHelper;
    if (!showDomainMismatchHint && emailFormatValid && matchedGuide != null) {
      matchedHelper = l10n.connectMatchedProviderHint(
        matchedGuide.displayName,
      );
    } else {
      matchedHelper = null;
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    Icons.lock_outline,
                    color: colors.primary,
                    semanticLabel: l10n.privacyBadgeLabel,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.privacyBadgeLabel,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                l10n.connectPlaceholderTitle,
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                l10n.connectPlaceholderBody,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('provider_email_field'),
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                autofillHints: const <String>[AutofillHints.email],
                textInputAction: TextInputAction.done,
                onChanged: _onEmailChanged,
                decoration: InputDecoration(
                  labelText: l10n.connectEmailLabel,
                  hintText: l10n.connectEmailHint,
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.email_outlined),
                  errorText: emailErrorText,
                  errorMaxLines: 2,
                  helperText: matchedHelper,
                ),
              ),
              if (showDomainMismatchHint) ...<Widget>[
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: Container(
                    key: const Key('provider_email_domain_hint'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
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
                                selectedGuide.displayName,
                              ),
                              selectedGuide.displayName,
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
              const SizedBox(height: 16),
              for (final guide in widget.catalog.providers) ...<Widget>[
                _ProviderTileCard(
                  key: Key('provider_tile_${guide.id}'),
                  guide: guide,
                  selected: _selectedProviderId == guide.id,
                  onTap: () {
                    setState(() {
                      _selectedProviderId = guide.id;
                    });
                  },
                ),
                const SizedBox(height: 10),
              ],
              _DisabledComingSoonTile(
                title: l10n.connectMoreComingSoonTitle,
                subtitle: l10n.connectMoreComingSoonSubtitle,
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('why_need_this_button'),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: _showWhySheet,
                  icon: const Icon(Icons.info_outline),
                  label: Text(l10n.connectWhyNeedThisLabel),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('start_setup_button'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: selectedGuide == null
                    ? null
                    : () => widget.onStartGuide(
                          selectedGuide,
                          _emailController.text.trim(),
                        ),
                child: Text(l10n.connectStartSetupButton),
              ),
              if (selectedGuide == null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  l10n.connectSelectProviderPrompt,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ProviderTileCard extends StatelessWidget {
  const _ProviderTileCard({
    required this.guide,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final ProviderGuide guide;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final containerColor =
        selected ? colors.primaryContainer : colors.surfaceContainerLow;
    final foregroundColor =
        selected ? colors.onPrimaryContainer : colors.onSurface;
    final borderColor = selected ? colors.primary : colors.outlineVariant;

    return Semantics(
      button: true,
      selected: selected,
      enabled: true,
      label: guide.displayName,
      child: Material(
        color: containerColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderColor, width: selected ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: <Widget>[
                  Icon(
                    guideIconForName(guide.icon),
                    size: 28,
                    color: foregroundColor,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          guide.displayName,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: foregroundColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          guide.imapPreset.host,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: selected
                                ? foregroundColor
                                : colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    Icon(Icons.check_circle, color: colors.primary)
                  else
                    Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DisabledComingSoonTile extends StatelessWidget {
  const _DisabledComingSoonTile({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = colors.onSurface.withValues(alpha: 0.45);

    return Semantics(
      key: const Key('provider_tile_coming_soon'),
      container: true,
      button: true,
      enabled: false,
      excludeSemantics: true,
      label: '$title. $subtitle',
      child: Material(
        color: colors.surfaceContainerLow.withValues(alpha: 0.6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: <Widget>[
                Icon(Icons.more_horiz, size: 28, color: muted),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
