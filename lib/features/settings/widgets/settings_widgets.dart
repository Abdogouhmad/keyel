import 'package:flutter/material.dart';

import 'package:keyel/data/vault_session_provider.dart';
import 'package:keyel/ui/keyel.dart';
import 'package:keyel/ui/l10n/l10n.dart';

/// Displays the current vault status and storage location.
class VaultProfileCard extends StatelessWidget {
  /// Creates a vault profile card.
  const new({required this.status, this.vaultPath, super.key});

  /// Current vault lifecycle (the only session field this card renders).
  final VaultStatus status;

  /// Resolved vault file path, if known.
  final String? vaultPath;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = l10nOf(context);

    final statusName = status.toString();
    final unlocked = statusName.contains('unlocked');
    final locked = statusName.contains('locked');

    final (label, icon, color, foreground) = unlocked
        ? (
            l10n.prefVaultUnlockedBadge,
            Icons.lock_open_rounded,
            scheme.primaryContainer,
            scheme.onPrimaryContainer,
          )
        : locked
        ? (
            l10n.prefVaultLockedBadge,
            Icons.lock_rounded,
            scheme.surfaceContainerHigh,
            scheme.primary,
          )
        : (
            l10n.prefNoVaultBadge,
            Icons.help_outline_rounded,
            scheme.errorContainer,
            scheme.onErrorContainer,
          );

    return KeyelSectionCard(
      showBorder: true,
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: scheme.primaryFixed,
              borderRadius: BorderRadius.circular(KeyelRadii.field),
            ),
            child: Icon(
              Icons.key_rounded,
              size: 26,
              color: scheme.onPrimaryFixed,
            ),
          ),
          const SizedBox(width: KeyelSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.prefLocalEncryptedVault,
                  style: textTheme.titleMedium?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  vaultPath ?? l10n.prefStorageNotInitialized,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontFamily: KeyelTheme.monoFamily,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: KeyelSpacing.sm),
          KeyelBadge(
            label: label,
            icon: icon,
            background: color,
            foreground: foreground,
          ),
        ],
      ),
    );
  }
}

/// Groups related settings rows into a single card.
class SettingsCard extends StatelessWidget {
  /// Creates a settings card.
  const new({required this.children, super.key});

  /// Rows displayed in the card.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(KeyelRadii.card),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: 72,
                  end: KeyelSpacing.md,
                ),
                child: KeyelRule(
                  color: scheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Carries the live settings search query down to rows and sections.
///
/// Sections read it to hide themselves when none of their rows match, and rows
/// read it to drop out of their card. An absent scope means "no filtering",
/// which keeps direct widget tests working without ceremony.
class SettingsSearchScope extends InheritedWidget {
  /// Creates a search scope around [child].
  const new({required this.query, required super.child, super.key});

  /// Current search text, already trimmed by the field.
  final String query;

  /// Reads the query from the nearest scope, or `''` when there is none.
  static String queryOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<SettingsSearchScope>()
          ?.query ??
      '';

  @override
  bool updateShouldNotify(SettingsSearchScope oldWidget) =>
      oldWidget.query != query;
}

/// A labelled settings section that disappears when a search filters out
/// every row it contains.
class SettingsSectionShell extends StatelessWidget {
  /// Creates a settings section.
  const new({
    required this.label,
    required this.icon,
    required this.children,
    this.bottomSpacing = 0,
    super.key,
  });

  /// Section heading.
  final String label;

  /// Heading glyph.
  final IconData icon;

  /// Rows shown in the section.
  final List<Widget> children;

  /// Space added below the card when at least one row is visible.
  final double bottomSpacing;

  /// Filters [children] against a lowercased [query].
  static List<Widget> filterChildren(
    String query,
    String label,
    List<Widget> children,
  ) {
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty || label.toLowerCase().contains(trimmed)) {
      return children;
    }
    return [
      for (final child in children)
        if (child is! SettingsRow || child.matches(trimmed)) child,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final query = SettingsSearchScope.queryOf(context);
    final visible = filterChildren(query, label, children);
    if (visible.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.only(bottom: bottomSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KeyelSectionLabel(label: label, icon: icon),
          const SizedBox(height: KeyelSpacing.sm),
          SettingsCard(children: visible),
        ],
      ),
    );
  }
}

/// Individual settings row with an optional trailing widget or action.
class SettingsRow extends StatelessWidget {
  /// Creates a settings row.
  const new({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
    this.destructive = false,
    super.key,
  });

  /// Leading icon.
  final IconData icon;

  /// Primary label.
  final String title;

  /// Secondary description.
  final String subtitle;

  /// Optional trailing widget.
  final Widget? trailing;

  /// Tap handler.
  final VoidCallback? onTap;

  /// Highlights the row in the theme's error tone for irreversible actions.
  final bool destructive;

  /// Whether this row should stay visible for the given lowercase [query].
  bool matches(String query) =>
      title.toLowerCase().contains(query) ||
      subtitle.toLowerCase().contains(query);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final iconBg = destructive
        ? scheme.errorContainer
        : scheme.surfaceContainerHigh;
    final iconFg = destructive ? scheme.onErrorContainer : scheme.primary;
    final titleColor = destructive ? scheme.error : scheme.onSurface;

    final row = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: KeyelSpacing.md,
        vertical: 14,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(KeyelRadii.field),
            ),
            child: Icon(icon, size: 20, color: iconFg),
          ),
          const SizedBox(width: KeyelSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.bodyLarge?.copyWith(
                    color: titleColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: KeyelSpacing.sm),
            trailing!,
          ] else if (onTap != null) ...[
            const SizedBox(width: KeyelSpacing.sm),
            Icon(
              context.forwardChevron,
              color: destructive ? scheme.error : scheme.onSurfaceVariant,
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return row;

    return InkWell(onTap: onTap, child: row);
  }
}
