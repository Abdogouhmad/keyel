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

    test('ignores numbers that fail the Luhn check', () {
      final fields = CardTextParser.parse('''
ALEX MORGAN
4111 1111 1111 1112
08/29
''');

      expect(fields, isNotNull);
      expect(fields!.number, isNull);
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
  });
}
