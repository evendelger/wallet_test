import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'package:wallet_test/features/auth/auth_repository.dart';
import 'package:wallet_test/features/cards/card_issue_page.dart';
import 'package:wallet_test/features/router/app_router.dart';

import '../../helpers/test_get_it.dart';

Future<void> _pumpApp(WidgetTester tester, AppRouter appRouter) {
  return tester.pumpWidget(
    MaterialApp.router(
      routerConfig: appRouter.router,
    ),
  );
}

void main() {
  group('AppRouter', () {
    testWidgets('неавторизованного с /cards уводит на онбординг',
        (tester) async {
      await testWithGetIt(() async {
        final appRouter = GetIt.instance<AppRouter>();

        await _pumpApp(tester, appRouter);
        appRouter.router.go('/cards');
        await tester.pumpAndSettle();

        expect(find.text('Onboarding'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
      });
    });

    testWidgets('после signIn deep link не теряется', (tester) async {
      await testWithGetIt(() async {
        final auth = GetIt.instance<IAuthRepository>();
        final appRouter = GetIt.instance<AppRouter>();

        await _pumpApp(tester, appRouter);
        appRouter.router.go('/cards/card_1/issue?step=2');
        await tester.pumpAndSettle();

        expect(find.text('Onboarding'), findsOneWidget);

        await auth.signIn();
        await tester.pumpAndSettle();

        expect(find.byType(CardIssuePage), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
      });
    });
  });
}
