import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:n8gd77/n8gd77.dart';
import 'package:test/test.dart';

void main() {
  final golden = jsonDecode(File('test/golden/store.json').readAsStringSync()) as Map<String, dynamic>;
  List<Map<String, dynamic>> js(List<Repeater> l) => l.map((r) => r.toJson()).toList();

  test('Parser bitgleich zu den Vergleichsdaten', () {
    const rm = '''{"repeaters":[
        {"call":"db0abc","mode":"FM","rx":145.075,"tx":145.675,"lat":52.4,"lon":13.06,"qth":"Potsdam","ctcss":"67.0 Hz"},
        {"call":"DB0DMR","mode":"DMR","rx":"438,4","tx":430.8,"lat":48.1,"lon":11.6,"qth":"Muenchen","cc":3},
        {"call":"DB0DS","mode":"D-STAR","rx":439.5,"tx":431.9}]}''';
    const csv = 'Rufzeichen;Ausgabe;Ablage;CTCSS;Art;Ort;Locator\nDM0XY;438,825;-7,6;77.0;FM;Berlin;JO62QM\n'
        'DB0C4;439,0;-7,6;;C4FM;Ort;JO62\nDB0Z;;;;FM;;\n';
    const json = '''{"rptrs":[{"callsign":"RL1HX","city":"Nieheim","country":"Germany","frequency":"446.19375","color_code":1,"offset":"+0.000","ipsc_network":"Brandmeister"},
        {"callsign":"DB0XX","city":"Berlin","country":"Germany","frequency":439.4125,"color_code":"17","offset":"-7.600","ipsc_network":"BM"}]}''';
    expect(js(parseRepeatermap(rm)), golden['repeatermap']);
    final (l, notes) = parseRepeatersCsv('Eigene', csv);
    expect([js(l), notes], golden['csv']);
    expect(js(parseRepeaters('RadioID', json)), golden['radioid']);
    final loc = locatorToLatLon('JO62QM')!;
    expect([loc.$1, loc.$2], golden['locator']);
    final ids = parseN8schichtUsers('''{"users":[{"fname":"Daniel","name":"Daniel","callsign":"EGGE01","radio_id":2653379,"id":2653379},
               {"name":"X","callsign":"Y","id":"2651508"},{"callsign":"bad","radio_id":0}]}''');
    expect(ids.map((d) => [d.id, d.callsign, d.name]).toList(), golden['n8schicht']);
  });

  test('Seed und Codeplug-Rundlauf', () {
    final s = Store.inMemory();
    expect(s.bands().any((b) => b.tx == 'pmr446'), isTrue);
    expect(s.presets().length, golden['presets']);
    expect(s.presets().where((p) => p.list == 'PMR446 FM').length, 16);
    expect(s.talkgroups('', 5000).length, golden['talkgroups']);
    final cp = Codeplug(
      callsign: 'DL1ABC',
      dmrId: 2621234,
      channels: [Channel(number: 5, name: 'PMR 1', rxHz: 446006250, txHz: 446006250, power: 9, timeslot: 1)],
      zones: [Zone(name: 'Frei', channels: [5])],
      contacts: [Contact(number: 1, name: 'Lokal', id: 9)],
      rxGroups: [RxGroup(number: 1, name: 'G', contacts: [1])],
    );
    s.saveCodeplug(cp);
    expect(s.loadCodeplug().toJson(), cp.toJson());
    s.freifunkMode = true;
    final back = s.importImage(s.exportImage());
    expect(back.channels.first.power, 3);
    expect(s.freifunkMode, isTrue);
  });

  test('Relais, IDs, eigene Listen, Umkreis', () {
    final s = Store.inMemory();
    s.importRepeatermap('''{"repeaters":[
            {"call":"db0abc","mode":"FM","rx":145.075,"tx":145.675,"lat":52.4,"lon":13.06,"qth":"Potsdam"},
            {"call":"DB0DMR","mode":"DMR","rx":438.4,"tx":430.8,"lat":48.1,"lon":11.6,"qth":"Muenchen"}]}''');
    s.importRepeatersCsv('Eigene Liste', 'Rufzeichen;Ausgabe;Ablage;CTCSS;Art;Ort;Locator\nDM0XY;438,825;-7,6;77.0;FM;Berlin;JO62QM\n');
    expect(s.findRepeaters(const RepeaterQuery(mode: 'fm')).length, 2);
    final near = s.findRepeaters(const RepeaterQuery(near: (52.52, 13.40), radiusKm: 100));
    expect(near.map((r) => r.callsign), ['DM0XY', 'DB0ABC']);
    expect(s.repeaterSources().length, 2);

    s.importDmrIds('RadioID', parseDmrIdCsv('RADIO_ID,CALLSIGN,FIRST_NAME\n2621234,DL1ABC,Daniel\n'));
    s.importDmrIds('N8schicht', [const DmrId(2653379, 'EGGE01', 'Daniel')]);
    final st = s.idStats();
    expect([st.total, st.radioid, st.n8schicht], [2, 1, 1]);
    expect(s.findIds('dl1').first.id, 2621234);
    expect(s.dmrIdsFrom(['N8schicht']).single.callsign, 'EGGE01');

    final p = s.presets();
    s.saveUserList('Urlaub', [p.first]);
    expect(s.presets().last.list, 'Eigene: Urlaub');
    expect(s.deleteUserList('Eigene: Urlaub'), 1);
  });

  test('Listen-Update mit Fehlern einzelner Quellen', () async {
    final s = Store.inMemory();
    final client = MockClient((req) async {
      final u = req.url.toString();
      if (u == n8schichtIds) return http.Response('{"users":[{"callsign":"EGGE01","radio_id":2653379}]}', 200);
      if (u == freeRadioIdIds) return http.Response('1234567,FR0001,Max\n', 200);
      if (u == freeRadioIdTalkgroups) return http.Response('[{"id":262,"name":"Deutschland"}]', 200);
      return http.Response('nope', 503);
    });
    final steps = <String>[];
    final r = await updateAll(s, progress: steps.add, client: client);
    expect(steps.length, 5);
    expect(r.where((x) => x.error == null).map((x) => x.count), [1, 1, 1]);
    expect(s.idStats().total, 2);
  });
}
