import 'package:flutter_test/flutter_test.dart';

import 'package:wallet_test/features/router/cards_auth_redirect.dart';

void main() {
  group('cards_auth_redirect', () {
    test('не авторизован на /cards/... → уходит на онбординг с next', () {
      final redirect = cardsAuthRedirect(
        Uri.parse('/cards/card_1/issue?step=2'),
        false,
      );

      expect(redirect, '/onboarding?next=%2Fcards%2Fcard_1%2Fissue%3Fstep%3D2');
    });

    test('авторизован на /onboarding → возвращается на next', () {
      final redirect = cardsAuthRedirect(
        Uri.parse('/onboarding?next=%2Fcards%2Fcard_1%2Fissue%3Fstep%3D2'),
        true,
      );

      expect(redirect, '/cards/card_1/issue?step=2');
    });

    test('внешний next игнорируется', () {
      final redirect = cardsAuthRedirect(
        Uri.parse('/onboarding?next=https%3A%2F%2Fevil.com'),
        true,
      );

      expect(redirect, '/cards');
    });

    test('не авторизован на /onboarding → null, чтобы не было loop', () {
      expect(cardsAuthRedirect(Uri.parse('/onboarding'), false), isNull);
    });

    test('авторизован на /cards → null', () {
      expect(cardsAuthRedirect(Uri.parse('/cards'), true), isNull);
    });

    test('protocol-relative next игнорируется', () {
      final redirect = cardsAuthRedirect(
        Uri.parse('/onboarding?next=%2F%2Fevil.com'),
        true,
      );

      expect(redirect, '/cards');
    });

    test('next вне раздела /cards игнорируется', () {
      for (final next in ['%2Fcardsfoo', '%2Fwallet', '']) {
        final redirect = cardsAuthRedirect(
          Uri.parse('/onboarding?next=$next'),
          true,
        );

        expect(redirect, '/cards', reason: 'next=$next');
      }
    });

    test('авторизован на /onboarding без next → /cards', () {
      expect(cardsAuthRedirect(Uri.parse('/onboarding'), true), '/cards');
    });

    test('/wallet не трогаем ни при каком auth', () {
      expect(cardsAuthRedirect(Uri.parse('/wallet'), false), isNull);
      expect(cardsAuthRedirect(Uri.parse('/wallet'), true), isNull);
    });

    test('не авторизован на /cards без query → next без «?»', () {
      expect(
        cardsAuthRedirect(Uri.parse('/cards'), false),
        '/onboarding?next=%2Fcards',
      );
    });
  });
}
