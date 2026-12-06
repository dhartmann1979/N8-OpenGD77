import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:n8gd77/n8gd77.dart';
import 'package:test/test.dart';

const _html = '''<html><body><form><input name="q" value="JO41OR"></form>
<table class="table">
<thead><tr><th>Rufzeichen</th><th>RX (MHz)</th><th>TX (MHz)</th><th>Mode</th><th>QTH</th><th>Locator</th><th>Entfernung (km)</th><th>Karte</th></tr></thead>
<tbody>
<tr><td><a href="detail.php?callsign=DB0HX">DB0HX</a></td><td><a href="?qrg=431.68750">431.68750</a></td><td>439.28750</td><td>FM</td><td>H&ouml;xter</td><td>JO41QS</td><td>11.8</td><td><a href="#">Karte</a></td></tr>
<tr><td><a href="detail.php?callsign=DB0HX">DB0HX</a></td><td>430.41250</td><td>439.81250</td><td>DMR</td><td>H&#246;xter</td><td>JO41QS</td><td>11.8</td><td></td></tr>
<tr><td>DB0KX</td><td>438.2000</td><td>438.2000</td><td>C4FM</td><td>K&ouml;terberg</td><td>JO41PU</td><td>16.2</td><td></td></tr>
<tr><td>db0ktb</td><td>145,000</td><td>145,600</td><td>fm</td><td>K&ouml;terberg</td><td>JO41PU</td><td>16,2</td><td></td></tr>
</tbody></table></body></html>''';

void main() {
  test('Umkreissuche: nur FM/DMR, Ein-/Ausgabe richtig herum', () {
    final l = parseRepeatermapSearch(_html);
    expect(l.length, 3);
    final fm = l[0];
    expect(fm.callsign, 'DB0HX');
    expect(fm.rxHz, 439287500); // Gerät empfängt die Relais-Ausgabe
    expect(fm.txHz, 431687500); // und sendet auf die Eingabe
    expect(fm.mode, 'fm');
    expect(fm.city, 'Höxter');
    expect(fm.distanceKm, 11.8);
    expect(fm.lat, closeTo(51.77, 0.05));
    expect(fm.lon, closeTo(9.38, 0.05));
    expect(l[1].mode, 'dmr');
    expect(l[1].city, 'Höxter');
    expect(l[1].colorCode, 1);
    expect(l[2].callsign, 'DB0KTB');
    expect(l[2].rxHz, 145600000);
    expect(l[2].distanceKm, 16.2);
  });

  test('Seite ohne Tabelle ist ein Fehler', () {
    expect(() => parseRepeatermapSearch('<html>Fehler</html>'), throwsA(isA<N8Exception>()));
  });

  test('Abruf nach Locator ersetzt die repeatermap.de-Liste', () async {
    final s = Store.inMemory();
    Uri? asked;
    final c = MockClient((r) async {
      asked = r.url;
      return http.Response.bytes(_html.codeUnits, 200, headers: {'content-type': 'text/html; charset=utf-8'});
    });
    expect(await fetchRepeatermapLocator(s, 'jo41or', client: c), 3);
    expect(asked.toString(), 'https://repeatermap.de/search.php?q=JO41OR');
    expect(s.repeaterSources(), [('repeatermap.de', 3)]);
    expect(() => fetchRepeatermapLocator(s, 'XYZ', client: c), throwsA(isA<N8Exception>()));
    // gespeicherte Suchseite als Datei
    final (n, _) = s.importRepeatermapFile(_html);
    expect(n, 3);
  });

  test('Aktualisieren ohne Schlüssel nutzt den Locator', () async {
    final s = Store.inMemory()..setSetting('locator', 'JO41OR');
    final urls = <String>[];
    final c = MockClient((r) async {
      urls.add(r.url.toString());
      if (r.url.host == 'repeatermap.de') return http.Response.bytes(_html.codeUnits, 200);
      return http.Response('', 404);
    });
    final rep = await updateAll(s, client: c);
    expect(urls, contains('https://repeatermap.de/search.php?q=JO41OR'));
    expect(rep.firstWhere((r) => r.name.contains('repeatermap')).count, 3);
  });
}
