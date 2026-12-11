import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:keyel/features/entry/scan/qr_scanner_screen.dart';
import 'package:keyel/src/rust/api/models.dart';
import 'package:keyel/src/rust/api/totp.dart' as totp_api;
import 'package:keyel/ui/keyel.dart';
import 'package:keyel/ui/l10n/l10n.dart';

/// Dialog that validates a typed TOTP secret or `otpauth://` URI.
///
/// Returns the parsed [TotpConfigDto] (with the normalised secret) when the
/// user confirms, or `null` when they cancel. Validation runs in Rust so the
/// same rules apply to scanned and typed secrets.
class TotpSetupDialog extends StatefulWidget {
  /// Creates the TOTP setup dialog.
  const new({
    this.initialValue = '',
    this.initialAlgorithm = TotpAlgorithmDto.sha1,
    this.initialDigits = 6,
    this.initialPeriod = 30,
    super.key,
  });

  /// Existing secret or URI to prefill.
  final String initialValue;

  /// Default hash algorithm for bare manual secrets.
  final TotpAlgorithmDto initialAlgorithm;

  /// Default digit count for bare manual secrets.
  final int initialDigits;

  /// Default time step in seconds for bare manual secrets.
  final int initialPeriod;

  /// Shows the dialog and resolves to the parsed config, or `null`.
  static Future<TotpConfigDto?> show(
    BuildContext context, {
    String initialValue = '',
    TotpAlgorithmDto initialAlgorithm = TotpAlgorithmDto.sha1,
    int initialDigits = 6,
    int initialPeriod = 30,
  }) {
    return showDialog<TotpConfigDto>(
      context: context,
      builder: (_) => TotpSetupDialog(
        initialValue: initialValue,
        initialAlgorithm: initialAlgorithm,
        initialDigits: initialDigits,
        initialPeriod: initialPeriod,
      ),
    );
  }

  @override
  State<TotpSetupDialog> createState() => _TotpSetupDialogState();
}

class _TotpSetupDialogState extends State<TotpSetupDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );
  late TotpAlgorithmDto _algorithm = widget.initialAlgorithm;
  late int _digits = widget.initialDigits == 8 ? 8 : 6;
  late int _period = widget.initialPeriod == 60 ? 60 : 30;
  bool _showAdvanced = false;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty || !mounted) return;
    setState(() {
      _controller.text = text;
      _error = null;
    });
  }

  Future<void> _scanFromDialog() async {
    final result = await QrScannerScreen.show(context);
    if (!mounted || result == null) return;
    if (result case QrCodeScanned(:final value)) {
      setState(() {
        _controller.text = value;
        _error = null;
      });
      await _submit();
    }
  }

  Future<void> _submit() async {
    final value = _controller.text.trim();
    if (value.isEmpty) {
      setState(() => _error = l10nOf(context).entryTotpKeyRequired);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final isUri = value.toLowerCase().startsWith('otpauth://');
      var config = await totp_api.parseOtpauth(uri: value);
      if (!isUri) {
        final alg = switch (_algorithm) {
          TotpAlgorithmDto.sha1 => 'SHA1',
          TotpAlgorithmDto.sha256 => 'SHA256',
          TotpAlgorithmDto.sha512 => 'SHA512',
        };
        final builtUri =
            'otpauth://totp/Keyel?secret=${Uri.encodeQueryComponent(config.secret)}'
            '&algorithm=$alg&digits=$_digits&period=$_period';
        config = await totp_api.parseOtpauth(uri: builtUri);
      }
      if (!mounted) return;
      Navigator.of(context).pop(config);
    } on Object {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = l10nOf(context).entryInvalidTotpSecret;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = l10nOf(context);
    final isUri = _controller.text.trim().toLowerCase().startsWith(
      'otpauth://',
    );

    return AlertDialog(
      backgroundColor: scheme.surfaceContainerHigh,
      title: Text(
        l10n.entryTotpSetupTitle,
        style: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.entryTotpSetupBody,
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: KeyelSpacing.md),
            TextField(
              controller: _controller,
              autofocus: true,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.characters,
              onChanged: (_) => setState(() => _error = null),
              decoration: InputDecoration(
                labelText: l10n.entrySetupKeyOrLink,
                hintText: 'JBSWY3DPEHPK3PXP',
                errorText: _error,
                suffixIcon: IconButton(
                  icon: const Icon(Icons.content_paste_rounded, size: 20),
                  tooltip: l10n.entryTotpSetupPaste,
                  onPressed: _busy
                      ? null
                      : () => unawaited(_pasteFromClipboard()),
                ),
              ),
              onSubmitted: (_) => unawaited(_submit()),
            ),
            if (!isUri) ...[
              const SizedBox(height: KeyelSpacing.sm),
              InkWell(
                onTap: () => setState(() => _showAdvanced = !_showAdvanced),
                borderRadius: BorderRadius.circular(KeyelRadii.field),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: KeyelSpacing.xs,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _showAdvanced
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        size: 20,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: KeyelSpacing.xs),
                      Text(
                        l10n.entryTotpAdvanced,
                        style: textTheme.labelLarge?.copyWith(
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_showAdvanced) ...[
                const SizedBox(height: KeyelSpacing.xs),
                Text(
                  l10n.entryAlgorithm,
                  style: textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: KeyelSpacing.xs),
                Wrap(
                  spacing: KeyelSpacing.xs,
                  runSpacing: KeyelSpacing.xs,
                  children: [
                    for (final alg in TotpAlgorithmDto.values)
                      ChoiceChip(
                        label: Text(switch (alg) {
                          TotpAlgorithmDto.sha1 => 'SHA-1',
                          TotpAlgorithmDto.sha256 => 'SHA-256',
                          TotpAlgorithmDto.sha512 => 'SHA-512',
                        }),
                        selected: _algorithm == alg,
                        onSelected: (_) => setState(() => _algorithm = alg),
                      ),
                  ],
                ),
                const SizedBox(height: KeyelSpacing.sm),
                Wrap(
                  spacing: KeyelSpacing.md,
                  runSpacing: KeyelSpacing.xs,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.entryTotpDigits,
                          style: textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: KeyelSpacing.xs),
                        Wrap(
                          spacing: KeyelSpacing.xs,
                          children: [
                            for (final d in [6, 8])
                              ChoiceChip(
                                label: Text('$d'),
                                selected: _digits == d,
                                onSelected: (_) => setState(() => _digits = d),
                              ),
                          ],
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.entryTotpPeriod,
                          style: textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: KeyelSpacing.xs),
                        Wrap(
                          spacing: KeyelSpacing.xs,
                          children: [
                            for (final p in [30, 60])
                              ChoiceChip(
                                label: Text('${p}s'),
                                selected: _period == p,
                                onSelected: (_) => setState(() => _period = p),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
      actions: [
        if (QrScannerScreen.isSupported)
          TextButton.icon(
            onPressed: _busy ? null : () => unawaited(_scanFromDialog()),
            icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
            label: Text(l10n.entryTotpSetupScan),
          ),
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          onPressed: _busy ? null : () => unawaited(_submit()),
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.actionSave),
        ),
      ],
    );
  }
}
