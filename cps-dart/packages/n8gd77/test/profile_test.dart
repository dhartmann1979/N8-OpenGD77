import 'package:n8gd77/n8gd77.dart';
import 'package:test/test.dart';

void main() {
  test('Bandplan: CSV einlesen, exportieren, zurücksetzen', () {
    final s = Store.inMemory();
    final shipped = s.bands().length;
    expect(s.hasOwnBandplan, isFalse);
    final n = s.importBandplan('Name;von MHz;bis MHz;Senden;Hinweis\n'
        '2 m Simplex;145,2125;145,5875;afu;FM\n'
        'PMR;446,0;446,2;PMR;lizenzfrei\n'
        'Kaputt;x;y;afu;\n');
    expect(n, 2);
    expect(s.hasOwnBandplan, isTrue);
    expect(s.bands().map((b) => b.tx), ['afu', 'pmr446']);
    expect(s.bands().first.fromHz, 145212500);
    // Rundlauf über den Export
    final csv = bandplanToCsv(s.bands());
    expect(parseBandplan(csv).map((b) => b.toJson()), s.bands().map((b) => b.toJson()));
    s.resetBandplan();
    expect(s.hasOwnBandplan, isFalse);
    expect(s.bands().length, shipped);
  });

  test('RepeaterMap-Datei: JSON-Liste und Objekt', () {
    final s = Store.inMemory();
    final (n, _) = s.importRepeatermapFile('[{"call":"DB0ABC","mode":"FM","rx":145.075,"tx":145.675}]');
    expect(n, 1);
    final (m, _) = s.importRepeatermapFile('{"repeaters":[{"call":"DB0A","mode":"DMR","rx":438.4,"tx":430.8},'
        '{"call":"DB0B","mode":"FM","rx":439.0,"tx":431.4}]}');
    expect(m, 2);
    expect(s.repeaterSources(), [('repeatermap.de', 2)]);
  });

  test('Grundeinstellungen sichern und laden', () {
    final a = Store.inMemory();
    a.setSetting('base_callsign', 'DL1ABC');
    a.setSetting('base_dmr_id', '2621234');
    a.setSetting('base_mode', 'freifunk');
    a.setSetting('def_power', '5');
    a.setSetting('repeatermap_token', 'geheim');
    a.importBandplan('Name;von MHz;bis MHz;Senden;Hinweis\nTest;145,0;146,0;afu;\n');
    a.saveUserList('Treffen', [Preset(name: 'Treffen 1', rxHz: 145500000, txHz: 145500000)]);
    final json = exportProfile(a);
    expect(json.contains('geheim'), isFalse);

    final b = Store.inMemory();
    final r = importProfile(b, json);
    expect(r.settings, 4);
    expect(r.bands, 1);
    expect(r.lists, 1);
    expect(b.setting('base_callsign'), 'DL1ABC');
    expect(b.setting('def_power'), '5');
    expect(b.setting('repeatermap_token'), isNull);
    expect(b.bands().single.name, 'Test');
    expect(b.presets().where((p) => p.list == '${userListPrefix}Treffen').single.name, 'Treffen 1');
    expect(() => importProfile(b, '{"format":"anders"}'), throwsA(isA<N8Exception>()));
  });

  test('Betriebsart-Marker im Codeplug', () {
    final s = Store.inMemory();
    s.saveCodeplug(Codeplug(callsign: 'DL1ABC', dmrId: 2621234, channels: [
      Channel(number: 1, name: '2m', rxHz: 145500000, txHz: 145500000),
      Channel(number: 2, name: 'Freenet', rxHz: 149025000, txHz: 149025000, mode: Mode.dmr, power: 9, colorCode: 1),
    ]));
    s.freifunkMode = true;
    final img = s.exportImage();
    expect(img.sublist(0xEE, 0xF0), [0x46, 0x4B]);
    final back = Codeplug.parse(img)!;
    // Die Firmware sperrt im Freifunk-Modus selbst: der 2-m-Kanal bleibt sendefähig für AFU
    expect(back.channels[0].rxOnly, isFalse);
    expect(back.channels[1].rxOnly, isFalse);
    expect(back.channels[1].power, 5);
    s.freifunkMode = false;
    expect(s.exportImage().sublist(0xEE, 0xF0), [0x41, 0x46]);
    expect(freifunkModeOf(s.exportImage()), isFalse);
  });
}
