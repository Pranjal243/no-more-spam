import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_reset/inbox_reset.dart';

void main() {
  group('formatMonthlyRate', () {
    test('rounds rates of 10 or more to whole numbers', () {
      expect(formatMonthlyRate(12.5), '13');
      expect(formatMonthlyRate(12.4), '12');
      expect(formatMonthlyRate(10.0), '10');
      expect(formatMonthlyRate(250.7), '251');
    });

    test('keeps one decimal for non-integer rates below 10', () {
      expect(formatMonthlyRate(4.5), '4.5');
      expect(formatMonthlyRate(0.4), '0.4');
      expect(formatMonthlyRate(9.94), '9.9');
    });

    test('drops a trailing .0 for whole rates below 10', () {
      expect(formatMonthlyRate(3.0), '3');
      expect(formatMonthlyRate(0.0), '0');
    });
  });
}
