/// Форматирует адрес для показа в одну строку внутри ячейки списка.
///
/// Правила:
/// - префикс `0x` (строго в нижнем регистре) сохраняется и не участвует
///   в подсчёте длины основной части;
/// - если основная часть не длиннее 12 символов, возвращается исходная строка
///   целиком (без пересборки);
/// - иначе показываются первые `head` символов основной части, символ `…`
///   и последние 4 символа основной части, где `head` равен 6 при
///   `textScaleFactor < 1.6` и 4 при `textScaleFactor >= 1.6`.
///
/// Функция чистая: не обращается к `BuildContext`/`MediaQuery`
/// и не имеет побочных эффектов.
String formatAddressForCell(String address, double textScaleFactor) {
  const prefix = '0x';
  const bodyThreshold = 12;
  const tailLength = 4;

  final hasPrefix = address.startsWith(prefix);
  final body = hasPrefix ? address.substring(prefix.length) : address;

  if (body.length <= bodyThreshold) {
    return address;
  }

  final headLength = textScaleFactor >= 1.6 ? 4 : 6;

  final head = body.substring(0, headLength);
  final tail = body.substring(body.length - tailLength);

  return '${hasPrefix ? prefix : ''}$head…$tail';
}
