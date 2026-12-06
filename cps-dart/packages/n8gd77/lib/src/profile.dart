/// Grundeinstellungen des OpenN8-CPS als Datei sichern und wieder laden: eigenes Rufzeichen und
/// DMR-ID, Betriebsart (AFU/Freifunk), Vorgaben für neue Kanäle, Listen-Einstellungen, eigener
/// Bandplan und eigene Frequenzlisten. Der API-Schlüssel für repeatermap.de bleibt draußen.
library;

import 'dart:convert';

import 'errors.dart';
import 'store.dart';

const profileFormat = 'openn8-grundeinstellungen';

/// Einstellungen, die zu den Grundeinstellungen gehören.
const profileKeys = [
  'base_callsign', // eigenes Rufzeichen
  'base_dmr_id', // eigene DMR-ID
  'base_mode', // '' = wie im Codeplug, 'afu', 'freifunk'
  'base_apply', // '1' = beim Lesen/Öffnen eines Codeplugs übernehmen
  'def_power', // Leistungsstufe neuer Kanäle (0 = Gerät, 1 = 50 mW ... 5 = 1 W ...)
  'def_cc', // Farbcode neuer DMR-Kanäle
  'def_ts', // Zeitschlitz neuer DMR-Kanäle
  'locator',
  'id_len',
  'id_prefer',
  'id_sources',
  'use_radioid',
  'expert',
];

/// Die Grundeinstellungen als JSON-Text.
String exportProfile(Store s) {
  final own = <String, List<Map<String, dynamic>>>{};
  for (final p in s.presets().where((p) => p.list.startsWith(userListPrefix))) {
    own.putIfAbsent(p.list.substring(userListPrefix.length), () => []).add({
      'name': p.name,
      'rx_hz': p.rxHz,
      'tx_hz': p.txHz,
      'dmr': p.dmr,
      'tone': p.tone,
      'rx_only': p.rxOnly,
      'note': p.note,
    });
  }
  return const JsonEncoder.withIndent('  ').convert({
    'format': profileFormat,
    'version': 1,
    'settings': {
      for (final k in profileKeys)
        if ((s.setting(k) ?? '').isNotEmpty) k: s.setting(k),
    },
    if (s.hasOwnBandplan) 'bandplan': [for (final b in s.bands()) b.toJson()],
    if (own.isNotEmpty) 'lists': own,
  });
}

class ProfileResult {
  final int settings, bands, lists;
  const ProfileResult(this.settings, this.bands, this.lists);
  @override
  String toString() => '$settings Einstellungen'
      '${bands > 0 ? ', Bandplan mit $bands Bändern' : ''}'
      '${lists > 0 ? ', $lists eigene Frequenzlisten' : ''}';
}

/// Grundeinstellungen aus einer Datei übernehmen. Unbekannte Schlüssel werden ignoriert.
ProfileResult importProfile(Store s, String text) {
  final Object? v;
  try {
    v = jsonDecode(text);
  } catch (_) {
    throw const N8Exception('Keine Grundeinstellungen-Datei (kein JSON)');
  }
  if (v is! Map || v['format'] != profileFormat) throw const N8Exception('Keine OpenN8-Grundeinstellungen-Datei');
  var n = 0, bands = 0, lists = 0;
  final settings = v['settings'];
  if (settings is Map) {
    for (final k in profileKeys) {
      final x = settings[k];
      if (x == null) continue;
      s.setSetting(k, '$x');
      n++;
    }
  }
  final bp = v['bandplan'];
  if (bp is List && bp.isNotEmpty) bands = s.importBandplan(jsonEncode(bp));
  final ls = v['lists'];
  if (ls is Map) {
    for (final e in ls.entries) {
      if (e.value is! List) continue;
      s.saveUserList('${e.key}', [
        for (final x in e.value as List)
          if (x is Map) Preset.fromJson({...Map<String, dynamic>.from(x), 'list': '${e.key}'})
      ]);
      lists++;
    }
  }
  return ProfileResult(n, bands, lists);
}
