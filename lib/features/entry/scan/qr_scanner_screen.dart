import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:keyel/ui/keyel.dart';
import 'package:keyel/ui/l10n/l10n.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Result of the two-factor QR scanner.
sealed class QrScannerResult {
  const new();
}

/// A QR code was read successfully.
final class QrCodeScanned extends QrScannerResult {
  /// Creates a scanned result.
  const new(this.value);

  /// Raw payload of the first QR code seen.
  final String value;
}

/// The user asked to type the setup key instead of scanning.
final class QrManualEntryRequested extends QrScannerResult {
  /// Creates a manual-entry request.
  const new();
}

/// Full-screen camera preview that reads two-factor setup QR codes.
///
/// Uses `mobile_scanner` so the same widget works on Android and macOS; on
/// platforms without a supported camera implementation the caller checks
/// [isSupported] before opening this screen.
class QrScannerScreen extends StatefulWidget {
  /// Creates the QR scanner.
  const new({super.key});

  /// Whether this platform has a camera implementation.
  static bool get isSupported =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.macOS;

  /// Opens the scanner and resolves with the read value or a manual request.
  static Future<QrScannerResult?> show(BuildContext context) {
    return Navigator.of(context, rootNavigator: true).push<QrScannerResult>(
      MaterialPageRoute<QrScannerResult>(
        fullscreenDialog: true,
        builder: (_) => const QrScannerScreen(),
      ),
    );
  }

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  late final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _handled = false;

  @override
  void dispose() {
    unawaited(_controller.dispose());
    super.dispose();
  }

  void _finish(QrScannerResult result) {
    if (_handled || !mounted) return;
    _handled = true;
    unawaited(_controller.stop());
    Navigator.of(context).pop(result);
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue;
      if (value != null && value.trim().isNotEmpty) {
        _finish(QrCodeScanned(value.trim()));
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final size = MediaQuery.sizeOf(context);
    final side = (size.shortestSide * 0.72).clamp(220.0, 340.0);
    final scanWindow = Rect.fromCenter(
      center: size.center(Offset.zero) - const Offset(0, 40),
      width: side,
      height: side,
    );

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            scanWindow: scanWindow,
            tapToFocus: true,
            errorBuilder: (context, error) {
              final denied =
                  error.errorCode == MobileScannerErrorCode.permissionDenied;
              return _ScannerError(
                message: denied
                    ? l10n.entryQrScanPermission
                    : l10n.entryQrScanUnavailable,
                manualLabel: l10n.entryQrScanManual,
                onManual: () => _finish(const QrManualEntryRequested()),
                onClose: () => _finish(const QrManualEntryRequested()),
              );
            },
            placeholderBuilder: (_) => const ColoredBox(color: Colors.black),
          ),
          if (scanWindow != Rect.zero)
            IgnorePointer(
              child: ScanWindowOverlay(
                controller: _controller,
                scanWindow: scanWindow,
                borderRadius: BorderRadius.circular(KeyelRadii.card),
                borderWidth: 2.5,
                color: Colors.black.withValues(alpha: 0.55),
              ),
            ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    KeyelSpacing.sm,
                    KeyelSpacing.sm,
                    KeyelSpacing.sm,
                    0,
                  ),
                  child: Row(
                    children: [
                      _ScannerIconButton(
                        icon: Icons.close_rounded,
                        tooltip: l10n.actionClose,
                        onPressed: () =>
                            _finish(const QrManualEntryRequested()),
                      ),
                      Expanded(
                        child: Text(
                          l10n.entryQrScanTitle,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                      ValueListenableBuilder<MobileScannerState>(
                        valueListenable: _controller,
                        builder: (context, state, _) {
                          final on = state.torchState == TorchState.on;
                          final available =
                              state.torchState != TorchState.unavailable;
                          return _ScannerIconButton(
                            icon: on
                                ? Icons.flash_off_rounded
                                : Icons.flash_on_rounded,
                            tooltip: on
                                ? l10n.entryQrScanTorchOff
                                : l10n.entryQrScanTorchOn,
                            onPressed: available
                                ? () => unawaited(_controller.toggleTorch())
                                : null,
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(
                    KeyelSpacing.lg,
                    KeyelSpacing.lg,
                    KeyelSpacing.lg,
                    KeyelSpacing.lg,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.75),
                      ],
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.entryQrScanHint,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.86),
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: KeyelSpacing.md),
                      TextButton.icon(
                        onPressed: () =>
                            _finish(const QrManualEntryRequested()),
                        icon: const Icon(
                          Icons.keyboard_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        label: Text(
                          l10n.entryQrScanManual,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScannerIconButton extends StatelessWidget {
  const new({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, color: Colors.white),
      style: IconButton.styleFrom(
        backgroundColor: Colors.black.withValues(alpha: 0.38),
        foregroundColor: Colors.white,
        disabledForegroundColor: Colors.white38,
      ),
    );
  }
}

class _ScannerError extends StatelessWidget {
  const new({
    required this.message,
    required this.manualLabel,
    required this.onManual,
    required this.onClose,
  });

  final String message;
  final String manualLabel;
  final VoidCallback onManual;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ColoredBox(
      color: Colors.black,
      child: SafeArea(
        child: Stack(
          children: [
            Align(
              alignment: Alignment.topLeft,
              child: _ScannerIconButton(
                icon: Icons.close_rounded,
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: onClose,
              ),
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.all(KeyelSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.no_photography_rounded,
                      color: Colors.white70,
                      size: 38,
                    ),
                    const SizedBox(height: KeyelSpacing.md),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: Colors.white,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: KeyelSpacing.lg),
                    TextButton.icon(
                      onPressed: onManual,
                      icon: const Icon(
                        Icons.keyboard_rounded,
                        color: Colors.white,
                      ),
                      label: Text(
                        manualLabel,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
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
