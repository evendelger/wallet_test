# wallet_test

Решение тестового задания: `AddressTile`, `TransferStatusSyncService`, auth-redirect и `CardIssuePage`.

Новых зависимостей не добавлял, `pubspec.yaml` не трогал.

## Запуск

```bash
flutter pub get
flutter analyze   # 0 issues
flutter test      # 43 теста
flutter run
```

Приложение стартует на `/wallet`. В AppBar две отладочные кнопки — переключение масштаба
текста и «уронить копирование»; вторая появляется только когда в GetIt лежит dev-стаб
репозитория. Ими снят скринкаст.

## Демо

`media/screen-record.mov` (11 c): обычный масштаб → copied → крупный масштаб → error.

## Состояние seed-репо

Репозиторий не собирался на Flutter 3.29 / Dart 3.7: у обоих блоков не передан initial state,
в `get_it 7` нет `allowFactoryRetrieval`, `HttpClientAdapter` с dio 5 нельзя наследовать,
у `GetIt` вместо `unregisterAll()` — `reset()`, `Bloc.add` возвращает `void`, а его ждали через
`await`. Всё это в первом коммите `fix: make seed repo compile`, чтобы коммиты по заданиям
читались отдельно. Там же `HttpOutcome.body` стал позиционным опциональным параметром — иначе
пример сборки сервиса из задания не компилируется дословно.

## Решения и допущения

- Порог в 12 символов считаю по основной части адреса, без префикса `0x`, и в этом случае
  возвращаю исходную строку целиком, а не пересобранную.
- Внутри ячейки масштаб текста клампится до 1.6: две строки при 2.0 не влезают в фиксированную
  высоту `AppTokens.cellHeight`. Сокращение адреса при этом считается по реальному масштабу,
  так что при 2.0 остаётся вариант «4 + 4», как просит задание.
- HTTP-статусы, которых нет в списке задания (400, 402, 403, 422), маппятся в `unknown`;
  сетевые ошибки после исчерпания попыток — в `network`.
- Задержки ретраев вынесены в параметр конструктора со значением по умолчанию `[200ms, 500ms]`,
  чтобы тесты не ждали 700 мс на каждый кейс. Сборка сервиса из задания от этого не меняется.
- Ретрай живёт внутри сервиса, а не в интерцепторе: глобальный повторял бы и чужие запросы,
  включая 401 и 500.
- Логирую через `log()` из `dart:developer`: сеть, укороченный `txHash`, номер попытки и код
  ответа. Тела ответа, заголовков и `memo`/`privateNote`/`raw` в логах нет.
- Авторизованный на `/onboarding` вообще без `next` уезжает на `/cards` — в задании описаны
  только пустой, битый и внешний `next`, но держать такого пользователя на онбординге незачем.
- `next` считается внешним, если у него есть схема или authority (`//evil.com` иначе
  распарсился бы как путь), и небезопасным, если путь вне `/cards` (ловушка `/cardsfoo`).
- `AuthChangeNotifier` по сигнатуре требует готовый `GoRouter`, поэтому создаётся после роутера
  и сам зовёт `refresh()`, а не передаётся в `refreshListenable`.
- `ios/`, `.metadata` и `pubspec.lock` не коммичу: они сгенерированы локально, чтобы запустить
  демо, в seed-репо их нет.

## Тесты

```text
test/features/address/address_display_test.dart          формула сокращения и границы
test/features/address/address_tile_test.dart             рендер, overflow при 2.0, copy/copied/error,
                                                         сброс через 1500 мс, закрытие блока
test/features/transfers/transfer_status_sync_service_test.dart
                                                         ретраи, коды ошибок, порядок с БД, отмена,
                                                         Idempotency-Key
test/features/router/cards_auth_redirect_test.dart       все ветки guard'а
test/features/router/app_router_test.dart                redirect в собранном роутере и deep link
                                                         после signIn
test/features/cards/card_issue_page_test.dart            GetIt для блока и issuer, dispose
```
