import 'package:flutter/material.dart';

import 'package:keyel/features/entry/widgets/edit/section.dart';
import 'package:keyel/ui/keyel.dart';
import 'package:keyel/ui/l10n/l10n.dart';

/// TOTP onboarding block with scan, manual-entry and remove actions.
class TotpSection extends StatelessWidget {
  /// Creates the TOTP section.
  const new({
    required this.onScan,
    required this.onManual,
    this.onRemove,
    this.configured = false,
    this.summary,
    super.key,
  });

  /// Called when the scan QR code button is tapped.
  final VoidCallback onScan;

  /// Called when the manual entry button is tapped.
  final VoidCallback onManual;

  /// Called when a configured secret should be removed.
  final VoidCallback? onRemove;

  /// Whether the entry already has a TOTP secret.
  final bool configured;

  /// Optional parameter summary shown when configured (e.g. `SHA-1 · 6 · 30s`).
  final String? summary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = l10nOf(context);

    return EditSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.phonelink_lock_rounded,
                  size: 19,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: KeyelSpacing.sm + 2),
              Expanded(
                child: Text(
                  l10n.entryTwoFactorAuth,
                  style: textTheme.titleSmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              KeyelBadge(
                label: configured ? l10n.entryConfigured : 'TOTP',
                icon: configured ? Icons.check_rounded : null,
                background: configured
                    ? scheme.primaryContainer
                    : scheme.surfaceContainerHigh,
                foreground: configured
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: KeyelSpacing.sm + 2),
          Text(
            configured ? l10n.entryTotpConfiguredHint : l10n.entryTotpHint,
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          if (configured && summary != null && summary!.isNotEmpty) ...[
            const SizedBox(height: KeyelSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: KeyelSpacing.sm + 2,
                vertical: KeyelSpacing.xs + 1,
              ),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(KeyelRadii.pill),
              ),
              child: Text(
                summary!,
                style: textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFamily: KeyelTheme.monoFamily,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          const SizedBox(height: KeyelSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < 340;
              final scan = KeyelPillButton(
                label: l10n.entryScanQrCode,
                icon: Icons.qr_code_scanner_rounded,
                tone: KeyelButtonTone.tonal,
                height: 48,
                onPressed: onScan,
              );
              final manual = KeyelPillButton(
                label: configured
                    ? l10n.entryReplaceKey
                    : l10n.entryEnterManually,
                icon: Icons.keyboard_rounded,
                tone: KeyelButtonTone.neutral,
                height: 48,
                onPressed: onManual,
              );
              if (stacked) {
                return Column(
                  children: [
                    scan,
                    const SizedBox(height: KeyelSpacing.sm),
                    manual,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: scan),
                  const SizedBox(width: KeyelSpacing.sm),
                  Expanded(child: manual),
                ],
              );
            },
          ),
          if (configured && onRemove != null) ...[
            const SizedBox(height: KeyelSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: onRemove,
                icon: const Icon(Icons.remove_circle_outline_rounded, size: 17),
                label: Text(l10n.entryTotpRemove),
                style: TextButton.styleFrom(foregroundColor: scheme.error),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
