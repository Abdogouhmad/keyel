import 'package:flutter_test/flutter_test.dart';

import 'package:keyel/features/entry/scan/card_scan.dart';

void main() {
  group('CardTextParser', () {
    test('extracts a Luhn-valid number, expiry and cardholder', () {
      final fields = CardTextParser.parse('''
ALEX MORGAN
4111 1111 1111 1111
VALID THRU 08/29
''');

      expect(fields, isNotNull);
      expect(fields!.number, '4111 1111 1111 1111');
      expect(fields.expiry, '08/29');
      expect(fields.cardholder, 'ALEX MORGAN');
    });

    test('keeps a number when an OCR misread breaks the Luhn checksum', () {
      final fields = CardTextParser.parse('''
ALEX MORGAN
4111 1111 1111 1112
08/29
''');

      expect(fields, isNotNull);
      // Best effort: the editor asks the user to review a partial read rather
      // than discarding the whole scan because of one bad digit.
      expect(fields!.number, '4111 1111 1111 1112');
      expect(fields.expiry, '08/29');
    });

    test('accepts dashed groups and four-digit years', () {
      final fields = CardTextParser.parse('''
JANE DOE
5500-0000-0000-0004
EXPIRES 01/2031
''');

      expect(fields, isNotNull);
      expect(fields!.number, '5500 0000 0000 0004');
      expect(fields.expiry, '01/31');
      expect(fields.cardholder, 'JANE DOE');
    });

    test('returns null when nothing useful is recognised', () {
      expect(CardTextParser.parse(''), isNull);
      expect(CardTextParser.parse('   \n  '), isNull);
      expect(CardTextParser.parse('hello world\nwelcome'), isNull);
      expect(CardTextParser.parse('ORDER 1234567890123456'), isNull);
    });

    test('keeps the fields it can read when the number is missing', () {
      final fields = CardTextParser.parse('VALID THRU 12/27');

      expect(fields, isNotNull);
      expect(fields!.number, isNull);
      expect(fields.expiry, '12/27');
      expect(fields.cardholder, isNull);
    });

    test('formats 15-digit Amex numbers in 4-6-5 groups', () {
      final fields = CardTextParser.parse('''
3782 822463 10005
EXP 11/28
''');

      expect(fields, isNotNull);
      expect(fields!.number, '3782 822463 10005');
      expect(fields.expiry, '11/28');
    });

    test('formats 14-digit Diners numbers in 4-6-4 groups', () {
      final fields = CardTextParser.parse('3056 930902 5904');

      expect(fields, isNotNull);
      expect(fields!.number, '3056 930902 5904');
    });

    test('does not reject cardholder names containing label substrings', () {
      final fields = CardTextParser.parse('''
RICARDO SILVA
4111 1111 1111 1111
08/24
08/29
''');

      expect(fields, isNotNull);
      expect(fields!.cardholder, 'RICARDO SILVA');
      expect(fields.expiry, '08/29');
    });

    test('repairs common OCR lookalikes in the number', () {
      final fields = CardTextParser.parse('''
ALEX MORGAN
4l1l llll llll llll
08/29
''');

      expect(fields, isNotNull);
      expect(fields!.number, '4111 1111 1111 1111');
    });

    test('recovers a number split over two lines', () {
      final fields = CardTextParser.parse('''
ALEX MORGAN
4111 1111
1111 1111
08/29
''');

      expect(fields, isNotNull);
      expect(fields!.number, '4111 1111 1111 1111');
      expect(fields.expiry, '08/29');
    });

    test('reads a digit-per-token capture', () {
      final fields = CardTextParser.parse('4 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1');

      expect(fields, isNotNull);
      expect(fields!.number, '4111 1111 1111 1111');
    });

    test('keeps a trailing expiry out of a number on the same line', () {
      final fields = CardTextParser.parse('4111 1111 1111 1111 08/29');

      expect(fields, isNotNull);
      expect(fields!.number, '4111 1111 1111 1111');
      expect(fields.expiry, '08/29');
    });

    test('leaves a short number intact when an expiry follows it', () {
      final fields = CardTextParser.parse('4222 2222 2222 2 08/29');

      expect(fields, isNotNull);
      expect(fields!.number, '4222 2222 2222 2');
      expect(fields.expiry, '08/29');
    });

    test('reads a space-separated expiry when no slash date exists', () {
      final fields = CardTextParser.parse('''
ALEX MORGAN
4111 1111 1111 1111
08 29
''');

      expect(fields, isNotNull);
      expect(fields!.expiry, '08/29');
    });

    test('prefers the name printed directly above the number', () {
      final fields = CardTextParser.parse('''
PAYMENTS LTD
ALEX MORGAN
4111 1111 1111 1111
08/29
''');

      expect(fields, isNotNull);
      expect(fields!.cardholder, 'ALEX MORGAN');
    });

    test('accepts a mixed-case cardholder name', () {
      final fields = CardTextParser.parse('''
Alex Morgan
4111 1111 1111 1111
08/29
''');

      expect(fields, isNotNull);
      expect(fields!.cardholder, 'Alex Morgan');
    });

    test('repairs an OCR lookalike in a labelled expiry', () {
      final fields = CardTextParser.parse('''
ALEX MORGAN
4111 1111 1111 1111
VALID THRU O8/29
''');

      expect(fields, isNotNull);
      expect(fields!.expiry, '08/29');
    });
  });
}
