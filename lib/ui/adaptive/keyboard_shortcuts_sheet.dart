import 'package:flutter/material.dart';

import 'package:keyel/ui/keyel.dart';
import 'package:keyel/ui/l10n/l10n.dart';

/// Shows a keyboard shortcuts cheatsheet.
Future<void> showKeyboardShortcutsSheet(BuildContext context) {
  return showKeyelAdaptiveSheet<void>(
    context: context,
    builder: (_) => const KeyboardShortcutsSheet(),
  );
}

/// Shows the cheatsheet in the form that fits the target platform.
///
/// Desktop gets a centered dialog; phones get an edge-anchored sheet. Every
/// entry point (home button, palette, help and the `?`/`F1` shortcut) uses this
/// helper so the same action always opens the same surface.
Future<void> showKeyboardShortcutsAdaptive(BuildContext context) {
  return isDesktopTarget(context)
      ? showKeyboardShortcutsDialog(context)
      : showKeyboardShortcutsSheet(context);
}

/// Shows the keyboard shortcuts cheatsheet as a centered desktop dialog.
///
/// Centering keeps the reference beside the pointer-driven desktop chrome
/// instead of anchoring it to a screen edge.
Future<void> showKeyboardShortcutsDialog(BuildContext context) {
  final direction = Directionality.of(context);
  final barrierLabel = l10nOf(context).keyboardShortcutsTitle;

  return showDialog<void>(
    context: context,
    barrierLabel: barrierLabel,
    builder: (dialogContext) => Directionality(
      textDirection: direction,
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(
          horizontal: KeyelSpacing.lg,
          vertical: KeyelSpacing.xl,
        ),
        constraints: const BoxConstraints(maxWidth: 560),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.82,
          ),
          child: const KeyboardShortcutsSheet(),
        ),
      ),
    ),
  );
}

/// A compact, desktop-friendly keyboard shortcuts reference.
class KeyboardShortcutsSheet extends StatelessWidget {
  /// Creates the cheatsheet.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isApple =
        Theme.of(context).platform == TargetPlatform.macOS ||
        Theme.of(context).platform == TargetPlatform.iOS;
    final mod = isApple ? '⌘' : 'Ctrl';

    final sections = <_ShortcutSection>[
      _ShortcutSection(
        title: l10n.navVault,
        items: [
          _ShortcutItem('$mod+K', l10n.quickActionsTooltip),
          _ShortcutItem('$mod+F', l10n.vaultSearchHint),
          _ShortcutItem('$mod+N', l10n.vaultNewItem),
          _ShortcutItem('$mod+L', l10n.actionLockVault),
          _ShortcutItem('$mod+1', l10n.navVault),
          _ShortcutItem('$mod+2', l10n.navGenerator),
          _ShortcutItem('$mod+3', l10n.navSecurity),
          _ShortcutItem('$mod+4', l10n.navSettings),
        ],
      ),
      _ShortcutSection(
        title: l10n.settingsTitle,
        items: [
          _ShortcutItem('$mod+,', l10n.navSettings),
          _ShortcutItem('$mod+/', l10n.keyboardShortcutsTitle),
          _ShortcutItem('F1', l10n.keyboardShortcutsTitle),
          _ShortcutItem('Esc', l10n.actionClose),
        ],
      ),
    ];

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                KeyelSpacing.lg,
                KeyelSpacing.md,
                KeyelSpacing.lg,
                KeyelSpacing.sm,
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(KeyelRadii.field),
                    ),
                    child: Icon(
                      Icons.keyboard_rounded,
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                  const SizedBox(width: KeyelSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.keyboardShortcutsTitle,
                          style: textTheme.titleLarge?.copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          l10n.keyboardShortcutsSubtitle,
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  KeyelIconHull(
                    icon: Icons.close_rounded,
                    tooltip: l10n.actionClose,
                    size: 40,
                    iconSize: 20,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  KeyelSpacing.lg,
                  KeyelSpacing.xs,
                  KeyelSpacing.lg,
                  KeyelSpacing.lg,
                ),
                child: Column(
                  children: [
                    for (final section in sections) ...[
                      _SectionCard(section: section),
                      const SizedBox(height: KeyelSpacing.sm),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShortcutSection {
  const new({required this.title, required this.items});
  final String title;
  final List<_ShortcutItem> items;
}

class _ShortcutItem {
  const new(this.keys, this.action);
  final String keys;
  final String action;
}

class _SectionCard extends StatelessWidget {
  const new({required this.section});
  final _ShortcutSection section;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(KeyelSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(KeyelRadii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            section.title,
            style: textTheme.titleSmall?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: KeyelSpacing.sm),
          for (var i = 0; i < section.items.length; i++) ...[
            _ShortcutRow(item: section.items[i]),
            if (i != section.items.length - 1)
              Divider(height: 16, color: scheme.outlineVariant),
          ],
        ],
      ),
    );
  }
}

class _ShortcutRow extends StatelessWidget {
  const new({required this.item});
  final _ShortcutItem item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              item.action,
              style: textTheme.bodyMedium?.copyWith(color: scheme.onSurface),
            ),
          ),
          const SizedBox(width: KeyelSpacing.md),
          _KeyCap(label: item.keys),
        ],
      ),
    );
  }
}

class _KeyCap extends StatelessWidget {
  const new({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final parts = label.split('+');
    return Wrap(
      spacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (var i = 0; i < parts.length; i++) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Text(
              parts[i],
              style: textTheme.labelMedium?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
                fontFamily: KeyelTheme.monoFamily,
              ),
            ),
          ),
          if (i != parts.length - 1)
            Text(
              '+',
              style: textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
        ],
      ],
    );
  }
}
