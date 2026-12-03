/// Austausch mit anderen Programmen: Kanallisten als CSV und Codeplugs im qdmr-YAML-Format.
///
/// qdmr-YAML (dm3mat.de/software/qdmr) bringt den Codeplug auf Geräte mit Hersteller-Firmware,
/// etwa das Retevis RT3S. PMR446- und Freenet-Kanäle werden dort nur zum Empfang exportiert,
/// weil diese Firmware 500 mW nicht zusichern kann.
library;

import 'csv.dart';
import 'freifunk.dart' as freifunk;
import 'plug.dart';

const csvHeader = [
  'Nr', 'Name', 'RX MHz', 'TX MHz', 'Art', 'Leistung', 'Breit', 'Nur RX', 'RX-Ton', 'TX-Ton', //
  'CC', 'TS', 'Kontakt', 'RX-Gruppe', 'TOT', 'Rauschsperre', 'Suchlauf aus',
];

String mhz(int hz) {
  var s = (hz / 1e6).toStringAsFixed(5);
  s = s.replaceFirst(RegExp(r'0+$'), '');
  return s.endsWith('.') ? s.substring(0, s.length - 1) : s;
}

String _field(String s) =>
    RegExp(r'[;"\n,]').hasMatch(s) ? '"${s.replaceAll('"', '""')}"' : s;

String _yes(bool b) => b ? 'ja' : 'nein';

String channelsToCsv(Codeplug cp) {
  final out = StringBuffer('${csvHeader.join(';')}\n');
  for (final c in cp.channels) {
    final contact = cp.contacts.where((k) => k.number == c.contact).map((k) => k.name).firstOrNull ?? '';
    final group = cp.rxGroups.where((g) => g.number == c.rxGroup).map((g) => g.name).firstOrNull ?? '';
    final power = c.power == 0 ? 'Grundeinstellung' : powerLevels[(c.power - 1).clamp(0, powerLevels.length - 1)];
    final row = [
      '${c.number}', c.name, mhz(c.rxHz), mhz(c.txHz), c.mode == Mode.dmr ? 'DMR' : 'FM', power, //
      _yes(c.wide), _yes(c.rxOnly), c.rxTone, c.txTone, '${c.colorCode}', '${c.timeslot}', contact, group,
      '${c.tot}', '${c.squelch}', _yes(c.skipAll),
    ];
    out.writeln(row.map(_field).join(';'));
  }
  return out.toString();
}

String guessSeparator(String header) {
  var best = ';', n = -1;
  for (final c in [';', '\t', ',']) {
    final k = c.allMatches(header).length;
    if (k > n) {
      n = k;
      best = c;
    }
  }
  return best;
}

/// Frequenz in MHz (Komma oder Punkt) oder in Hz.
int? parseFreq(String s) {
  final t = s.trim().replaceAll(',', '.').replaceFirst(RegExp(r'[A-Za-z ]+$'), '');
  final v = double.tryParse(t);
  if (v == null) return null;
  final hz = v > 10000 ? v : v * 1e6;
  return hz > 0 && hz < 1e10 ? hz.round() : null;
}

bool _truthy(String s) => const {'ja', 'yes', 'y', 'j', '1', 'true', 'x', 'on'}.contains(s.trim().toLowerCase());

int? column(List<String> header, List<String> names) {
  for (var i = 0; i < header.length; i++) {
    if (names.contains(header[i].toLowerCase())) return i;
  }
  return null;
}

