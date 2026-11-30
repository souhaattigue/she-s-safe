import 'package:flutter_test/flutter_test.dart';
import 'package:shesafe/services/phone_utils.dart';

void main() {
  test('Tunisian numbers get the +216 prefix', () {
    expect(normalizePhone('22 123 456'), '+21622123456');
    expect(normalizePhone('0021622123456'), '+21622123456');
    expect(normalizePhone('+216 22-123-456'), '+21622123456');
  });

  test('invalid numbers are refused', () {
    expect(isValidPhone('123'), isFalse);
    expect(isValidPhone('22123456'), isTrue);
  });

  test('report positions are rounded to about 100 m', () {
    expect(roundCoordinate(36.892547), 36.893);
    expect(roundCoordinate(10.187049), 10.187);
  });

  test('time is shown as HH:mm', () {
    expect(hhmm(DateTime(2026, 1, 1, 9, 5)), '09:05');
  });
}
