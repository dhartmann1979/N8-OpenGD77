// Vergleich mit dem Rust-Kern: dieselben Eingaben müssen bitgleiche Ergebnisse liefern.
// Seit v0.11.0 (Betriebsart-Marker "AF"/"FK", Freifunk-Modus ohne „nur Empfang“) sind die Codeplug-Hashes neu erzeugt.
// Vergleichsdaten: cargo test -p n8gd77-core --test golden -- --ignored
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:n8gd77/n8gd77.dart';
import 'package:test/test.dart';

final dir = 'test/golden';
final hashes = Map<String, String>.from(jsonDecode(File('$dir/hashes.json').readAsStringSync()));
String sha(List<int> b) => sha256.convert(b).toString();

Uint8List image() => Uint8List.fromList(List.generate(0x1234, (i) => (i * 13 + 7) & 0xFF));
Uint8List stmPlain() {
  final p = Uint8List.fromList(List.generate(0x5432, (i) => i % 251));
  p.setRange(0, 4, [0x00, 0x00, 0x02, 0x20]);
  p.setRange(4, 8, [0xC1, 0xC1, 0x00, 0x08]);
  return p;
}

void main() {
  final cp = Codeplug.fromJson(jsonDecode(File('$dir/codeplug.json').readAsStringSync()));

  test('Codeplug schreiben ist bitgleich', () {
    for (final ff in [false, true]) {
      final img = blankCodeplug();
      cp.apply(img, ff);
      expect(sha(img), hashes['codeplug_ff${ff ? 1 : 0}.g77'], reason: 'Freifunk $ff');
      final back = Codeplug.parse(img)!;
      expect(back.zones, cp.zones);
      expect(back.contacts, cp.contacts);
    }
  });

  test('SGL-Dateien sind bitgleich', () {
    const names = {Radio.gd77: 'Gd77', Radio.gd77s: 'Gd77s', Radio.dm1801: 'Dm1801', Radio.rd5r: 'Rd5r'};
    for (final r in Radio.values) {
      final f = buildSglFile(r, image());
      expect(sha(f), hashes['sgl_${names[r]}.sgl'], reason: r.name);
      final c = parseSgl(f);
      expect(c.encodeKey, r.ids.encodeKey);
      expect(decryptPayload(c.payload, r.ids.sglShift).sublist(0, 0x1234), image());
    }
  });

  test('TYT-Container sind bitgleich', () {
    const names = {StmRadio.dm1701: 'Dm1701', StmRadio.mdUv380: 'MdUv380', StmRadio.md9600: 'Md9600', StmRadio.md380: 'Md380'};
    for (final r in StmRadio.values) {
      final w = wrapStm(r, stmPlain());
      expect(sha(w), hashes['tyt_${names[r]}.bin'], reason: r.name);
      final a = prepareStm(stmPlain(), r), b = prepareStm(w, r);
      expect(a.regions.single.data, b.regions.single.data);
    }
  });

  test('DMR-ID-Datenbank ist bitgleich', () {
    final ids = parseDmrIdCsv(
        'RADIO_ID,CALLSIGN,FIRST_NAME\n2621234,dl1abc,Daniel Hans\n1234567,"N0CALL","Joe, Jr"\n2653379,EGGE01,Daniel\n');
    expect(buildDmrIds(ids, 16, []).$1, File('$dir/dmrid16.bin').readAsBytesSync());
    expect(buildDmrIds(ids, 8, ['262']).$1, File('$dir/dmrid8.bin').readAsBytesSync());
  });

  test('CSV und qdmr sind gleich', () {
    expect(channelsToCsv(cp), File('$dir/channels.csv').readAsStringSync());
    expect(toQdmrYaml(cp, false), File('$dir/qdmr.yaml').readAsStringSync());
    expect(toQdmrYaml(cp, true), File('$dir/qdmr_ff.yaml').readAsStringSync());
    final (back, notes) = channelsFromCsv(channelsToCsv(cp), cp);
    expect(notes, isEmpty);
    // „In Zone überspringen“ steht nicht in der CSV (wie im Rust-Kern)
    expect(back, [for (final c in cp.channels) c.copy()..skipZone = false]);
  });
}