/// Kanäle aus CSV. Unbekannte Spalten werden ignoriert, fehlerhafte Zeilen übersprungen.
(List<Channel>, List<String>) channelsFromCsv(String text, Codeplug cp) {
  if (text.startsWith('﻿')) text = text.substring(1);
  final lines = text.split('\n').map((l) => l.replaceAll('\r', '')).where((l) => l.trim().isNotEmpty).toList();
  if (lines.isEmpty) return (<Channel>[], ['Datei ist leer']);
  final sep = guessSeparator(lines.first);
  final h = splitCsvLine(lines.first, sep).map((s) => s.trim()).toList();
  int? col(List<String> n) => column(h, n);
  final cNr = col(['nr', 'nr.', 'number', 'no', 'location', 'kanal']);
  final cName = col(['name', 'kanalname', 'channel name']);
  final cRx = col(['rx mhz', 'rx', 'rx frequency', 'frequency', 'frequenz', 'empfang', 'ausgabe', 'output']);
  final cTx = col(['tx mhz', 'tx', 'tx frequency', 'sendefrequenz', 'senden', 'eingabe', 'input']);
  final cOff = col(['offset', 'ablage', 'shift']);
  final cMode = col(['art', 'mode', 'betriebsart', 'typ', 'type']);
  final cPow = col(['leistung', 'power']);
  final cWide = col(['breit', 'wide', 'bandwidth', 'bandbreite']);
  final cRxo = col(['nur rx', 'rx only', 'rxonly', 'nur empfang']);
  final cRxt = col(['rx-ton', 'rx tone', 'ctcss rx', 'rxtone', 'rtonefreq']);
  final cTxt = col(['tx-ton', 'tx tone', 'ctcss', 'ctcss tx', 'txtone', 'tone', 'ton', 'ctonefreq']);
  final cCc = col(['cc', 'color code', 'colour code', 'colorcode']);
  final cTs = col(['ts', 'timeslot', 'zeitschlitz', 'slot']);
  final cCt = col(['kontakt', 'contact', 'tx contact']);
  final cRg = col(['rx-gruppe', 'rx group', 'grouplist', 'group list']);
  final cTot = col(['tot']);
  final cSq = col(['rauschsperre', 'squelch']);
  final cSkip = col(['suchlauf aus', 'skip', 'scan skip']);
  if (cRx == null) return (<Channel>[], ['Spalte für die Empfangsfrequenz (RX MHz) fehlt']);

  final out = <Channel>[];
  final notes = <String>[];
  for (var i = 1; i < lines.length; i++) {
    final f = splitCsvLine(lines[i], sep).map((s) => s.trim()).toList();
    String get(int? c) => c != null && c < f.length ? f[c] : '';
    final rx = parseFreq(get(cRx));
    if (rx == null) {
      notes.add('Zeile ${i + 1}: Frequenz fehlt oder ist ungültig');
      continue;
    }
    var tx = parseFreq(get(cTx));
    if (tx == null) {
      final off = get(cOff);
      if (cOff != null && off.isNotEmpty) {
        var o = double.tryParse(off.replaceAll(',', '.')) ?? 0;
        if (o.abs() < 1000) o *= 1e6;
        tx = (rx + o).round();
        if (tx < 0) tx = 0;
      } else {
        tx = rx;
      }
    }
    final modeS = get(cMode).toLowerCase();
    final powS = get(cPow);
    var power = powerLevels.indexWhere((p) => p.toLowerCase() == powS.toLowerCase()) + 1;
    if (power == 0) {
      final p = int.tryParse(powS);
      power = p != null && p <= 10 ? p : 0;
    }
    final nameRaw = get(cName);
    final ct = get(cCt);
    final rg = get(cRg);
    final wideS = get(cWide).toLowerCase();
    out.add(Channel(
      number: int.tryParse(get(cNr)) ?? 0,
      name: nameRaw.isEmpty ? mhz(rx) : String.fromCharCodes(nameRaw.runes.take(16)),
      rxHz: rx,
      txHz: tx,
      mode: modeS.contains('dmr') || modeS.contains('dig') ? Mode.dmr : Mode.fm,
      power: power,
      wide: _truthy(wideS) || wideS.startsWith('25') || wideS == 'wide',
      rxOnly: _truthy(get(cRxo)),
      rxTone: normalizeTone(get(cRxt)),
      txTone: normalizeTone(get(cTxt)),
      colorCode: (int.tryParse(get(cCc)) ?? 1).clamp(0, 15),
      timeslot: (int.tryParse(get(cTs).replaceFirst(RegExp(r'^[TSts]+'), '')) ?? 1).clamp(1, 2),
      contact: cp.contacts
              .where((k) => k.name.toLowerCase() == ct.toLowerCase() || '${k.id}' == ct)
              .map((k) => k.number)
              .firstOrNull ??
          0,
      rxGroup: cp.rxGroups.where((g) => rg.isNotEmpty && g.name.toLowerCase() == rg.toLowerCase()).map((g) => g.number).firstOrNull ?? 0,
      tot: (int.tryParse(get(cTot)) ?? 0).clamp(0, 495),
      squelch: (int.tryParse(get(cSq)) ?? 0).clamp(0, 21),
      skipAll: _truthy(get(cSkip)),
    ));
  }
  return (out, notes);
}

/// Ton in die Schreibweise des Codeplugs bringen: "88.5", "D023N", "D023I" oder leer.
String normalizeTone(String s) {
  var t = s.trim().toUpperCase().replaceAll(',', '.');
  if (t.endsWith('HZ')) t = t.substring(0, t.length - 2).trim();
  if (t.isEmpty || const {'OFF', 'AUS', '-', '0'}.contains(t)) return '';
  if (t.startsWith('D')) {
    var rest = t.substring(1);
    if (rest.startsWith('CS')) rest = rest.substring(2);
    rest = rest.trim();
    var inv = 'N';
    if (rest.endsWith('I')) {
      inv = 'I';
      rest = rest.substring(0, rest.length - 1);
    } else if (rest.endsWith('N')) {
      rest = rest.substring(0, rest.length - 1);
    }
    if (rest.isNotEmpty && rest.length <= 3 && RegExp(r'^[0-7]+$').hasMatch(rest)) {
      return 'D${rest.padLeft(3, '0')}$inv';
    }
    return '';
  }
  final f = double.tryParse(t);
  if (f != null && f >= 60 && f <= 260) return f.toStringAsFixed(1);
  return '';
}

