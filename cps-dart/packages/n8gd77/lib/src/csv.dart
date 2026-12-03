/// Eine CSV-Zeile zerlegen (Anführungszeichen, verdoppelte "" innerhalb).
List<String> splitCsvLine(String line, String sep) {
  final cols = <String>[];
  final cur = StringBuffer();
  var quoted = false;
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (c == '"' && quoted && i + 1 < line.length && line[i + 1] == '"') {
      cur.write('"');
      i++;
    } else if (c == '"') {
      quoted = !quoted;
    } else if (c == sep && !quoted) {
      cols.add(cur.toString());
      cur.clear();
    } else {
      cur.write(c);
    }
  }
  cols.add(cur.toString());
  return cols;
}
