import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

/// Fields read from a payment card photo.
@immutable
class CardScanFields {
  /// Creates a set of scanned card fields.
  const new({this.number, this.expiry, this.cardholder});

  /// Card number, grouped in fours for readability, when one was recognised.
  final String? number;

  /// Expiry in `MM/YY` form, when one was recognised.
  final String? expiry;

  /// Name printed on the card, when one was recognised.
  final String? cardholder;

  /// Whether at least one useful value was extracted.
  bool get isEmpty =>
      (number == null || number!.isEmpty) &&
      (expiry == null || expiry!.isEmpty) &&
      (cardholder == null || cardholder!.isEmpty);
}

/// Result of a card scan attempt.
sealed class CardScanOutcome {
  const new();
}

/// A card was photographed and its details were read.
final class CardScanSuccess extends CardScanOutcome {
  /// Creates a successful outcome.
  const new(this.fields);

  /// Details recognised in the photo.
  final CardScanFields fields;
}

/// The user dismissed the photo picker or source sheet.
final class CardScanCancelled extends CardScanOutcome {
  /// Creates a cancelled outcome.
  const new();
}

/// This platform cannot read card photos on device.
final class CardScanUnsupported extends CardScanOutcome {
  /// Creates an unsupported outcome.
  const new();
}

/// The camera permission was denied by the user.
final class CardScanPermissionDenied extends CardScanOutcome {
  /// Creates a permission-denied outcome.
  const new();
}

/// The photo could not be read or held no usable card details.
final class CardScanFailed extends CardScanOutcome {
  /// Creates a failed outcome.
  const new();
}

/// Optional on-device card scanning.
///
/// Android captures a still photo with the system camera (or the gallery) and
/// hands it to the bundled ML Kit text recogniser through `keyel/platform`.
/// The photo never leaves the device and is deleted immediately after the
/// recognised text is returned; only [CardScanFields] is kept.
class CardScanService {
  /// Creates the service. A custom picker or channel can be injected in tests.
  const new({this.channel, this.picker});

  static const _channelName = 'keyel/platform';

  /// Optional channel override, used by tests.
  final MethodChannel? channel;

  /// Optional picker override, used by tests.
  final ImagePicker? picker;

  /// Whether card scanning is available on the current platform.
  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  MethodChannel get _methodChannel =>
      channel ?? const MethodChannel(_channelName);

  ImagePicker get _imagePicker => picker ?? ImagePicker();

  /// Captures [source] and extracts the card fields.
  Future<CardScanOutcome> scan(ImageSource source) async {
    if (!isSupported) return const CardScanUnsupported();

    if (source == ImageSource.camera && !await _hasCameraPermission()) {
      return const CardScanPermissionDenied();
    }

    XFile? photo;
    try {
      photo = await _imagePicker.pickImage(
        source: source,
        imageQuality: 92,
        maxWidth: 2200,
        maxHeight: 1400,
      );
    } on Object {
      return const CardScanFailed();
    }
    if (photo == null) return const CardScanCancelled();

    final path = photo.path;
    try {
      final recognised = await _methodChannel.invokeMethod<String>(
        'scanCardText',
        <String, Object?>{'path': path},
      );
      if (recognised == null || recognised.trim().isEmpty) {
        return const CardScanFailed();
      }
      final fields = CardTextParser.parse(recognised);
      if (fields == null || fields.isEmpty) return const CardScanFailed();
      return CardScanSuccess(fields);
    } on PlatformException {
      return const CardScanFailed();
    } on MissingPluginException {
      return const CardScanUnsupported();
    } finally {
      // The temporary capture is only needed for OCR; never leave it behind.
      try {
        final file = File(path);
        if (file.existsSync()) await file.delete();
      } on Object {
        // Best effort: the OS clears the picker cache eventually.
      }
    }
  }

