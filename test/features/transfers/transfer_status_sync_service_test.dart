import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:wallet_test/core/dev_stubs/in_memory_transfer_repository.dart';
import 'package:wallet_test/core/errors/app_exception.dart';
import 'package:wallet_test/core/network/api_client.dart';
import 'package:wallet_test/features/transfers/transfer.dart';
import 'package:wallet_test/features/transfers/transfer_status_sync_service.dart';

import '../../fakes/fake_http_client_adapter.dart';

void main() {
  const transfer = Transfer(
    id: 'tr_1',
    network: 'Ethereum',
    txHash: '0x1234abcd',
    memo: 'секрет',
    privateNote: 'тоже секрет',
  );

  late InMemoryTransferRepository repository;

  setUp(() {
    repository = InMemoryTransferRepository();
  });

  // Задержки обнуляем, иначе каждый тест с ретраем ждёт 700ms.
  TransferStatusSyncService buildService(
    FakeHttpClientAdapter adapter, {
    List<Duration> retryDelays = const [Duration.zero, Duration.zero],
  }) {
    final dio = Dio()..httpClientAdapter = adapter;

    return TransferStatusSyncService(
      api: ApiClient(dio: dio),
      repository: repository,
      retryDelays: retryDelays,
    );
  }

  test('429, затем 200: два вызова, одна запись в БД, confirmed', () async {
    final adapter = FakeHttpClientAdapter([
      HttpOutcome(429),
      HttpOutcome(200, {'status': 'confirmed'}),
    ]);

    final status = await buildService(adapter).sync(transfer);

    expect(status, TransferStatus.confirmed);
    expect(adapter.calls.length, 2);
    expect(repository.applyCalls, 1);
    expect(repository.lastStatus, TransferStatus.confirmed);
  });

  test('401 не ретраится и не пишет в БД', () async {
    final adapter = FakeHttpClientAdapter([HttpOutcome(401)]);

    await expectLater(
      buildService(adapter).sync(transfer),
      throwsA(
        isA<TransferSyncException>().having((e) => e.code, 'code', 'unauthorized'),
      ),
    );

    expect(adapter.calls.length, 1);
    expect(repository.applyCalls, 0);
  });

  test('500 не ретраится, код internal', () async {
    final adapter = FakeHttpClientAdapter([HttpOutcome(500)]);

    await expectLater(
      buildService(adapter).sync(transfer),
      throwsA(
        isA<TransferSyncException>().having((e) => e.code, 'code', 'internal'),
      ),
    );

    expect(adapter.calls.length, 1);
    expect(repository.applyCalls, 0);
  });

  test('три 429 подряд: ровно 3 вызова, код rateLimited', () async {
    final adapter = FakeHttpClientAdapter([
      HttpOutcome(429),
      HttpOutcome(429),
      HttpOutcome(429),
    ]);

    await expectLater(
      buildService(adapter).sync(transfer),
      throwsA(
        isA<TransferSyncException>().having((e) => e.code, 'code', 'rateLimited'),
      ),
    );

    expect(adapter.calls.length, 3);
    expect(repository.applyCalls, 0);
  });

  test('200 при упавшей БД: localPersistenceFailed вместо успеха', () async {
    final adapter = FakeHttpClientAdapter([
      HttpOutcome(200, {'status': 'confirmed'}),
    ]);
    repository.shouldFail = true;

    await expectLater(
      buildService(adapter).sync(transfer),
      throwsA(
        isA<TransferSyncException>()
            .having((e) => e.code, 'code', 'localPersistenceFailed'),
      ),
    );

    expect(adapter.calls.length, 1);
    expect(repository.applyCalls, 1);
    expect(repository.lastStatus, isNull);
  });

  test('Idempotency-Key: сеть в нижнем регистре, хеш как есть', () async {
    final adapter = FakeHttpClientAdapter([
      HttpOutcome(429),
      HttpOutcome(200, {'status': 'confirmed'}),
    ]);

    await buildService(adapter).sync(transfer);

    expect(
      adapter.calls.first.headers['Idempotency-Key'],
      'ethereum:0x1234abcd',
    );

    // Ключ не меняется от попытки к попытке.
    expect(
      adapter.calls.last.headers['Idempotency-Key'],
      'ethereum:0x1234abcd',
    );

    expect(adapter.calls.first.method, 'GET');
    expect(adapter.calls.first.path, '/v1/transfers/0x1234abcd/status');
  });

  test('503 ретраится, третья попытка успешна', () async {
    final adapter = FakeHttpClientAdapter([
      HttpOutcome(503),
      HttpOutcome(503),
      HttpOutcome(200, {'status': 'pending'}),
    ]);

    final status = await buildService(adapter).sync(transfer);

    expect(status, TransferStatus.pending);
    expect(adapter.calls.length, 3);
    expect(repository.applyCalls, 1);
  });

  test('404 отдаёт notFound за одну попытку', () async {
    final adapter = FakeHttpClientAdapter([HttpOutcome(404)]);

    await expectLater(
      buildService(adapter).sync(transfer),
      throwsA(
        isA<TransferSyncException>().having((e) => e.code, 'code', 'notFound'),
      ),
    );

    expect(adapter.calls.length, 1);
  });

  test('заранее отменённый токен: ни запроса, ни записи в БД', () async {
    final adapter = FakeHttpClientAdapter([
      HttpOutcome(200, {'status': 'confirmed'}),
    ]);

    await expectLater(
      buildService(adapter).sync(transfer, cancelToken: CancelToken()..cancel()),
      throwsA(isA<CancelException>()),
    );

    expect(adapter.calls, isEmpty);
    expect(repository.applyCalls, 0);
  });

  test('отмена во время паузы между попытками прерывает ретрай', () async {
    final adapter = FakeHttpClientAdapter([
      HttpOutcome(429),
      HttpOutcome(200, {'status': 'confirmed'}),
    ]);

    final service = buildService(
      adapter,
      retryDelays: const [Duration(milliseconds: 60), Duration.zero],
    );

    final cancelToken = CancelToken();
    final future = service.sync(transfer, cancelToken: cancelToken);

    await Future<void>.delayed(const Duration(milliseconds: 10));
    cancelToken.cancel();

    await expectLater(future, throwsA(isA<CancelException>()));

    expect(adapter.calls.length, 1);
    expect(repository.applyCalls, 0);
  });

  test('неизвестный статус в теле ответа мапится в unknown', () async {
    final adapter = FakeHttpClientAdapter([
      HttpOutcome(200, {'status': 'in_flight'}),
    ]);

    final status = await buildService(adapter).sync(transfer);

    expect(status, TransferStatus.unknown);
    expect(repository.applyCalls, 1);
  });
}
