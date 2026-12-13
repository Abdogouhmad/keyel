import 'package:flutter/material.dart';

import 'package:keyel/features/entry/scan/card_scan.dart';
import 'package:keyel/ui/keyel.dart';
import 'package:keyel/ui/l10n/l10n.dart';

/// What the user picked in the new-item sheet.
enum NewEntryChoice {
  /// Create a login.
  login,

  /// Create a payment card.
  card,

  /// Create a secure note.
  note,

  /// Scan a card with the camera and open a prefilled card editor.
  scanCard,

  /// Pick a card photo from the gallery and open a prefilled card editor.
  scanCardFromGallery,
}

/// Shows the modern new-item chooser and resolves with the picked action.
Future<NewEntryChoice?> showNewEntrySheet(BuildContext context) {
  return showKeyelAdaptiveSheet<NewEntryChoice>(
    context: context,
    builder: (_) => const NewEntrySheet(),
  );
}

/// Simple, modern type picker shown before opening the editor.
///
/// Offers Login, Card, and Note in a calm vertical group so each option reads
/// cleanly on phones and desktop side sheets, with optional card scanning on
/// Android.
class NewEntrySheet extends StatelessWidget {
  /// Creates the new-item chooser.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = l10nOf(context);
    final compact = WindowSizeClass.of(context) == WindowSizeClass.compact;
    final scanAvailable = CardScanService.isSupported;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          KeyelSpacing.lg,
          KeyelSpacing.sm,
          KeyelSpacing.lg,
          KeyelSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (compact) ...[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant,
                    borderRadius: BorderRadius.circular(KeyelRadii.pill),
                  ),
                ),
              ),
              const SizedBox(height: KeyelSpacing.md),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.newItemTitle,
                        style: textTheme.headlineSmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.newItemSubtitle,
                        style: textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!compact) ...[
                  const SizedBox(width: KeyelSpacing.sm),
                  KeyelIconHull(
                    icon: Icons.close_rounded,
                    tooltip: l10n.actionClose,
                    size: 40,
                    iconSize: 20,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ],
            ),
            const SizedBox(height: KeyelSpacing.lg),
            _NewItemTile(
              icon: Icons.key_rounded,
              title: l10n.entryKindLogin,
              subtitle: l10n.newItemLoginSubtitle,
              badgeBackground: scheme.primaryContainer,
              badgeForeground: scheme.onPrimaryContainer,
              onTap: () => Navigator.of(context).pop(NewEntryChoice.login),
            ),
            const SizedBox(height: KeyelSpacing.sm),
            _NewItemTile(
              icon: Icons.credit_card_rounded,
              title: l10n.entryKindCard,
              subtitle: l10n.newItemCardSubtitle,
              badgeBackground: scheme.tertiaryContainer,
              badgeForeground: scheme.onTertiaryContainer,
              onTap: () => Navigator.of(context).pop(NewEntryChoice.card),
            ),
            const SizedBox(height: KeyelSpacing.sm),
            _NewItemTile(
              icon: Icons.notes_rounded,
              title: l10n.entryKindNote,
              subtitle: l10n.newItemNoteSubtitle,
              badgeBackground: scheme.secondaryContainer,
              badgeForeground: scheme.onSecondaryContainer,
              onTap: () => Navigator.of(context).pop(NewEntryChoice.note),
            ),
            if (scanAvailable) ...[
              const SizedBox(height: KeyelSpacing.md),
              _ScanCardOption(
                onScan: () =>
                    Navigator.of(context).pop(NewEntryChoice.scanCard),
                onPickPhoto: () =>
                    Navigator.of(context)
                        .pop(NewEntryChoice.scanCardFromGallery),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NewItemTile extends StatelessWidget {
  const new({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badgeBackground,
    required this.badgeForeground,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color badgeBackground;
  final Color badgeForeground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return PressableScale(
      onTap: onTap,
      semanticLabel: title,
      borderRadius: BorderRadius.circular(KeyelRadii.card),
      child: Material(
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KeyelRadii.card),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: KeyelSpacing.md,
            vertical: KeyelSpacing.sm + 6,
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: badgeBackground,
                  borderRadius: BorderRadius.circular(KeyelRadii.field),
                ),
                child: Icon(icon, size: 22, color: badgeForeground),
              ),
              const SizedBox(width: KeyelSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: textTheme.titleMedium?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: KeyelSpacing.sm),
              Icon(
                context.forwardChevron,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScanCardOption extends StatelessWidget {
  const new({required this.onScan, required this.onPickPhoto});

  final VoidCallback onScan;
  final VoidCallback onPickPhoto;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = l10nOf(context);

    return Material(
      color: scheme.primaryContainer.withValues(alpha: 0.55),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KeyelRadii.card),
        side: BorderSide(color: scheme.primary.withValues(alpha: 0.25)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: PressableScale(
              onTap: onScan,
              semanticLabel: l10n.newItemScanCardTitle,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  KeyelSpacing.md,
                  KeyelSpacing.sm + 4,
                  KeyelSpacing.sm,
                  KeyelSpacing.sm + 4,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.document_scanner_rounded,
                        color: scheme.onPrimary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: KeyelSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.newItemScanCardTitle,
                            style: textTheme.titleSmall?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            l10n.newItemScanCardSubtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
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
          IconButton(
            onPressed: onPickPhoto,
            tooltip: l10n.cardScanGallery,
            icon: Icon(Icons.photo_library_rounded, color: scheme.primary),
          ),
          const SizedBox(width: KeyelSpacing.xs),
        ],
      ),
    );
  }
}
