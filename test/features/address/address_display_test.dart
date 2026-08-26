import 'package:flutter_test/flutter_test.dart';

import 'package:wallet_test/features/address/address_display.dart';

void main() {
  const longAddress = '0x1234567890abcdef1234567890abcdef12345678';

  group('formatAddressForCell', () {
    test('короткий адрес не меняется', () {
      expect(formatAddressForCell('0x1234', 2.0), '0x1234');
      expect(formatAddressForCell('short', 1.0), 'short');
    });

    test('длинный адрес с 0x сокращается как 6 + 4', () {
      expect(formatAddressForCell(longAddress, 1.0), '0x123456…5678');
    });

    test('при textScaleFactor >= 1.6 сокращается как 4 + 4', () {
      expect(formatAddressForCell(longAddress, 2.0), '0x1234…5678');
    });

    test('граница 1.6 включительно даёт вариант 4 + 4', () {
      expect(formatAddressForCell(longAddress, 1.6), '0x1234…5678');
      expect(formatAddressForCell(longAddress, 1.59), '0x123456…5678');
    });

    test('адрес без 0x тоже сокращается', () {
      expect(
        formatAddressForCell('1234567890abcdef1234567890', 1.0),
        '123456…7890',
      );
      expect(
        formatAddressForCell('1234567890abcdef1234567890', 2.0),
        '1234…7890',
      );
    });

    test('префикс 0x не теряется', () {
      expect(formatAddressForCell(longAddress, 1.0), startsWith('0x'));
      expect(formatAddressForCell(longAddress, 2.0), startsWith('0x'));
      expect(formatAddressForCell('0x1234', 1.0), startsWith('0x'));
    });

    test('порог 12 символов основной части — включительно', () {
      // Основная часть ровно 12 символов → адрес возвращается целиком.
      expect(
        formatAddressForCell('0x123456789012', 1.0),
        '0x123456789012',
      );

      // 13 символов → уже сокращаем.
      expect(
        formatAddressForCell('0x1234567890123', 1.0),
        '0x123456…0123',
      );
    });
  });
}
