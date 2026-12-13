import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import 'package:keyel/core/router/keyel_routes.dart';
import 'package:keyel/features/entry/new_entry_prefill.dart';
import 'package:keyel/features/entry/scan/card_scan.dart';
import 'package:keyel/ui/keyel.dart';
import 'package:keyel/ui/l10n/l10n.dart';

/// Shows the photo-source sheet when [source] is omitted, scans the chosen
/// image and reports the result.
///
/// Returns the recognised fields on success. Every other outcome is already
/// surfaced to the user with a snack, so callers only have to handle a value.
Future<CardScanSuccess?> requestCardScan(
  BuildContext context, {
  ImageSource? source,
}) async {
  final l10n = l10nOf(context);
  if (!CardScanService.isSupported) {
    showKeyelSnack(
      context,
      l10n.cardScanUnavailable,
      icon: Icons.no_photography_rounded,
    );
    return null;
  }

  final resolved = source ?? await showCardScanSourceSheet(context);
  if (resolved == null || !context.mounted) return null;

  final outcome = await _scanWithProgress(context, resolved);
  if (!context.mounted) return null;

  switch (outcome) {
    case CardScanSuccess(:final fields):
      showKeyelSnack(
        context,
        l10n.cardScanSuccess,
        icon: Icons.credit_card_rounded,
      );
      return CardScanSuccess(fields);
    case CardScanPermissionDenied():
      showKeyelSnack(
        context,
        l10n.cardScanPermission,
        icon: Icons.lock_rounded,
      );
    case CardScanUnsupported():
      showKeyelSnack(
        context,
        l10n.cardScanUnavailable,
        icon: Icons.no_photography_rounded,
      );
    case CardScanFailed():
      showKeyelSnack(
        context,
        l10n.cardScanFailed,
        icon: Icons.error_outline_rounded,
      );
    case CardScanCancelled():
      // The user backed out; staying silent is the expected behaviour.
      break;
  }
  return null;
}

/// Starts a card scan from the new-item flow and opens the prefilled editor.
///
/// The add-item sheet already asked where the photo comes from, so this path
/// scans immediately instead of stacking a second source sheet on top.
Future<void> startCardScanAndEdit(
  BuildContext context, {
  ImageSource source = ImageSource.camera,
}) async {
  final scanned = await requestCardScan(context, source: source);
  if (scanned == null || !context.mounted) return;

  await context.push(
    '${KeyelRoutes.newEntry}?kind=card',
    extra: NewEntryPrefill(
      cardNumber: scanned.fields.number,
      cardExpiry: scanned.fields.expiry,
      cardholder: scanned.fields.cardholder,
    ),
  );
}

/// Bottom/side sheet that lets the user capture a card or pick a photo.
Future<ImageSource?> showCardScanSourceSheet(BuildContext context) {
  return showKeyelAdaptiveSheet<ImageSource>(
    context: context,
    builder: (_) => const _CardScanSourceSheet(),
  );
}

class _CardScanSourceSheet extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = l10nOf(context);
    final compact = WindowSizeClass.of(context) == WindowSizeClass.compact;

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
            Text(
              l10n.cardScanSheetTitle,
              style: textTheme.titleLarge?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: KeyelSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: KeyelSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.cardScanHint,
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: KeyelSpacing.lg),
            _SourceTile(
              icon: Icons.photo_camera_rounded,
              label: l10n.cardScanCamera,
              onTap: () => Navigator.of(context).pop(ImageSource.camera),
            ),
            const SizedBox(height: KeyelSpacing.sm),
            _SourceTile(
              icon: Icons.photo_library_rounded,
              label: l10n.cardScanGallery,
              onTap: () => Navigator.of(context).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  const new({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(KeyelRadii.field),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(KeyelSpacing.md),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 20, color: scheme.onPrimaryContainer),
              ),
              const SizedBox(width: KeyelSpacing.md),
              Expanded(
                child: Text(
                  label,
                  style: textTheme.titleSmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(context.forwardChevron, size: 18, color: scheme.outline),
            ],
          ),
        ),
      ),
    );
  }
}

Future<CardScanOutcome> _scanWithProgress(
  BuildContext context,
  ImageSource source,
) async {
  final l10n = l10nOf(context);
  final scheme = Theme.of(context).colorScheme;
  var dialogOpen = true;
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: Dialog(
          backgroundColor: scheme.surfaceContainerHigh,
          child: Padding(
            padding: const EdgeInsets.all(KeyelSpacing.lg),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
                const SizedBox(width: KeyelSpacing.md),
                Flexible(
                  child: Text(
                    l10n.cardScanWorking,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ).then((_) => dialogOpen = false),
  );

  try {
    return await const CardScanService().scan(source);
  } finally {
    if (dialogOpen && context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }
}
