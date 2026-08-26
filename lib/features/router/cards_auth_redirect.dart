const _onboardingPath = '/onboarding';
const _cardsPath = '/cards';

/// Guard раздела `/cards` для верхнеуровневого `redirect` в `GoRouter`.
///
/// Правила:
/// - неавторизованный на `/cards` или `/cards/...` уходит на
///   `/onboarding?next=<location>`, где `location` — путь вместе с query,
///   закодированный через [Uri.encodeComponent];
/// - авторизованный на `/onboarding` возвращается на `next`, если тот ведёт
///   внутрь `/cards` и не содержит схемы/хоста; иначе — на `/cards`;
/// - во всех остальных случаях `null`.
///
/// Отсутствующий `next` у авторизованного на `/onboarding` в ТЗ не описан
/// (сказано только про пустой, битый и внешний). Трактуем как пустой:
/// держать авторизованного на онбординге незачем.
///
/// Функция чистая: ни GetIt, ни `BuildContext` внутри.
String? cardsAuthRedirect(Uri uri, bool isAuthed) {
  if (!isAuthed) {
    if (!_isCardsPath(uri.path)) {
      return null;
    }

    final location = uri.hasQuery ? '${uri.path}?${uri.query}' : uri.path;

    return '$_onboardingPath?next=${Uri.encodeComponent(location)}';
  }

  if (uri.path == _onboardingPath) {
    return _safeNext(uri.queryParameters['next']) ?? _cardsPath;
  }

  return null;
}

bool _isCardsPath(String path) =>
    path == _cardsPath || path.startsWith('$_cardsPath/');

/// Возвращает `next`, если по нему безопасно редиректить, иначе `null`.
String? _safeNext(String? next) {
  if (next == null || next.isEmpty) {
    return null;
  }

  final Uri parsed;
  try {
    parsed = Uri.parse(next);
  } on FormatException {
    return null;
  }

  // Схема отсекает `https://evil.com`, authority — protocol-relative
  // `//evil.com`, который иначе распарсится как путь `/evil.com`.
  if (parsed.hasScheme || parsed.hasAuthority) {
    return null;
  }

  if (!_isCardsPath(parsed.path)) {
    return null;
  }

  return next;
}
