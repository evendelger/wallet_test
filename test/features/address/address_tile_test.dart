import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'package:wallet_test/core/dev_stubs/in_memory_address_repository.dart';
import 'package:wallet_test/core/theme/app_tokens.dart';
import 'package:wallet_test/features/address/address_repository.dart';
import 'package:wallet_test/features/address/address_tile.dart';
import 'package:wallet_test/features/address/address_tile_bloc.dart';

import '../../helpers/test_get_it.dart';

const _address = '0x1234567890abcdef1234567890abcdef12345678';
const _network = 'Ethereum';

InMemoryAddressRepository _repository() =>
    GetIt.instance<IAddressRepository>() as InMemoryAddressRepository;

/// `AddressTileBloc` зарегистрирован фабрикой, поэтому получить тот же инстанс,
/// что взял виджет, можно только через перерегистрацию фабрики со сборщиком.
List<AddressTileBloc> _trackCreatedBlocs() {
  final created = <AddressTileBloc>[];

  GetIt.instance.unregister<AddressTileBloc>();
  GetIt.instance.registerFactory<AddressTileBloc>(() {
    final bloc = AddressTileBloc(
      repository: GetIt.instance<IAddressRepository>(),
    );
    created.add(bloc);

    return bloc;
  });

  return created;
}

/// `Bloc.close()` асинхронный и в fake-async зоне widget-теста не завершается
/// (закрытие event-контроллера требует реального event loop), поэтому после
/// размонтирования виджета прокручиваем настоящий цикл событий.
Future<void> _settleClose(WidgetTester tester) {
  return tester.runAsync(() => Future<void>.delayed(Duration.zero));
}

Widget _app({double textScaleFactor = 1.0}) {
  return MediaQuery(
    data: MediaQueryData(
      textScaler: TextScaler.linear(textScaleFactor),
    ),
    child: const MaterialApp(
      home: Scaffold(
        body: AddressTile(
          address: _address,
          network: _network,
        ),
      ),
    ),
  );
}

void main() {
  group('AddressTile', () {
    testWidgets('виджет рендерится', (tester) async {
      await testWithGetIt(() async {
        await tester.pumpWidget(_app());

        expect(find.text(_network), findsOneWidget);
        expect(find.text('0x123456…5678'), findsOneWidget);
        expect(find.byIcon(Icons.copy), findsOneWidget);

        final size = tester.getSize(find.byType(AddressTile));
        expect(size.height, AppTokens.cellHeight);
      });
    });

    testWidgets('нет overflow при textScaleFactor: 2.0', (tester) async {
      await testWithGetIt(() async {
        await tester.pumpWidget(_app(textScaleFactor: 2.0));

        expect(tester.takeException(), isNull);
        // Формат считается по неклампленному масштабу → вариант «4 + 4».
        expect(find.text('0x1234…5678'), findsOneWidget);
      });
    });

    testWidgets('по нажатию вызывается IAddressRepository.copyAddress',
        (tester) async {
      await testWithGetIt(() async {
        final repository = _repository();

        await tester.pumpWidget(_app());
        await tester.tap(find.byType(IconButton));
        await tester.pumpAndSettle();

        expect(repository.copyCalls, 1);
        expect(repository.lastAddress, _address);
      });
    });

    testWidgets('при успехе показывается copied state', (tester) async {
      await testWithGetIt(() async {
        await tester.pumpWidget(_app());
        await tester.tap(find.byType(IconButton));
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.check), findsOneWidget);
        expect(find.byIcon(Icons.copy), findsNothing);

        final icon = tester.widget<Icon>(find.byIcon(Icons.check));
        expect(icon.color, AppTokens.success);
      });
    });

    testWidgets('при ошибке показывается error state', (tester) async {
      await testWithGetIt(() async {
        _repository().shouldFail = true;

        await tester.pumpWidget(_app());
        await tester.tap(find.byType(IconButton));
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.error_outline), findsOneWidget);

        final icon = tester.widget<Icon>(find.byIcon(Icons.error_outline));
        expect(icon.color, AppTokens.danger);
      });
    });

    testWidgets('после 1500ms состояние сбрасывается', (tester) async {
      await testWithGetIt(() async {
        await tester.pumpWidget(_app());
        await tester.tap(find.byType(IconButton));
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.check), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 1500));
        await tester.pump();

        expect(find.byIcon(Icons.copy), findsOneWidget);
        expect(find.byIcon(Icons.check), findsNothing);
      });
    });

    testWidgets('BLoC берётся из GetIt и закрыт после dispose', (tester) async {
      await testWithGetIt(() async {
        final created = _trackCreatedBlocs();

        await tester.pumpWidget(_app());

        expect(created, hasLength(1));
        expect(created.single.isClosed, isFalse);

        await tester.pumpWidget(const SizedBox());
        await _settleClose(tester);

        expect(created.single.isClosed, isTrue);
      });
    });

    testWidgets('таймер сброса не переживает close()', (tester) async {
      await testWithGetIt(() async {
        final created = _trackCreatedBlocs();

        await tester.pumpWidget(_app());
        await tester.tap(find.byType(IconButton));
        await tester.pumpAndSettle();

        await tester.pumpWidget(const SizedBox());
        await _settleClose(tester);
        await tester.pump(const Duration(milliseconds: 1500));

        expect(created.single.isClosed, isTrue);
        expect(tester.takeException(), isNull);
      });
    });
  });
}
