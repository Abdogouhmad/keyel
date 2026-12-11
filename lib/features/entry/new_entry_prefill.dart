import 'package:flutter/foundation.dart';

/// Values carried from a card scan into a freshly opened editor.
///
/// Kept out of the URL on purpose: a card number is a secret and must never
/// appear in navigation history or a deep link.
@immutable
class NewEntryPrefill {
  /// Creates a set of prefilled card fields.
  const new({this.cardNumber, this.cardExpiry, this.cardholder});

  /// Recognised card number, grouped for readability.
  final String? cardNumber;

  /// Recognised expiry in `MM/YY` form.
  final String? cardExpiry;

  /// Recognised cardholder name.
  final String? cardholder;
}
