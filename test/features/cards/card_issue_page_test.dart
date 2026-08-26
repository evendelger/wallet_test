import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'package:wallet_test/core/dev_stubs/dev_card_issuer.dart';
import 'package:wallet_test/features/cards/card_issue_bloc.dart';
import 'package:wallet_test/features/cards/card_issue_page.dart';
import 'package:wallet_test/features/cards/card_issuer.dart';

import '../../helpers/test_get_it.dart';

DevCardIssuer _issuer() => GetIt.instance<ICardIssuer>() as DevCardIssuer;

/// `CardIssueBloc` зарегистрирован фабрикой, поэтому получить тот же инстанс,
/// что взял виджет, можно только через перерегистрацию фабрики со сборщиком.
List<CardIssueBloc> _trackCreatedBlocs() {
  final created = <CardIssueBloc>[];

  GetIt.instance.unregister<CardIssueBloc>();
  GetIt.instance.registerFactory<CardIssueBloc>(() {
    final bloc = CardIssueBloc(issuer: GetIt.instance<ICardIssuer>());
    created.add(bloc);

    return bloc;
  });

  return created;
}

/// `Bloc.close()` асинхронный и в fake-async зоне widget-теста не завершается,
/// поэтому после размонтирования прокручиваем настоящий цикл событий.
Future<void> _settleClose(WidgetTester tester) {
  return tester.runAsync(() => Future<void>.delayed(Duration.zero));
}

Widget _app() {
  return const MaterialApp(
    home: CardIssuePage(cardId: 'card_1'),
  );
}

void main() {
  group('CardIssuePage', () {
    testWidgets('страница рендерится', (tester) async {
      await testWithGetIt(() async {
        await tester.pumpWidget(_app());

        expect(find.text('Issue card'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await _settleClose(tester);
      });
    });

    testWidgets('BLoC берётся из GetIt', (tester) async {
      await testWithGetIt(() async {
        final created = _trackCreatedBlocs();

        await tester.pumpWidget(_app());

        expect(created, hasLength(1));
        expect(created.single.isClosed, isFalse);

        await tester.pumpWidget(const SizedBox());
        await _settleClose(tester);
      });
    });

    testWidgets('ICardIssuer берётся из GetIt', (tester) async {
      await testWithGetIt(() async {
        final issuer = _issuer();
        issuer.issueShouldFail = true;

        await tester.pumpWidget(_app());
        await tester.tap(find.byType(ElevatedButton));
        await tester.pumpAndSettle();

        // Ошибку на экран мог принести только тот issuer, что лежит в GetIt:
        // виджет свой не создаёт.
        expect(find.text('issue_failed'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await _settleClose(tester);
      });
    });

    testWidgets('при dispose BLoC закрыт и cancelPending вызван один раз',
        (tester) async {
      await testWithGetIt(() async {
        final issuer = _issuer();
        final created = _trackCreatedBlocs();

        await tester.pumpWidget(_app());
        await tester.pumpWidget(const SizedBox());
        await _settleClose(tester);

        expect(created.single.isClosed, isTrue);
        expect(issuer.cancelCalls, 1);
      });
    });

    testWidgets('dispose во время выпуска карты не роняет тест',
        (tester) async {
      await testWithGetIt(() async {
        final issuer = _issuer();

        await tester.pumpWidget(_app());
        await tester.tap(find.byType(ElevatedButton));
        await tester.pump();

        await tester.pumpWidget(const SizedBox());
        await _settleClose(tester);
        await tester.pumpAndSettle();

        expect(issuer.cancelCalls, 1);
        expect(tester.takeException(), isNull);
      });
    });
  });
}
