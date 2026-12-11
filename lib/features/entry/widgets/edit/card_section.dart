import 'package:flutter/material.dart';

import 'package:keyel/features/entry/widgets/edit/section.dart';
import 'package:keyel/ui/keyel.dart';
import 'package:keyel/ui/l10n/l10n.dart';

/// Card number, expiry and cardholder fields for card entries.
class CardSection extends StatelessWidget {
  /// Creates the card details section.
  const new({
    required this.numberController,
    required this.expiryController,
    required this.cardholderController,
    required this.cvvController,
    this.onScan,
    super.key,
  });

  /// Controller for the card number field.
  final TextEditingController numberController;

  /// Controller for the expiry field.
  final TextEditingController expiryController;

  /// Controller for the cardholder field.
  final TextEditingController cardholderController;

  /// Controller for the security code (CVV) field.
  final TextEditingController cvvController;

  /// Starts the optional on-device card scan, when supported.
  final VoidCallback? onScan;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = l10nOf(context);

    return EditSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.credit_card_rounded, size: 18, color: scheme.primary),
              const SizedBox(width: KeyelSpacing.sm),
              Expanded(
                child: Text(
                  l10n.entryCardDetails,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(color: scheme.onSurface),
                ),
              ),
              if (onScan != null)
                TextButton.icon(
                  onPressed: onScan,
                  icon: const Icon(Icons.document_scanner_rounded, size: 17),
                  label: Text(l10n.cardScanButton),
                ),
            ],
          ),
          const SizedBox(height: KeyelSpacing.sm + 2),
          TextField(
            controller: numberController,
            keyboardType: TextInputType.number,
            style: KeyelTheme.mono(context, fontSize: 16),
            decoration: InputDecoration(
              labelText: l10n.entryCardNumber,
              hintText: '0000 0000 0000 0000',
            ),
          ),
          const SizedBox(height: KeyelSpacing.sm + 4),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: expiryController,
                  style: KeyelTheme.mono(context),
                  decoration: InputDecoration(
                    labelText: l10n.entryExpiry,
                    hintText: 'MM/YY',
                  ),
                ),
              ),
              const SizedBox(width: KeyelSpacing.sm + 4),
              Expanded(
                child: TextField(
                  controller: cvvController,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  style: KeyelTheme.mono(context),
                  decoration: InputDecoration(
                    labelText: l10n.entrySecurityCodeCvv,
                    hintText: '•••',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: KeyelSpacing.sm + 4),
          TextField(
            controller: cardholderController,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: l10n.entryCardholder),
          ),
        ],
      ),
    );
  }
}