  Future<bool> _hasCameraPermission() async {
    try {
      return await _methodChannel.invokeMethod<bool>(
            'ensureCameraPermission',
          ) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

/// Extracts card fields from the raw text returned by on-device OCR.
abstract final class CardTextParser {
  /// Parses [text] into the best-effort card details.
  ///
  /// Returns `null` when nothing at all can be recognised. Individual fields
  /// stay `null` when the corresponding value is not present, so a partial
  /// read can still prefill the editor instead of discarding everything.
  static CardScanFields? parse(String text) {
    final normalised = text
        .replaceAll('\u00a0', ' ')
        .replaceAll('\u2007', ' ')
        .replaceAll('\u202f', ' ');
    if (normalised.trim().isEmpty) return null;

    final number = _findCardNumber(normalised);
    final expiry = _findExpiry(normalised);
    final cardholder = _findCardholder(normalised, number);
    if (number == null && expiry == null && cardholder == null) return null;
    return CardScanFields(
      number: number,
      expiry: expiry,
      cardholder: cardholder,
    );
  }

  static final _numberRun = RegExp(r'[0-9][0-9 \-]{10,28}[0-9]');

  static String? _findCardNumber(String text) {
    String? luhnMatch;
    for (final match in _numberRun.allMatches(text)) {
      final digits = match.group(0)!.replaceAll(RegExp('[^0-9]'), '');
      if (digits.length < 13 || digits.length > 19) continue;
      if (!_passesLuhn(digits)) continue;
      luhnMatch ??= digits;
      if (digits.length == 16) return _group(digits);
    }
    return luhnMatch == null ? null : _group(luhnMatch);
  }

  static bool _passesLuhn(String digits) {
    var sum = 0;
    var double = false;
    for (var i = digits.length - 1; i >= 0; i--) {
      var value = digits.codeUnitAt(i) - 0x30;
      if (double) {
        value *= 2;
        if (value > 9) value -= 9;
      }
      sum += value;
      double = !double;
    }
    return sum % 10 == 0;
  }

  static String _group(String digits) {
    // Amex 15-digit cards follow a 4-6-5 grouping; 16-digit and others group
    // in fours.
    if (digits.length == 15) {
      return '${digits.substring(0, 4)} ${digits.substring(4, 10)} ${digits.substring(10)}';
    }
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && i % 4 == 0) buffer.write(' ');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  static final _labelledExpiry = RegExp(
    r'(?:good\s*thru|valid\s*(?:thru|through|until)|exp(?:iry|ires)?)[^0-9]{0,14}'
    r'(0[1-9]|1[0-2])\s*[/\-. ]\s*(\d{4}|\d{2})',
    caseSensitive: false,
  );

  static final _looseExpiry = RegExp(
    r'(?<![0-9])(0[1-9]|1[0-2])\s*[/\-. ]\s*(\d{4}|\d{2})(?![0-9])',
  );

  static String? _findExpiry(String text) {
    final labelled = _labelledExpiry.firstMatch(text);
    if (labelled != null) {
      return _formatExpiry(labelled.group(1)!, labelled.group(2)!);
    }

    // When multiple unlabelled MM/YY dates appear (e.g. valid-from and expiry),
    // pick the latest date so an issue date does not shadow the expiration.
    String? best;
    var bestScore = -1;
    for (final match in _looseExpiry.allMatches(text)) {
      final month = match.group(1)!;
      final rawYear = match.group(2)!;
      final shortYear = rawYear.length == 4 ? rawYear.substring(2) : rawYear;
      final score = int.parse(shortYear) * 100 + int.parse(month);
      if (score > bestScore) {
        bestScore = score;
        best = '$month/$shortYear';
      }
    }
    return best;
  }

  static String _formatExpiry(String month, String rawYear) {
    final shortYear = rawYear.length == 4 ? rawYear.substring(2) : rawYear;
    return '$month/$shortYear';
  }

  static final _labelWords = RegExp(
    r'\b(?:valid|thru|through|until|from|expiry|expires|exp|debit|credit|'
    'card|visa|mastercard|maestro|amex|american|express|discover|bank|'
    r'account|member|since|name|holder|signature|authorized|use|only|cvv|cvc)\b',
    caseSensitive: false,
  );

  static final _nameLine = RegExp(r"^[A-Za-zÀ-ÖØ-öø-ÿ' .-]{3,40}(?![\s\S])");

  static String? _findCardholder(String text, String? number) {
    final numberDigits = number?.replaceAll(RegExp('[^0-9]'), '');
    final candidates = <String>[];
    for (final raw in text.split(RegExp(r'[\r\n]+'))) {
      final line = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (line.isEmpty || line.length > 40) continue;
      if (_labelWords.hasMatch(line)) continue;
      if (!_nameLine.hasMatch(line)) continue;
      final words = line.split(' ').length;
      if (words < 2 || words > 4) continue;
      // Real cardholder names are printed with capitals; requiring at least
      // one avoids mistaking a stray line of footer text for a name.
      if (!line.contains(RegExp('[A-ZÀ-ÖØ-Þ]'))) continue;
      if (numberDigits != null && line.contains(numberDigits)) continue;
      candidates.add(line);
    }
    if (candidates.isEmpty) return null;
    // The cardholder name is usually printed in capitals above the number.
    candidates.sort((a, b) {
      final aCaps = a == a.toUpperCase() ? 0 : 1;
      final bCaps = b == b.toUpperCase() ? 0 : 1;
      return aCaps.compareTo(bCaps);
    });
    return candidates.first;
  }
}
