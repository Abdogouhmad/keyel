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
      // Keep the capture sharp: ML Kit reads printed digits far more reliably
      // from a full-resolution still than from a downscaled preview.
      photo = await _imagePicker.pickImage(
        source: source,
        imageQuality: 100,
        maxWidth: 2600,
        maxHeight: 2600,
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
///
/// OCR is imperfect: it drops separators, splits a number over two lines and
/// confuses `0`/`O`, `1`/`I`/`l` or `5`/`S`. The parser therefore works from
/// digit *runs* rather than one rigid pattern, repairs the common lookalikes
/// and keeps the most plausible number even when a misread digit breaks the
/// Luhn checksum. Extraction is only a prefill: the user reviews the fields in
/// the editor before anything is saved.
abstract final class CardTextParser {
  /// Parses [text] into the best-effort card details.
  ///
  /// Returns `null` when nothing at all can be recognised. Individual fields
  /// stay `null` when the corresponding value is not present, so a partial
  /// read can still prefill the editor instead of discarding everything.
  static CardScanFields? parse(String text) {
    final normalised = text
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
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

  /// Digits OCR commonly swaps for the characters around them.
  static const _ocrDigits = <String, String>{
    '0': '0',
    '1': '1',
    '2': '2',
    '3': '3',
    '4': '4',
    '5': '5',
    '6': '6',
    '7': '7',
    '8': '8',
    '9': '9',
    'O': '0',
    'o': '0',
    'Q': '0',
    'D': '0',
    'I': '1',
    'i': '1',
    'l': '1',
    '|': '1',
    '!': '1',
    'Z': '2',
    'z': '2',
    'A': '4',
    'a': '4',
    'S': '5',
    's': '5',
    'G': '6',
    'b': '6',
    'B': '8',
    'T': '7',
    't': '7',
    'g': '9',
    'q': '9',
  };

  static final _numberSeparators = RegExp(r'[\-.,/]');
  static final _whitespace = RegExp(r'\s+');
  static final _lineBreaks = RegExp(r'\n');

  static String? _findCardNumber(String text) {
    final candidates = <_NumberCandidate>[];
    final lines = text.split(_lineBreaks);
    final numericLines = <_NumericLine>[];
    var offset = 0;

    for (var lineIndex = 0; lineIndex < lines.length; lineIndex++) {
      final line = lines[lineIndex];
      final tokens = line.trim().split(_whitespace);
      final numericTokens = <String>[];
      var onlyNumeric = tokens.isNotEmpty;

      void flush() {
        if (numericTokens.isEmpty) return;
        _addNumberCandidates(candidates, numericTokens, offset);
        numericTokens.clear();
      }

      for (final token in tokens) {
        if (token.isEmpty) continue;
        final digits = _digitsFromToken(token);
        if (digits == null) {
          onlyNumeric = false;
          flush();
        } else {
          numericTokens.add(digits);
        }
      }
      flush();

      if (onlyNumeric && tokens.isNotEmpty) {
        final digits = tokens.map(_digitsFromToken).whereType<String>().join();
        if (digits.length >= 4) {
          numericLines.add(_NumericLine(digits, offset));
        }
      }
      offset += line.length + 1;
    }

    _addCrossLineCandidates(candidates, numericLines);

    if (candidates.isEmpty) return null;
    candidates.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.offset.compareTo(b.offset);
    });
    return _group(candidates.first.digits);
  }

  /// Turns one token into digits when it is made only of digits, separators or
  /// characters OCR routinely reads as digits. Returns `null` for real words,
  /// so a brand name such as `VISA` never contaminates a number.
  static String? _digitsFromToken(String token) {
    final cleaned = token.replaceAll(
      RegExp(r'^[^0-9A-Za-z|]+|[^0-9A-Za-z|]+$'),
      '',
    );
    if (cleaned.isEmpty) return null;

    final buffer = StringBuffer();
    for (final rune in cleaned.runes) {
      final character = String.fromCharCode(rune);
      final digit = _ocrDigits[character];
      if (digit != null) {
        buffer.write(digit);
      } else if (!_numberSeparators.hasMatch(character)) {
        return null;
      }
    }
    final digits = buffer.toString();
    return digits.isEmpty ? null : digits;
  }

  static void _addNumberCandidates(
    List<_NumberCandidate> candidates,
    List<String> tokens,
    int offset,
  ) {
    for (final token in tokens) {
      _addIfPlausible(candidates, token, offset);
    }

    // Join adjacent tokens so "4111 1111 1111 1111" and even a digit-per-token
    // read are treated as one number. Stop at 19 digits and restart, and never
    // append an expiry-shaped tail to an otherwise complete number.
    var acc = '';
    var start = offset;
    for (var index = 0; index < tokens.length; index++) {
      final token = tokens[index];
      // A 4-digit tail on an otherwise complete number is usually the expiry
      // printed beside it (`...1111 08/29`); joining it would produce a
      // plausible-looking 17-19 digit number that shadows the real one.
      final trailingExpiry =
          index == tokens.length - 1 &&
          acc.length >= 13 &&
          acc.length <= 16 &&
          _looksLikeExpiryDigits(token);
      if (!trailingExpiry && acc.length + token.length <= 19) {
        acc += token;
        if (acc.length >= 13) _addIfPlausible(candidates, acc, start);
      } else if (!trailingExpiry) {
        acc = token;
        start = offset + index;
      }
    }
  }

  /// Joins a number that OCR split over two lines, for example
  /// `4111 1111` followed by `1111 1111`. Only lines made up entirely of
  /// number-like tokens are considered and each side must hold at least eight
  /// digits, so a four-digit expiry line is never merged into the number.
  static void _addCrossLineCandidates(
    List<_NumberCandidate> candidates,
    List<_NumericLine> lines,
  ) {
    for (var index = 0; index < lines.length; index++) {
      final first = lines[index];
      if (first.digits.length < 8) continue;
      final merged = StringBuffer(first.digits);
      var cursor = index;
      while (cursor + 1 < lines.length &&
          lines[cursor + 1].digits.length >= 8 &&
          merged.length + lines[cursor + 1].digits.length <= 19) {
        cursor++;
        merged.write(lines[cursor].digits);
        if (merged.length >= 13) {
          _addIfPlausible(candidates, merged.toString(), first.offset);
        }
      }
    }
  }

  static void _addIfPlausible(
    List<_NumberCandidate> candidates,
    String digits,
    int offset,
  ) {
    if (!_isPlausibleCardNumber(digits)) return;
    candidates.add(_NumberCandidate(digits, offset));
  }

  /// Payment cards start with a major industry identifier of 2–6. Requiring
  /// that prefix keeps phone numbers, order ids and long dates out.
  static bool _isPlausibleCardNumber(String digits) {
    if (digits.length < 13 || digits.length > 19) return false;
    final first = digits.codeUnitAt(0) - 0x30;
    return first >= 2 && first <= 6;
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
    // Amex and Diners print 15- and 14-digit numbers in 4-6-5 / 4-6-4 groups;
    // everything else reads naturally in groups of four.
    final sizes = switch (digits.length) {
      15 => const <int>[4, 6, 5],
      14 => const <int>[4, 6, 4],
      _ => const <int>[],
    };
    final groups = <String>[];
    var cursor = 0;
    for (final size in sizes) {
      if (cursor + size > digits.length) break;
      groups.add(digits.substring(cursor, cursor + size));
      cursor += size;
    }
    if (cursor < digits.length) {
      while (cursor < digits.length) {
        final end = cursor + 4 > digits.length ? digits.length : cursor + 4;
        groups.add(digits.substring(cursor, end));
        cursor = end;
      }
    }
    return groups.join(' ');
  }

  static final _labelledExpiry = RegExp(
    r'(?:good\s*thru|good\s*through|valid\s*(?:thru|through|until|to)|'
    r'exp(?:iry|ires|ire)?\.?)[^0-9]{0,16}'
    r'([0-9OoIl|ZzSsBb]{1,2})\s*[/\-. ]\s*([0-9OoIl|ZzSsBb]{2,4})',
    caseSensitive: false,
  );

  // The unlabelled form stays strict about digits: a permissive lookalike
  // class would read fragments of names such as "RICARDO SILVA" as a date.
  static final _strictExpiry = RegExp(
    r'(?<![0-9])([0-9]{1,2})\s*[/.-]\s*([0-9]{2,4})(?![0-9])',
  );

  // Some cards print the expiry with a space instead of a slash. Only used
  // when no slash/dot/dash date exists, so a number's last group is not
  // mistaken for the month.
  static final _spacedExpiry = RegExp(
    r'(?<![0-9])([0-9]{1,2})\s+([0-9]{2,4})(?![0-9])',
  );

  // Broad form used only to keep date-looking lines out of cardholder names.
  static final _looseExpiry = RegExp(
    r'(?<![0-9])([0-9]{1,2})\s*[/\-. ]\s*([0-9]{2,4})(?![0-9])',
  );

  static String? _findExpiry(String text) {
    final labelled = _labelledExpiry.firstMatch(text);
    if (labelled != null) {
      final formatted = _formatExpiry(labelled.group(1)!, labelled.group(2)!);
      if (formatted != null) return formatted;
    }

    return _latestExpiry(text, _strictExpiry) ??
        _latestExpiry(text, _spacedExpiry);
  }

  /// When multiple dates match (for example valid-from and expiry), returns
  /// the latest one so an issue date does not shadow the expiration.
  static String? _latestExpiry(String text, RegExp pattern) {
    String? best;
    var bestScore = -1;
    for (final match in pattern.allMatches(text)) {
      final formatted = _formatExpiry(match.group(1)!, match.group(2)!);
      if (formatted == null) continue;
      final parts = formatted.split('/');
      final score = int.parse(parts[1]) * 100 + int.parse(parts[0]);
      if (score > bestScore) {
        bestScore = score;
        best = formatted;
      }
    }
    return best;
  }

  static String? _formatExpiry(String rawMonth, String rawYear) {
    final month = int.tryParse(_repairDigits(rawMonth));
    final shortYear = _repairDigits(rawYear);
    final year = int.tryParse(shortYear);
    if (month == null || year == null || month < 1 || month > 12) return null;
    if (shortYear.length < 2) return null;
    final twoDigitYear = shortYear.length >= 3
        ? shortYear.substring(shortYear.length - 2)
        : shortYear;
    return '${month.toString().padLeft(2, '0')}/$twoDigitYear';
  }

  /// Whether [digits] reads as a month/year pair, for example `0829`.
  ///
  /// The year window keeps the check from rejecting the last group of a long
  /// card number, which is far more likely to start with something outside
  /// `20`–`49` than a real expiry.
  static bool _looksLikeExpiryDigits(String digits) {
    if (digits.length != 4) return false;
    final month = int.tryParse(digits.substring(0, 2));
    final year = int.tryParse(digits.substring(2));
    return month != null &&
        month >= 1 &&
        month <= 12 &&
        year != null &&
        year >= 20 &&
        year <= 49;
  }

  static String _repairDigits(String value) {
    final buffer = StringBuffer();
    for (final rune in value.runes) {
      final digit = _ocrDigits[String.fromCharCode(rune)];
      if (digit != null) buffer.write(digit);
    }
    return buffer.toString();
  }

  static final _labelWords = RegExp(
    r'\b(?:valid|thru|through|until|from|to|expiry|expires|expire|exp|'
    'debit|credit|card|visa|mastercard|maestro|amex|american|express|'
    'discover|jcb|unionpay|bank|account|member|since|name|holder|'
    'signature|authorized|use|only|cvv|cvc|platinum|world|infinite|'
    'classic|gold|business|rewards|preferred|select|titanium|standard|'
    'contactless|chip|pin|prepaid|gift|electron|electronic|enroute)\b',
    caseSensitive: false,
  );

  static final _nameToken = RegExp(
    r"^[A-Za-zÀ-ÖØ-öø-ÿ][A-Za-zÀ-ÖØ-öø-ÿ'.-]{1,24}$",
  );
  static final _initialToken = RegExp(r'^[A-Za-zÀ-ÖØ-öø-ÿ]\.?$');
  static final _repeatedSpaces = RegExp(r'\s+');
  static final _uppercaseLetter = RegExp(r'[A-ZÀ-ÖØ-Þ]');
  static final _nonDigits = RegExp(r'[^0-9]');

  static String? _findCardholder(String text, String? number) {
    final numberDigits = number?.replaceAll(_nonDigits, '');
    final lines = text.split(_lineBreaks);
    var numberLine = -1;
    if (numberDigits != null && numberDigits.isNotEmpty) {
      numberLine = lines.indexWhere((line) {
        final digits = _repairDigits(line);
        return digits.contains(numberDigits) ||
            (digits.length >= 8 && numberDigits.contains(digits));
      });
    }

    final candidates = <_NameCandidate>[];
    for (var index = 0; index < lines.length; index++) {
      final line = lines[index].trim();
      if (line.isEmpty || line.length > 40) continue;
      final collapsed = line.replaceAll(_repeatedSpaces, ' ');
      if (_labelWords.hasMatch(collapsed)) continue;
      if (_looseExpiry.hasMatch(collapsed)) continue;
      if (collapsed.replaceAll(_nonDigits, '').length >= 4) continue;
      // Cardholder names are printed with capitals on every card design we
      // scan; requiring one avoids mistaking a line of prose for a name.
      if (!collapsed.contains(_uppercaseLetter)) continue;

      final tokens = collapsed.split(' ');
      if (tokens.length < 2 || tokens.length > 4) continue;
      if (!tokens.every(
        (token) => _nameToken.hasMatch(token) || _initialToken.hasMatch(token),
      )) {
        continue;
      }
      if (!tokens.any(
        (token) =>
            _nameToken.hasMatch(token) && token.replaceAll('.', '').length >= 2,
      )) {
        continue;
      }
      candidates.add(_NameCandidate(collapsed, index));
    }

    if (candidates.isEmpty) return null;
    candidates.sort((a, b) {
      final byDistance = _nameScore(
        a,
        numberLine,
      ).compareTo(_nameScore(b, numberLine));
      if (byDistance != 0) return byDistance;
      return a.lineIndex.compareTo(b.lineIndex);
    });
    return candidates.first.value;
  }

  /// Lower is better: a line just above the card number wins, followed by an
  /// all-capitals line, matching how cardholders are printed on most cards.
  static int _nameScore(_NameCandidate candidate, int numberLine) {
    var score = 0;
    if (numberLine >= 0) {
      if (candidate.lineIndex < numberLine) {
        score -= 100;
        score += numberLine - candidate.lineIndex;
      } else {
        score += (candidate.lineIndex - numberLine) * 2;
      }
    }
    if (candidate.value != candidate.value.toUpperCase()) score += 20;
    return score;
  }
}

class _NumberCandidate {
  const new(this.digits, this.offset);

  final String digits;
  final int offset;

  int get score {
    var value = 0;
    if (CardTextParser._passesLuhn(digits)) value += 1000;
    if (digits.length == 16) {
      value += 40;
    } else if (digits.length == 15) {
      value += 30;
    } else if (digits.length == 19) {
      value += 20;
    } else {
      value += 10;
    }
    if (digits.split('').toSet().length == 1) value -= 500;
    return value;
  }
}

class _NumericLine {
  const new(this.digits, this.offset);

  final String digits;
  final int offset;
}

class _NameCandidate {
  const new(this.value, this.lineIndex);

  final String value;
  final int lineIndex;
}
