/// 解析 UTF-8 CSV 文字（可含 BOM、CRLF 和引號內的換行）。
List<List<String>> parseArcadeCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var quoted = false;
  var closedQuote = false;

  void finishField() {
    row.add(field.toString());
    field.clear();
    closedQuote = false;
  }

  void finishRow() {
    finishField();
    rows.add(row);
    row = [];
  }

  for (var i = text.startsWith('\uFEFF') ? 1 : 0; i < text.length; i++) {
    final char = text[i];
    if (quoted) {
      if (char != '"') {
        field.write(char);
      } else if (i + 1 < text.length && text[i + 1] == '"') {
        field.write('"');
        i++;
      } else {
        quoted = false;
        closedQuote = true;
      }
      continue;
    }
    switch (char) {
      case ',':
        finishField();
      case '\r' || '\n':
        finishRow();
        if (char == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      case '"' when !closedQuote && field.isEmpty:
        quoted = true;
      default:
        if (closedQuote || char == '"') {
          throw FormatException('CSV 第 ${rows.length + 1} 筆的引號格式錯誤');
        }
        field.write(char);
    }
  }
  if (quoted) throw const FormatException('CSV 有未關閉的引號');
  if (closedQuote || field.isNotEmpty || row.isNotEmpty) finishRow();
  return rows;
}
