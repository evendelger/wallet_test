import 'dart:developer' as developer;

import 'package:dio/dio.dart';

import 'package:wallet_test/core/errors/app_exception.dart';
import 'package:wallet_test/core/network/api_client.dart';
import 'package:wallet_test/core/utils/redact.dart';
import 'package:wallet_test/features/transfers/transfer.dart';
import 'package:wallet_test/features/transfers/transfer_repository.dart';

class TransferStatusSyncService {
  TransferStatusSyncService({
    required ApiClient api,
    required ITransferRepository repository,
    List<Duration> retryDelays = defaultRetryDelays,
  })  : _api = api,
        _repository = repository,
        _retryDelays = retryDelays;

  /// Задержки между попытками: попытка 1 - 200ms - попытка 2 - 500ms - попытка 3.
  /// Вынесены в параметр конструктора, чтобы тесты не ждали 700ms.
  static const defaultRetryDelays = <Duration>[
    Duration(milliseconds: 200),
    Duration(milliseconds: 500),
  ];

  static const _retriableStatuses = <int>{408, 429, 503};

  static const _retriableTypes = <DioExceptionType>{
    DioExceptionType.connectionTimeout,
    DioExceptionType.connectionError,
    DioExceptionType.receiveTimeout,
    DioExceptionType.sendTimeout,
  };

  final ApiClient _api;
  final ITransferRepository _repository;
  final List<Duration> _retryDelays;

  /// Тянет статус перевода с бэкенда и сохраняет его локально.
  ///
  /// Ретраи локальны для этого метода: глобальный интерцептор повторял бы
  /// и запросы других сервисов, включая неретраибельные 401/500.
  ///
  /// Бросает [CancelException] при отмене и [TransferSyncException] в остальных
  /// случаях. В локальную БД пишем только после успешного 200.
  Future<TransferStatus> sync(
    Transfer transfer, {
    CancelToken? cancelToken,
  }) async {
    // Ключ считаем один раз на весь цикл: он должен быть одинаковым
    // для всех попыток одного и того же network + txHash.
    final idempotencyKey =
        '${transfer.network.toLowerCase()}:${transfer.txHash}';

    final maxAttempts = _retryDelays.length + 1;

    for (var attempt = 1;; attempt++) {
      _throwIfCancelled(cancelToken);

      try {
        final response = await _api.dio.get<dynamic>(
          '/v1/transfers/${transfer.txHash}/status',
          options: Options(
            headers: <String, String>{'Idempotency-Key': idempotencyKey},
          ),
          cancelToken: cancelToken,
        );

        _log(transfer, attempt, response.statusCode);

        return await _applyStatus(transfer, _readStatus(response.data));
      } on DioException catch (error) {
        if (error.type == DioExceptionType.cancel) {
          throw const CancelException();
        }

        _log(transfer, attempt, error.response?.statusCode);

        if (attempt >= maxAttempts || !_isRetriable(error)) {
          throw _asSyncException(error);
        }

        await Future<void>.delayed(_retryDelays[attempt - 1]);
      }
    }
  }

  Future<TransferStatus> _applyStatus(
    Transfer transfer,
    TransferStatus status,
  ) async {
    try {
      await _repository.applyStatus(transfer, status, DateTime.now());
    } on Object {
      throw const TransferSyncException(code: 'localPersistenceFailed');
    }

    return status;
  }

  TransferStatus _readStatus(dynamic data) {
    if (data is Map && data['status'] is String) {
      return TransferStatus.fromName(data['status'] as String);
    }

    return TransferStatus.unknown;
  }

  bool _isRetriable(DioException error) {
    final statusCode = error.response?.statusCode;

    if (statusCode != null) {
      return _retriableStatuses.contains(statusCode);
    }

    return _retriableTypes.contains(error.type);
  }

  TransferSyncException _asSyncException(DioException error) {
    final statusCode = error.response?.statusCode;

    final code = switch (statusCode) {
      401 => 'unauthorized',
      404 => 'notFound',
      409 => 'conflict',
      408 || 429 => 'rateLimited',
      503 => 'serverUnavailable',
      500 => 'internal',
      // Остальные статусы (400, 402, 403, 422, ...) в ТЗ не перечислены.
      null => _retriableTypes.contains(error.type) ? 'network' : 'unknown',
      _ => 'unknown',
    };

    return TransferSyncException(
      code: code,
      message: statusCode == null ? error.type.name : 'http $statusCode',
    );
  }

  void _throwIfCancelled(CancelToken? cancelToken) {
    if (cancelToken != null && cancelToken.isCancelled) {
      throw const CancelException();
    }
  }

  /// В лог идут только имя операции, сеть, урезанный хеш, номер попытки
  /// и код ответа. Тело ответа, заголовки, memo/privateNote/raw - никогда.
  void _log(Transfer transfer, int attempt, int? statusCode) {
    developer.log(
      'transferStatusSync network=${transfer.network} '
      'tx=${redactIdentifier(transfer.txHash)} '
      'attempt=$attempt/${_retryDelays.length + 1} '
      'status=${statusCode ?? '-'}',
      name: 'transfers',
    );
  }
}