// ---------------------------------------------------------------- qdmr-YAML

String _ys(String s) => '"${s.replaceAll('\\', '\\\\').replaceAll('"', '\\"')}"';

String _yTone(String t) {
  if (t.isEmpty) return '~';
  if (t.startsWith('D')) {
    final inv = t.endsWith('I');
    final digits = t.substring(1).replaceAll(RegExp(r'[IN]+$'), '');
    return '{dcs: ${inv ? 'i' : 'n'}$digits}';
  }
  return '{ctcss: $t Hz}';
}

String _qdmrPower(int p) => switch (p) {
      0 => 'High',
      >= 1 && <= 3 => 'Min',
      4 || 5 => 'Low',
      6 || 7 => 'Mid',
      8 || 9 => 'High',
      _ => 'Max',
    };

/// Codeplug als qdmr-YAML (ab qdmr 0.12).
String toQdmrYaml(Codeplug cp, bool freifunkMode) {
  final y = StringBuffer()
    ..writeln('---\n# Exportiert vom N8 OpenGD77 CPS – Die N8schicht')
    ..writeln('version: 0.12.0')
    ..writeln('settings:\n  introLine1: ${_ys(cp.callsign)}\n  introLine2: "N8schicht"')
    ..writeln('  defaultID: id1')
    ..writeln('radioIDs:')
    ..writeln('  - dmr: {id: id1, name: ${_ys(cp.callsign.isEmpty ? 'N8' : cp.callsign)}, number: ${cp.dmrId < 1 ? 1 : cp.dmrId}}')
    ..writeln('contacts:${cp.contacts.isEmpty ? ' []' : ''}');
  for (final k in cp.contacts) {
    final ty = switch (k.callType) { CallType.group => 'GroupCall', CallType.private => 'PrivateCall', CallType.all => 'AllCall' };
    y.writeln('  - dmr: {id: cont${k.number}, name: ${_ys(k.name)}, ring: false, type: $ty, number: ${k.id}}');
  }
  y.writeln('groupLists:${cp.rxGroups.isEmpty ? ' []' : ''}');
  final contactNums = {for (final k in cp.contacts) k.number};
  for (final g in cp.rxGroups) {
    final m = g.contacts.where(contactNums.contains).map((n) => 'cont$n').join(', ');
    y.writeln('  - {id: grp${g.number}, name: ${_ys(g.name)}, contacts: [$m]}');
  }
  y.writeln('channels:${cp.channels.isEmpty ? ' []' : ''}');
  final groupNums = {for (final g in cp.rxGroups) g.number};
  for (final c0 in cp.channels) {
    final c = freifunk.enforce(c0, freifunkMode);
    if (freifunk.band(c.txHz) != null) c.rxOnly = true;
    y
      ..writeln('  - ${c.mode.name}:')
      ..writeln('      id: ch${c.number}')
      ..writeln('      name: ${_ys(c.name)}')
      ..writeln('      rxFrequency: ${mhz(c.rxHz)} MHz')
      ..writeln('      txFrequency: ${mhz(c.txHz)} MHz')
      ..writeln('      rxOnly: ${c.rxOnly}')
      ..writeln('      timeout: ${c.tot}')
      ..writeln('      power: ${_qdmrPower(c.power)}')
      ..writeln('      admit: Always');
    if (c.mode == Mode.fm) {
      y
        ..writeln('      rxTone: ${_yTone(c.rxTone)}')
        ..writeln('      txTone: ${_yTone(c.txTone)}')
        ..writeln('      bandwidth: ${c.wide ? 'Wide' : 'Narrow'}');
    } else {
      y
        ..writeln('      colorCode: ${c.colorCode}')
        ..writeln('      timeSlot: TS${c.timeslot.clamp(1, 2)}')
        ..writeln('      radioId: id1');
      if (c.rxGroup != 0 && groupNums.contains(c.rxGroup)) y.writeln('      groupList: grp${c.rxGroup}');
      if (c.contact != 0 && contactNums.contains(c.contact)) y.writeln('      contact: cont${c.contact}');
    }
  }
  y.writeln('zones:${cp.zones.isEmpty ? ' []' : ''}');
  final chanNums = {for (final c in cp.channels) c.number};
  for (var i = 0; i < cp.zones.length; i++) {
    final z = cp.zones[i];
    final m = z.channels.where(chanNums.contains).map((n) => 'ch$n').join(', ');
    y.writeln('  - id: zone${i + 1}\n    name: ${_ys(z.name)}\n    A: [$m]\n    B: []');
  }
  return y.toString();
}
