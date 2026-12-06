/// SQLite-Datenbank des OpenN8-CPS.
///
/// Eine Datei enthält den bearbeiteten Codeplug (Kanäle, Zonen, Kontakte, RX-Gruppen), die Vorlage
/// des zuletzt gelesenen Geräts, Bandplan, Frequenzlisten, Talkgroups, Relais und DMR-IDs.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';

import 'codeplug_layout.dart' show codeplugSize;
import 'csv.dart';
import 'dmrid.dart';
import 'errors.dart';
import 'exchange.dart';
import 'plug.dart';
import 'seed.g.dart';

const _schemaVersion = 2;

/// Vorsilbe eigener Frequenzlisten in der Listenauswahl.
const userListPrefix = 'Eigene: ';

const _schema = '''
CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS base_image (id INTEGER PRIMARY KEY CHECK (id = 1), data BLOB NOT NULL);
CREATE TABLE IF NOT EXISTS channels (
    number INTEGER PRIMARY KEY, name TEXT NOT NULL, rx_hz INTEGER NOT NULL, tx_hz INTEGER NOT NULL,
    mode TEXT NOT NULL, power INTEGER NOT NULL, wide INTEGER NOT NULL, rx_only INTEGER NOT NULL,
    rx_tone TEXT NOT NULL, tx_tone TEXT NOT NULL, color_code INTEGER NOT NULL, timeslot INTEGER NOT NULL,
    contact INTEGER NOT NULL, rx_group INTEGER NOT NULL, tot INTEGER NOT NULL, squelch INTEGER NOT NULL,
    skip_all INTEGER NOT NULL, skip_zone INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS zones (pos INTEGER PRIMARY KEY, name TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS zone_channels (zone INTEGER NOT NULL, slot INTEGER NOT NULL, channel INTEGER NOT NULL,
    PRIMARY KEY (zone, slot));
CREATE TABLE IF NOT EXISTS contacts (number INTEGER PRIMARY KEY, name TEXT NOT NULL, dmr_id INTEGER NOT NULL,
    call_type TEXT NOT NULL, timeslot INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS rx_groups (number INTEGER PRIMARY KEY, name TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS rx_group_contacts (grp INTEGER NOT NULL, slot INTEGER NOT NULL, contact INTEGER NOT NULL,
    PRIMARY KEY (grp, slot));
CREATE TABLE IF NOT EXISTS bands (id INTEGER PRIMARY KEY, name TEXT NOT NULL, from_hz INTEGER NOT NULL,
    to_hz INTEGER NOT NULL, tx TEXT NOT NULL, note TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS presets (id INTEGER PRIMARY KEY, list TEXT NOT NULL, name TEXT NOT NULL,
    rx_hz INTEGER NOT NULL, tx_hz INTEGER NOT NULL, dmr INTEGER NOT NULL, tone TEXT NOT NULL,
    rx_only INTEGER NOT NULL, note TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS talkgroups (id INTEGER NOT NULL, network TEXT NOT NULL, name TEXT NOT NULL,
    PRIMARY KEY (network, id));
CREATE TABLE IF NOT EXISTS repeaters (id INTEGER PRIMARY KEY, source TEXT NOT NULL, callsign TEXT NOT NULL,
    rx_hz INTEGER NOT NULL, tx_hz INTEGER NOT NULL, color_code INTEGER NOT NULL, city TEXT NOT NULL,
    country TEXT NOT NULL, network TEXT NOT NULL, mode TEXT NOT NULL DEFAULT 'dmr', tone TEXT NOT NULL DEFAULT '',
    lat REAL, lon REAL);
CREATE TABLE IF NOT EXISTS user_presets (id INTEGER PRIMARY KEY AUTOINCREMENT, list TEXT NOT NULL, name TEXT NOT NULL,
    rx_hz INTEGER NOT NULL, tx_hz INTEGER NOT NULL, dmr INTEGER NOT NULL, tone TEXT NOT NULL,
    rx_only INTEGER NOT NULL, note TEXT NOT NULL);
CREATE INDEX IF NOT EXISTS repeaters_country ON repeaters (country);
CREATE TABLE IF NOT EXISTS dmr_ids (id INTEGER PRIMARY KEY, callsign TEXT NOT NULL, name TEXT NOT NULL,
    source TEXT NOT NULL);
CREATE INDEX IF NOT EXISTS dmr_ids_callsign ON dmr_ids (callsign);
''';

class Band {
  final String name;
  final int fromHz, toHz;

  /// "afu", "pmr446", "freenet" oder "nein"
  final String tx;
  final String note;
  const Band(this.name, this.fromHz, this.toHz, this.tx, this.note);
  Map<String, dynamic> toJson() => {'name': name, 'from_hz': fromHz, 'to_hz': toHz, 'tx': tx, 'note': note};
  factory Band.fromJson(Map<String, dynamic> j) =>
      Band('${j['name'] ?? ''}', (j['from_hz'] as num).toInt(), (j['to_hz'] as num).toInt(), '${j['tx'] ?? 'afu'}', '${j['note'] ?? ''}');
}

/// Senden-Werte im Bandplan: afu, pmr446, freenet, nein.
const bandTxValues = ['afu', 'pmr446', 'freenet', 'nein'];

/// Bandplan als CSV (Semikolon): Name;von MHz;bis MHz;Senden;Hinweis
String bandplanToCsv(List<Band> list) {
  String mhz(int hz) => (hz / 1e6).toStringAsFixed(5).replaceAll('.', ',');
  String q(String v) => v.contains(';') || v.contains('"') ? '"${v.replaceAll('"', '""')}"' : v;
  return [
    'Name;von MHz;bis MHz;Senden;Hinweis',
    for (final b in list) [q(b.name), mhz(b.fromHz), mhz(b.toHz), b.tx, q(b.note)].join(';'),
  ].join('\n');
}

/// Bandplan aus CSV (Name, von MHz, bis MHz, Senden, Hinweis; Trenner ; oder ,) oder JSON
/// (Liste von {name, from_hz, to_hz, tx, note}). Senden: afu, pmr446, freenet oder nein.
/// PMR446 und Freenet behalten immer ihre festen Regeln (siehe freifunk.dart), egal was hier steht.
List<Band> parseBandplan(String text) {
  final t = text.replaceFirst('\uFEFF', '').trim();
  if (t.isEmpty) throw const N8Exception('Bandplan-Datei ist leer');
  final out = <Band>[];
  if (t.startsWith('[') || t.startsWith('{')) {
    final v = jsonDecode(t);
    final l = v is Map ? (v['bands'] ?? v['bandplan']) : v;
    if (l is! List) throw const N8Exception('Bandplan: JSON-Liste erwartet');
    for (final x in l) {
      if (x is Map) out.add(Band.fromJson(Map<String, dynamic>.from(x)));
    }
  } else {
    final lines = t.split(RegExp(r'\r?\n')).where((l) => l.trim().isNotEmpty).toList();
    final sep = lines.first.contains(';') ? ';' : ',';
    int? hz(String v) {
      final d = double.tryParse(v.trim().replaceAll(' ', '').replaceAll(sep == ';' ? ',' : '\u0000', '.'));
      return d == null ? null : (d * 1e6).round();
    }
    for (final line in lines) {
      final c = splitCsvLine(line, sep);
      if (c.length < 3) continue;
      final from = hz(c[1]), to = hz(c[2]);
      if (from == null || to == null) continue; // Kopfzeile oder kaputte Zeile
      var tx = c.length > 3 ? c[3].trim().toLowerCase() : 'afu';
      if (!bandTxValues.contains(tx)) tx = tx.startsWith('pmr') ? 'pmr446' : tx.startsWith('free') ? 'freenet' : (tx.isEmpty || tx == 'ja' ? 'afu' : 'nein');
      out.add(Band(c[0].trim(), from, to, tx, c.length > 4 ? c.sublist(4).join(sep).trim() : ''));
    }
  }
  out.removeWhere((b) => b.name.isEmpty || b.fromHz <= 0 || b.toHz < b.fromHz);
  if (out.isEmpty) throw const N8Exception('Keine Bänder erkannt (Spalten: Name; von MHz; bis MHz; Senden; Hinweis)');
  out.sort((a, b) => a.fromHz.compareTo(b.fromHz));
  return out;
}

class Preset {
  int id;
  String list, name;
  int rxHz, txHz;
  bool dmr;
  String tone;
  bool rxOnly;
  String note;
  Preset({
    this.id = 0,
    this.list = '',
    this.name = '',
    this.rxHz = 0,
    this.txHz = 0,
    this.dmr = false,
    this.tone = '',
    this.rxOnly = false,
    this.note = '',
  });
  factory Preset.fromJson(Map<String, dynamic> j) => Preset(
        id: j['id'] ?? 0,
        list: j['list'] ?? '',
        name: j['name'] ?? '',
        rxHz: j['rx_hz'] ?? 0,
        txHz: j['tx_hz'] ?? 0,
        dmr: j['dmr'] ?? false,
        tone: j['tone'] ?? '',
        rxOnly: j['rx_only'] ?? false,
        note: j['note'] ?? '',
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'list': list,
        'name': name,
        'rx_hz': rxHz,
        'tx_hz': txHz,
        'dmr': dmr,
        'tone': tone,
        'rx_only': rxOnly,
        'note': note,
      };
}

class Talkgroup {
  final int id;
  final String network, name;
  const Talkgroup(this.id, this.network, this.name);
}

class Repeater {
  String source, callsign;

  /// Empfangsfrequenz des Geräts (= Ausgabe des Relais)
  int rxHz;

  /// Sendefrequenz des Geräts (= Eingabe des Relais)
  int txHz;
  int colorCode;
  String city, country, network;

  /// "fm" oder "dmr"
  String mode;

  /// CTCSS/DCS für FM-Relais ("" = keiner)
  String tone;
  double? lat, lon;

  /// Entfernung zum eigenen Standort in km (nur bei Umkreissuche)
  double? distanceKm;
  Repeater({
    this.source = '',
    this.callsign = '',
    this.rxHz = 0,
    this.txHz = 0,
    this.colorCode = 1,
    this.city = '',
    this.country = '',
    this.network = '',
    this.mode = 'dmr',
    this.tone = '',
    this.lat,
    this.lon,
    this.distanceKm,
  });
  Map<String, dynamic> toJson() => {
        'source': source,
        'callsign': callsign,
        'rx_hz': rxHz,
        'tx_hz': txHz,
        'color_code': colorCode,
        'city': city,
        'country': country,
        'network': network,
        'mode': mode,
        'tone': tone,
        'lat': lat,
        'lon': lon,
        'distance_km': distanceKm,
      };
}

/// Suchfilter für Relais.
class RepeaterQuery {
  /// Rufzeichen, Ort, Land oder Netz
  final String text;

  /// "", "fm" oder "dmr"
  final String mode;

  /// Eigener Standort (Breite, Länge); mit [radiusKm] > 0 als Umkreis
  final (double, double)? near;
  final double radiusKm;
  const RepeaterQuery({this.text = '', this.mode = '', this.near, this.radiusKm = 0});
}

class IdStats {
  final int total, freeradioid, radioid, n8schicht;
  const IdStats(this.total, this.freeradioid, this.radioid, this.n8schicht);
}

double _rad(double d) => d * math.pi / 180;

/// Entfernung zweier Punkte auf der Erde in km (Haversine).
double distanceKm((double, double) a, (double, double) b) {
  final la1 = _rad(a.$1), lo1 = _rad(a.$2), la2 = _rad(b.$1), lo2 = _rad(b.$2);
  final h = math.pow(math.sin((la2 - la1) / 2), 2) + math.cos(la1) * math.cos(la2) * math.pow(math.sin((lo2 - lo1) / 2), 2);
  return 2 * 6371.0 * math.asin(math.sqrt(h));
}

/// Maidenhead-Locator (4, 6 oder 8 Stellen, z. B. "JO62QM") in Breite/Länge der Feldmitte.
(double, double)? locatorToLatLon(String loc) {
  final l = loc.trim().toUpperCase().codeUnits;
  if (l.length < 4 || l.length.isOdd || l.length > 8) return null;
  double? a(int c, String base, int n) {
    final v = c - base.codeUnitAt(0);
    return v >= 0 && v < n ? v.toDouble() : null;
  }

  final f = [a(l[0], 'A', 18), a(l[2], '0', 10), a(l[1], 'A', 18), a(l[3], '0', 10)];
  if (f.contains(null)) return null;
  var lon = f[0]! * 20 - 180 + f[1]! * 2;
  var lat = f[2]! * 10 - 90 + f[3]!;
  var w = 2.0, h = 1.0;
  if (l.length >= 6) {
    final x = a(l[4], 'A', 24), y = a(l[5], 'A', 24);
    if (x == null || y == null) return null;
    w /= 24;
    h /= 24;
    lon += x * w;
    lat += y * h;
  }
  if (l.length == 8) {
    final x = a(l[6], '0', 10), y = a(l[7], '0', 10);
    if (x == null || y == null) return null;
    w /= 10;
    h /= 10;
    lon += x * w;
    lat += y * h;
  }
  return (lat + h / 2, lon + w / 2);
}

bool _b(Object? v) => v == 1 || v == true;
int _i(bool b) => b ? 1 : 0;

class Store {
  final Database db;
  Store._(this.db);

  /// Öffnet (oder erstellt) die Datenbank und legt fehlende Tabellen und Grunddaten an.
  ///
  /// [seed] = false für eine zweite Verbindung (z. B. im Hintergrund-Isolate beim Listen-Update),
  /// die Bandplan und Frequenzlisten nicht neu schreibt.
  factory Store.open(String path, {bool seed = true}) => Store._init(sqlite3.open(path), seed);
  factory Store.inMemory() => Store._init(sqlite3.openInMemory(), true);

  factory Store._init(Database db, bool seed) {
    try {
      db.execute('PRAGMA journal_mode = WAL');
    } catch (_) {}
    db.execute('PRAGMA foreign_keys = ON');
    db.execute(_schema);
    final cols = db.select('PRAGMA table_info(repeaters)').map((r) => r['name'] as String).toSet();
    for (final (col, def) in [
      ('mode', "TEXT NOT NULL DEFAULT 'dmr'"),
      ('tone', "TEXT NOT NULL DEFAULT ''"),
      ('lat', 'REAL'),
      ('lon', 'REAL'),
    ]) {
      if (!cols.contains(col)) db.execute('ALTER TABLE repeaters ADD COLUMN $col $def');
    }
    // DMR-Extras der Kanäle (Talker Alias, eigene ID, VOX …) als JSON; der bisherige CPS lässt die Spalte leer.
    final chCols = db.select('PRAGMA table_info(channels)').map((r) => r['name'] as String).toSet();
    if (!chCols.contains('extra')) db.execute("ALTER TABLE channels ADD COLUMN extra TEXT NOT NULL DEFAULT ''");
    final s = Store._(db);
    if ((int.tryParse(s.setting('schema') ?? '') ?? 0) < _schemaVersion) {
      s.setSetting('schema', '$_schemaVersion');
    }
    try {
      db.execute('PRAGMA busy_timeout = 10000');
    } catch (_) {}
    if (seed) s._seed();
    return s;
  }

  void close() => db.close();

  T _tx<T>(T Function() f) {
    db.execute('BEGIN');
    try {
      final r = f();
      db.execute('COMMIT');
      return r;
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  /// Bandplan, Frequenzlisten und Talkgroups bei jedem Start auf den mitgelieferten Stand bringen.
  void _seed() {
    final seed = jsonDecode(seedJson) as Map<String, dynamic>;
    _tx(() {
      _writeBands(_ownBands() ?? [for (final x in seed['bands'] as List) Band.fromJson(x as Map<String, dynamic>)]);
      var i = 0;
      db.execute('DELETE FROM presets');
      final p = db.prepare(
          'INSERT INTO presets (id, list, name, rx_hz, tx_hz, dmr, tone, rx_only, note) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)');
      i = 0;
      for (final x in seed['presets'] as List) {
        p.execute([i++, x['list'], x['name'], x['rx_hz'], x['tx_hz'], _i(x['dmr']), x['tone'], _i(x['rx_only']), x['note']]);
      }
      p.close();
      final have = db.select("SELECT COUNT(*) AS n FROM talkgroups WHERE network = 'FreeRadioID'").first['n'] as int;
      if (have == 0) _insertTalkgroups('FreeRadioID', talkgroupsFreeRadioIdJson);
    });
  }

  // ------------------------------------------------------------ Einstellungen

  String? setting(String key) {
    final r = db.select('SELECT value FROM settings WHERE key = ?', [key]);
    return r.isEmpty ? null : r.first['value'] as String;
  }

  void setSetting(String key, String value) => db.execute(
      'INSERT INTO settings (key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value',
      [key, value]);

  /// Freifunk-Modus: im Codeplug nur auf PMR446/Freenet senden.
  bool get freifunkMode => setting('freifunk') == '1';
  set freifunkMode(bool on) => setSetting('freifunk', on ? '1' : '0');

  // ------------------------------------------------------------ Codeplug

  /// Vorlage (zuletzt gelesener oder importierter Codeplug); sonst ein leerer Codeplug.
  Uint8List baseImage() {
    final r = db.select('SELECT data FROM base_image WHERE id = 1');
    if (r.isNotEmpty) {
      final d = r.first['data'] as List<int>;
      if (d.length == codeplugSize) return Uint8List.fromList(d);
    }
    return blankCodeplug();
  }

  bool get hasBaseImage => (db.select('SELECT COUNT(*) AS n FROM base_image').first['n'] as int) > 0;

  /// Übernimmt einen gelesenen oder importierten `.g77`-Codeplug: Vorlage und Inhalt.
  Codeplug importImage(List<int> image) {
    final cp = Codeplug.parse(image);
    if (cp == null) throw const N8Exception('Keine gültige Codeplug-Datei (128 KiB)');
    db.execute('INSERT INTO base_image (id, data) VALUES (1, ?) ON CONFLICT(id) DO UPDATE SET data = excluded.data',
        [Uint8List.fromList(image)]);
    saveCodeplug(cp);
    freifunkMode = freifunkModeOf(image);
    return cp;
  }

  /// Baut den `.g77`-Codeplug aus Vorlage und Datenbankinhalt (mit Freifunk-Regeln).
  Uint8List exportImage() {
    final image = baseImage();
    loadCodeplug().apply(image, freifunkMode);
    return image;
  }

  void saveCodeplug(Codeplug cp) {
    final errors = cp.validate();
    if (errors.isNotEmpty) throw N8Exception(errors.join('\n'));
    _tx(() {
      setSetting('callsign', cp.callsign);
      setSetting('dmr_id', '${cp.dmrId}');
      db.execute('DELETE FROM channels; DELETE FROM zone_channels; DELETE FROM zones; DELETE FROM contacts; '
          'DELETE FROM rx_group_contacts; DELETE FROM rx_groups;');
      final ch = db.prepare('INSERT INTO channels (number, name, rx_hz, tx_hz, mode, power, wide, rx_only, rx_tone, '
          'tx_tone, color_code, timeslot, contact, rx_group, tot, squelch, skip_all, skip_zone, extra) '
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)');
      for (final c in cp.channels) {
        ch.execute([
          c.number, c.name, c.rxHz, c.txHz, c.mode.name, c.power, _i(c.wide), _i(c.rxOnly), c.rxTone, c.txTone, //
          c.colorCode, c.timeslot, c.contact, c.rxGroup, c.tot, c.squelch, _i(c.skipAll), _i(c.skipZone), //
          _extra(c),
        ]);
      }
      ch.close();
      for (var pos = 0; pos < cp.zones.length; pos++) {
        final z = cp.zones[pos];
        db.execute('INSERT INTO zones (pos, name) VALUES (?, ?)', [pos, z.name]);
        for (var slot = 0; slot < z.channels.length; slot++) {
          db.execute('INSERT INTO zone_channels (zone, slot, channel) VALUES (?, ?, ?)', [pos, slot, z.channels[slot]]);
        }
      }
      for (final c in cp.contacts) {
        db.execute('INSERT INTO contacts (number, name, dmr_id, call_type, timeslot) VALUES (?, ?, ?, ?, ?)',
            [c.number, c.name, c.id, c.callType.name, c.timeslot]);
      }
      for (final g in cp.rxGroups) {
        db.execute('INSERT INTO rx_groups (number, name) VALUES (?, ?)', [g.number, g.name]);
        for (var slot = 0; slot < g.contacts.length; slot++) {
          db.execute('INSERT INTO rx_group_contacts (grp, slot, contact) VALUES (?, ?, ?)', [g.number, slot, g.contacts[slot]]);
        }
      }
    });
  }

  static const _extraKeys = ['ta_ts1', 'ta_ts2', 'dmr_id', 'vox', 'talkaround', 'no_beep', 'no_eco'];

  static String _extra(Channel c) {
    final j = c.toJson();
    final e = {for (final k in _extraKeys) if (j.containsKey(k)) k: j[k]};
    return e.isEmpty ? '' : jsonEncode(e);
  }

  static Channel _withExtra(Channel c, Object? raw) {
    if (raw is! String || raw.isEmpty) return c;
    try {
      return Channel.fromJson({...c.toJson(), ...Map<String, dynamic>.from(jsonDecode(raw) as Map)});
    } catch (_) {
      return c;
    }
  }

  Codeplug loadCodeplug() {
    final channels = db
        .select('SELECT * FROM channels ORDER BY number')
        .map((r) => _withExtra(Channel(
              number: r['number'],
              name: r['name'],
              rxHz: r['rx_hz'],
              txHz: r['tx_hz'],
              mode: r['mode'] == 'dmr' ? Mode.dmr : Mode.fm,
              power: r['power'],
              wide: _b(r['wide']),
              rxOnly: _b(r['rx_only']),
              rxTone: r['rx_tone'],
              txTone: r['tx_tone'],
              colorCode: r['color_code'],
              timeslot: r['timeslot'],
              contact: r['contact'],
              rxGroup: r['rx_group'],
              tot: r['tot'],
              squelch: r['squelch'],
              skipAll: _b(r['skip_all']),
              skipZone: _b(r['skip_zone']),
            ), r['extra']))
        .toList();
    final zones = [
      for (final z in db.select('SELECT pos, name FROM zones ORDER BY pos'))
        Zone(
          name: z['name'],
          channels: [
            for (final c in db.select('SELECT channel FROM zone_channels WHERE zone = ? ORDER BY slot', [z['pos']]))
              c['channel'] as int
          ],
        )
    ];
    final contacts = [
      for (final r in db.select('SELECT * FROM contacts ORDER BY number'))
        Contact(
          number: r['number'],
          name: r['name'],
          id: r['dmr_id'],
          callType: switch (r['call_type']) { 'private' => CallType.private, 'all' => CallType.all, _ => CallType.group },
          timeslot: r['timeslot'],
        )
    ];
    final groups = [
      for (final g in db.select('SELECT number, name FROM rx_groups ORDER BY number'))
        RxGroup(
          number: g['number'],
          name: g['name'],
          contacts: [
            for (final c in db.select('SELECT contact FROM rx_group_contacts WHERE grp = ? ORDER BY slot', [g['number']]))
              c['contact'] as int
          ],
        )
    ];
    return Codeplug(
      callsign: setting('callsign') ?? '',
      dmrId: int.tryParse(setting('dmr_id') ?? '') ?? 0,
      channels: channels,
      zones: zones,
      contacts: contacts,
      rxGroups: groups,
    );
  }

  // ------------------------------------------------------------ Listen

  /// Eigener Bandplan (statt des mitgelieferten), oder null.
  List<Band>? _ownBands() {
    final j = setting('bandplan');
    if (j == null || j.isEmpty) return null;
    try {
      return [for (final x in jsonDecode(j) as List) Band.fromJson(x as Map<String, dynamic>)];
    } catch (_) {
      return null;
    }
  }

  void _writeBands(List<Band> list) {
    db.execute('DELETE FROM bands');
    final b = db.prepare('INSERT INTO bands (id, name, from_hz, to_hz, tx, note) VALUES (?, ?, ?, ?, ?, ?)');
    var i = 0;
    for (final x in list) {
      b.execute([i++, x.name, x.fromHz, x.toHz, x.tx, x.note]);
    }
    b.close();
  }

  /// Ist ein eigener Bandplan aktiv?
  bool get hasOwnBandplan => _ownBands() != null;

  /// Eigenen Bandplan übernehmen (CSV oder JSON, siehe [parseBandplan]). Liefert die Anzahl Bänder.
  int importBandplan(String text) {
    final list = parseBandplan(text);
    _tx(() {
      setSetting('bandplan', jsonEncode([for (final b in list) b.toJson()]));
      _writeBands(list);
    });
    return list.length;
  }

  /// Zurück zum mitgelieferten Bandplan.
  void resetBandplan() {
    final seed = jsonDecode(seedJson) as Map<String, dynamic>;
    _tx(() {
      setSetting('bandplan', '');
      _writeBands([for (final x in seed['bands'] as List) Band.fromJson(x as Map<String, dynamic>)]);
    });
  }

  /// Relaisliste von repeatermap.de aus einer Datei: die JSON-Antwort der API (auch als reine Liste),
  /// eine gespeicherte Suchseite (HTML) oder eine CSV-Datei. Ersetzt die bisherige repeatermap.de-Liste.
  (int, List<String>) importRepeatermapFile(String text) {
    final t = text.trimLeft();
    if (t.startsWith('<') || t.toLowerCase().contains('<table')) {
      return (importRepeatermapSearch(text), const <String>[]);
    }
    if (t.startsWith('{') || t.startsWith('[')) {
      final list = parseRepeatermap(t.startsWith('[') ? '{"repeaters":$t}' : t);
      if (list.isEmpty) throw const N8Exception('Keine FM- oder DMR-Relais in der Datei');
      return (_replaceRepeaters('repeatermap.de', list), const <String>[]);
    }
    return importRepeatersCsv('repeatermap.de', text);
  }

  List<Band> bands() => [
        for (final r in db.select('SELECT name, from_hz, to_hz, tx, note FROM bands ORDER BY from_hz, id'))
          Band(r['name'], r['from_hz'], r['to_hz'], r['tx'], r['note'])
      ];

  /// Mitgelieferte Frequenzlisten, danach die eigenen (Listenname mit [userListPrefix]).
  List<Preset> presets() => [
        for (final r in db.select('''SELECT * FROM (
               SELECT id, list, name, rx_hz, tx_hz, dmr, tone, rx_only, note FROM presets
               UNION ALL
               SELECT -id, ? || list, name, rx_hz, tx_hz, dmr, tone, rx_only, note FROM user_presets)
             ORDER BY id < 0, CASE WHEN id < 0 THEN list ELSE '' END, abs(id)''', [userListPrefix]))
          Preset(
            id: r['id'],
            list: r['list'],
            name: r['name'],
            rxHz: r['rx_hz'],
            txHz: r['tx_hz'],
            dmr: _b(r['dmr']),
            tone: r['tone'],
            rxOnly: _b(r['rx_only']),
            note: r['note'],
          )
      ];

  /// Talkgroups suchen (Nummer oder Name); leere Suche liefert die ersten [limit] Einträge.
  List<Talkgroup> talkgroups(String query, [int limit = 5000]) => [
        for (final r in db.select(
            'SELECT id, network, name FROM talkgroups WHERE CAST(id AS TEXT) LIKE ?1 OR name LIKE ?1 '
            'ORDER BY network, id LIMIT ?2',
            ['%${query.trim()}%', limit]))
          Talkgroup(r['id'], r['network'], r['name'])
      ];

  /// Talkgroups eines Netzes ersetzen (JSON wie die N8schicht-Liste oder `[{id, name}]`).
  int importTalkgroups(String network, String json) => _tx(() {
        db.execute('DELETE FROM talkgroups WHERE network = ?', [network]);
        return _insertTalkgroups(network, json);
      });

  int _insertTalkgroups(String network, String json) {
    final v = jsonDecode(json);
    final list = v is Map && v['results'] is List ? v['results'] as List : v as List;
    final st = db.prepare('INSERT OR REPLACE INTO talkgroups (id, network, name) VALUES (?, ?, ?)');
    var n = 0;
    for (final t in list) {
      if (t is! Map) continue;
      final id = _uint(t['id']);
      final name = ((t['name'] ?? t['callsign'] ?? '') as Object).toString().trim();
      if (id == null || id <= 0 || id > 16777215 || name.isEmpty || name == 'N/A') continue;
      st.execute([id, network, name]);
      n++;
    }
    st.close();
    return n;
  }

  /// Eigene Frequenzliste anlegen oder ersetzen.
  int saveUserList(String list, List<Preset> items) {
    final name = _userList(list);
    if (name.isEmpty) throw const N8Exception('Bitte einen Namen für die Liste angeben');
    return _tx(() {
      db.execute('DELETE FROM user_presets WHERE list = ?', [name]);
      final st = db.prepare(
          'INSERT INTO user_presets (list, name, rx_hz, tx_hz, dmr, tone, rx_only, note) VALUES (?, ?, ?, ?, ?, ?, ?, ?)');
      for (final p in items) {
        st.execute([name, p.name, p.rxHz, p.txHz, _i(p.dmr), p.tone, _i(p.rxOnly), p.note]);
      }
      st.close();
      return items.length;
    });
  }

  /// Eigene Frequenzliste löschen.
  int deleteUserList(String list) {
    db.execute('DELETE FROM user_presets WHERE list = ?', [_userList(list)]);
    return db.updatedRows;
  }

  static String _userList(String list) {
    var l = list.trim();
    while (l.startsWith(userListPrefix)) {
      l = l.substring(userListPrefix.length);
    }
    return l.trim();
  }

  /// Relais einer Quelle ersetzen (Format `{"rptrs": [...]}` von RadioID bzw. FreeRadioID).
  int importRepeaters(String source, String json) => _replaceRepeaters(source, parseRepeaters(source, json));

  /// Relais von repeatermap.de ersetzen (Format `{"repeaters": [...]}`, FM und DMR).
  int importRepeatermap(String json) => _replaceRepeaters('repeatermap.de', parseRepeatermap(json));

  /// Ergebnis der Umkreissuche von repeatermap.de übernehmen (ersetzt die bisherige repeatermap.de-Liste).
  int importRepeatermapSearch(String html) => _replaceRepeaters('repeatermap.de', parseRepeatermapSearch(html));

  /// Eigene Relaisliste aus CSV ersetzen. Liefert Anzahl und Hinweise zu übersprungenen Zeilen.
  (int, List<String>) importRepeatersCsv(String source, String csv) {
    final (list, notes) = parseRepeatersCsv(source, csv);
    if (list.isEmpty) throw N8Exception('Keine Relais erkannt. ${notes.firstOrNull ?? ''}');
    return (_replaceRepeaters(source, list), notes);
  }

  /// Quellen der Relaisliste mit Anzahl.
  List<(String, int)> repeaterSources() => [
        for (final r in db.select('SELECT source, COUNT(*) AS n FROM repeaters GROUP BY source ORDER BY source'))
          (r['source'] as String, r['n'] as int)
      ];

  int deleteRepeaterSource(String source) {
    db.execute('DELETE FROM repeaters WHERE source = ?', [source]);
    return db.updatedRows;
  }

  int _replaceRepeaters(String source, List<Repeater> list) => _tx(() {
        db.execute('DELETE FROM repeaters WHERE source = ?', [source]);
        final st = db.prepare('INSERT INTO repeaters (source, callsign, rx_hz, tx_hz, color_code, city, country, '
            'network, mode, tone, lat, lon) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)');
        for (final r in list) {
          st.execute([source, r.callsign, r.rxHz, r.txHz, r.colorCode, r.city, r.country, r.network, r.mode, r.tone, r.lat, r.lon]);
        }
        st.close();
        return list.length;
      });

  /// Relais suchen (Rufzeichen, Ort, Land, Netz); nur Frequenzen, die die Geräte können.
  List<Repeater> repeaters(String query, [int limit = 500]) => findRepeaters(RepeaterQuery(text: query), limit);

  /// Relais mit Filter nach Art (FM/DMR) und Umkreis um den eigenen Standort (sortiert nach Entfernung).
  List<Repeater> findRepeaters(RepeaterQuery q, [int limit = 500]) {
    final rows = db.select(
        'SELECT source, callsign, rx_hz, tx_hz, color_code, city, country, network, mode, tone, lat, lon '
        'FROM repeaters WHERE (callsign LIKE ?1 OR city LIKE ?1 OR country LIKE ?1 OR network LIKE ?1) '
        "AND (?2 = '' OR mode = ?2) "
        'AND ((rx_hz BETWEEN 136000000 AND 174000000) OR (rx_hz BETWEEN 400000000 AND 480000000)) '
        'ORDER BY country, city, callsign LIMIT ?3',
        ['%${q.text.trim()}%', q.mode.trim(), q.near != null ? 50000 : limit]);
    var v = [
      for (final r in rows)
        Repeater(
          source: r['source'],
          callsign: r['callsign'],
          rxHz: r['rx_hz'],
          txHz: r['tx_hz'],
          colorCode: r['color_code'],
          city: r['city'],
          country: r['country'],
          network: r['network'],
          mode: r['mode'],
          tone: r['tone'],
          lat: (r['lat'] as num?)?.toDouble(),
          lon: (r['lon'] as num?)?.toDouble(),
        )
    ];
    final me = q.near;
    if (me != null) {
      for (final r in v) {
        if (r.lat != null && r.lon != null) r.distanceKm = distanceKm(me, (r.lat!, r.lon!));
      }
      if (q.radiusKm > 0) v = v.where((r) => r.distanceKm != null && r.distanceKm! <= q.radiusKm).toList();
      v.sort((a, b) => (a.distanceKm ?? double.maxFinite).compareTo(b.distanceKm ?? double.maxFinite));
      if (v.length > limit) v = v.sublist(0, limit);
    }
    return v;
  }

  int get repeaterCount => db.select('SELECT COUNT(*) AS n FROM repeaters').first['n'] as int;

  /// DMR-IDs einer Quelle ersetzen. IDs, die in mehreren Listen stehen, behalten den Eintrag der
  /// zuletzt importierten Quelle.
  int importDmrIds(String source, List<DmrId> ids) => _tx(() {
        db.execute('DELETE FROM dmr_ids WHERE source = ?', [source]);
        final st = db.prepare('INSERT INTO dmr_ids (id, callsign, name, source) VALUES (?, ?, ?, ?) '
            'ON CONFLICT(id) DO UPDATE SET callsign = excluded.callsign, name = excluded.name, source = excluded.source');
        for (final e in ids) {
          st.execute([e.id, e.callsign, e.name, source]);
        }
        st.close();
        return ids.length;
      });

  IdStats idStats() {
    int count(String? src) => src == null
        ? db.select('SELECT COUNT(*) AS n FROM dmr_ids').first['n'] as int
        : db.select('SELECT COUNT(*) AS n FROM dmr_ids WHERE source = ?', [src]).first['n'] as int;
    return IdStats(count(null), count('FreeRadioID'), count('RadioID'), count('N8schicht'));
  }

  /// Eine DMR-ID oder ein Rufzeichen nachschlagen.
  List<DmrId> findIds(String query, [int limit = 50]) {
    final q = query.trim().toUpperCase();
    return [
      for (final r in db.select(
          'SELECT id, callsign, name FROM dmr_ids WHERE CAST(id AS TEXT) = ? OR callsign LIKE ? ORDER BY id LIMIT ?',
          [q, '$q%', limit]))
        DmrId(r['id'], r['callsign'], r['name'])
    ];
  }

  /// DMR-IDs bestimmter Quellen (leer = alle).
  List<DmrId> dmrIdsFrom(List<String> sources) {
    if (sources.isEmpty) return allDmrIds();
    final marks = List.filled(sources.length, '?').join(', ');
    return [
      for (final r in db.select('SELECT id, callsign, name FROM dmr_ids WHERE source IN ($marks) ORDER BY id', sources))
        DmrId(r['id'], r['callsign'], r['name'])
    ];
  }

  List<DmrId> allDmrIds() => [
        for (final r in db.select('SELECT id, callsign, name FROM dmr_ids ORDER BY id')) DmrId(r['id'], r['callsign'], r['name'])
      ];
}

int? _uint(Object? v) => switch (v) {
      int i => i,
      double d when d == d.roundToDouble() => d.toInt(),
      String s => int.tryParse(s.trim()),
      _ => null,
    };

String _text(Object? v) => switch (v) {
      String s => s,
      int i => '$i',
      double d => '$d',
      _ => '',
    };

int? _mhz(String s) {
  final v = double.tryParse(s.trim());
  return v == null ? null : (v * 1000000).round();
}

/// Ganzzahl 0 bis 255, sonst null.
int? _u8(String s) {
  if (!RegExp(r'^\+?[0-9]+$').hasMatch(s)) return null;
  final v = int.tryParse(s);
  return v != null && v <= 255 ? v : null;
}

const _u32max = 0xFFFFFFFF;

/// Relaisliste im RadioID-Format lesen.
List<Repeater> parseRepeaters(String source, String json) {
  final v = jsonDecode(json);
  if (v is! Map || v['rptrs'] is! List) throw const N8Exception('Relaisliste: unerwartetes Format');
  final out = <Repeater>[];
  for (final r in v['rptrs'] as List) {
    if (r is! Map) continue;
    final rx = _mhz(_text(r['frequency']));
    if (rx == null) continue;
    final tx = rx + (_mhz(_text(r['offset'])) ?? 0);
    if (rx <= 0 || tx <= 0 || rx > _u32max || tx > _u32max) continue;
    out.add(Repeater(
      source: source,
      callsign: _text(r['callsign']).trim(),
      rxHz: rx,
      txHz: tx,
      colorCode: math.min(_u8(_text(r['color_code'])) ?? 1, 15),
      city: _text(r['city']).trim(),
      country: _text(r['country']).trim(),
      network: _text(r['ipsc_network']).trim(),
    ));
  }
  return out;
}

/// Relaisliste von repeatermap.de lesen (`{"repeaters": [{call, mode, rx, tx, lat, lon, qth}]}`).
/// Nur FM und DMR, denn mehr können die Geräte nicht.
List<Repeater> parseRepeatermap(String json) {
  final v = jsonDecode(json);
  if (v is! Map || v['repeaters'] is! List) throw const N8Exception('repeatermap.de: unerwartete Antwort');
  double? number(Object? x) => switch (x) {
        num n => n.toDouble(),
        String s => double.tryParse(s.trim().replaceAll(',', '.')),
        _ => null,
      };
  String text(Object? x) => x is String ? x.trim() : '';
  final out = <Repeater>[];
  for (final r in v['repeaters'] as List) {
    if (r is! Map) continue;
    final mode = text(r['mode']).toLowerCase();
    if (mode != 'fm' && mode != 'dmr') continue;
    final rxf = number(r['rx']), txf = number(r['tx']);
    if (rxf == null || txf == null) continue;
    var rx = (rxf * 1e6).round(), tx = (txf * 1e6).round();
    if (rx <= 0 || tx <= 0 || rx > _u32max || tx > _u32max) continue;
    // Empfangen wird auf der Relais-Ausgabe; in DL liegt die Ausgabe über der Eingabe
    if (rx < tx && (tx - rx == 600000 || tx - rx == 7600000)) (rx, tx) = (tx, rx);
    final cc = number(r['cc']);
    final lat = number(r['lat']), lon = number(r['lon']);
    out.add(Repeater(
      source: 'repeatermap.de',
      callsign: text(r['call']).toUpperCase(),
      rxHz: rx,
      txHz: tx,
      colorCode: math.min(cc == null ? 1 : cc.clamp(0, 255).toInt(), 15),
      city: text(r['qth']),
      country: 'Germany',
      network: text(r['network']),
      mode: mode,
      tone: normalizeTone(text(r['ctcss']).replaceAll('Hz', '')),
      lat: lat == 0 ? null : lat,
      lon: lon == 0 ? null : lon,
    ));
  }
  return out;
}

/// Umkreissuche von repeatermap.de (`search.php?q=<Locator>`, ohne API-Schlüssel) lesen.
/// Die Seite liefert eine HTML-Tabelle: Rufzeichen, RX (MHz) = Relais-Eingabe, TX (MHz) = Relais-Ausgabe,
/// Mode, QTH, Locator, Entfernung (km). Nur FM und DMR, denn mehr können die Geräte nicht.
List<Repeater> parseRepeatermapSearch(String html) {
  String clean(String s) => s
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAllMapped(RegExp(r'&#(x?)([0-9a-fA-F]+);'),
          (m) => String.fromCharCode(int.tryParse(m[2]!, radix: m[1]!.isEmpty ? 10 : 16) ?? 32))
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&auml;', 'ä')
      .replaceAll('&ouml;', 'ö')
      .replaceAll('&uuml;', 'ü')
      .replaceAll('&Auml;', 'Ä')
      .replaceAll('&Ouml;', 'Ö')
      .replaceAll('&Uuml;', 'Ü')
      .replaceAll('&szlig;', 'ß')
      .replaceAll('&quot;', '"')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&amp;', '&')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  double? num(String s) => double.tryParse(s.replaceAll(RegExp(r'[^0-9,.\-]'), '').replaceAll(',', '.'));
  final rowRe = RegExp(r'<tr[^>]*>(.*?)</tr>', caseSensitive: false, dotAll: true);
  final cellRe = RegExp(r'<t([hd])[^>]*>(.*?)</t[hd]>', caseSensitive: false, dotAll: true);
  Map<String, int>? cols;
  final out = <Repeater>[];
  for (final row in rowRe.allMatches(html)) {
    final cells = [for (final c in cellRe.allMatches(row[1]!)) clean(c[2]!)];
    if (cells.isEmpty) continue;
    final low = cells.map((c) => c.toLowerCase()).toList();
    if (low.any((c) => c.startsWith('rufzeichen') || c.startsWith('callsign'))) {
      int find(bool Function(String) f) => low.indexWhere(f);
      cols = {
        'call': find((c) => c.startsWith('rufzeichen') || c.startsWith('callsign')),
        'rx': find((c) => c.startsWith('rx')),
        'tx': find((c) => c.startsWith('tx')),
        'mode': find((c) => c.startsWith('mode') || c.startsWith('betriebsart')),
        'qth': find((c) => c.startsWith('qth') || c.startsWith('ort')),
        'loc': find((c) => c.startsWith('locator')),
        'dist': find((c) => c.startsWith('entfernung') || c.startsWith('distance')),
      };
      continue;
    }
    final c = cols;
    if (c == null || c['rx']! < 0 || c['tx']! < 0) continue;
    String get(String k) => c[k]! >= 0 && c[k]! < cells.length ? cells[c[k]!] : '';
    final mode = get('mode').toLowerCase();
    if (mode != 'fm' && mode != 'dmr') continue;
    final inp = num(get('rx')), outp = num(get('tx'));
    if (inp == null || outp == null) continue;
    final rx = (outp * 1e6).round(), tx = (inp * 1e6).round();
    if (rx <= 0 || tx <= 0 || rx > _u32max || tx > _u32max) continue;
    final loc = get('loc').replaceAll(' ', '');
    final p = locatorToLatLon(loc);
    out.add(Repeater(
      source: 'repeatermap.de',
      callsign: get('call').split(' ').first.toUpperCase(),
      rxHz: rx,
      txHz: tx,
      colorCode: 1,
      city: get('qth'),
      country: 'Germany',
      network: '',
      mode: mode,
      tone: '',
      lat: p?.$1,
      lon: p?.$2,
      distanceKm: num(get('dist')),
    ));
  }
  if (cols == null) throw const N8Exception('repeatermap.de: keine Relaistabelle in der Antwort');
  return out;
}

/// Eigene Relaisliste aus CSV lesen (Spalten werden am Namen erkannt, deutsch oder englisch).
(List<Repeater>, List<String>) parseRepeatersCsv(String source, String csv) {
  if (csv.startsWith('﻿')) csv = csv.substring(1);
  final lines = csv.split('\n').map((l) => l.endsWith('\r') ? l.substring(0, l.length - 1) : l).where((l) => l.trim().isNotEmpty).toList();
  if (lines.isEmpty) return (<Repeater>[], ['Datei ist leer']);
  final sep = guessSeparator(lines.first);
  final h = splitCsvLine(lines.first, sep).map((s) => s.trim()).toList();
  int? col(List<String> n) => column(h, n);
  final cCall = col(['rufzeichen', 'callsign', 'call', 'name']);
  final cRx = col(['ausgabe', 'output', 'rx', 'rx mhz', 'frequency', 'frequenz', 'downlink']);
  final cTx = col(['eingabe', 'input', 'tx', 'tx mhz', 'uplink']);
  final cOff = col(['ablage', 'offset', 'shift']);
  final cTone = col(['ctcss', 'ton', 'tone', 'subton', 'pl']);
  final cMode = col(['art', 'mode', 'betriebsart', 'typ', 'type']);
  final cCity = col(['ort', 'qth', 'city', 'standort', 'location']);
  final cCountry = col(['land', 'country']);
  final cCc = col(['cc', 'color code', 'colorcode']);
  final cLat = col(['lat', 'latitude', 'breite']);
  final cLon = col(['lon', 'lng', 'longitude', 'laenge', 'länge']);
  final cLoc = col(['locator', 'loc', 'qth-locator']);
  final cNet = col(['netz', 'network', 'netzwerk']);
  if (cRx == null) return (<Repeater>[], ['Spalte für die Ausgabe-/Empfangsfrequenz fehlt']);
  const otherDigital = ['c4fm', 'ysf', 'fusion', 'd-star', 'dstar', 'tetra', 'p25', 'nxdn', 'm17', 'dpmr'];
  final out = <Repeater>[], notes = <String>[];
  for (var i = 1; i < lines.length; i++) {
    final f = splitCsvLine(lines[i], sep);
    String get(int? c) => c != null && c < f.length ? f[c] : '';
    final rx = parseFreq(get(cRx));
    if (rx == null) {
      notes.add('Zeile ${i + 1}: Frequenz fehlt');
      continue;
    }
    var tx = parseFreq(get(cTx));
    if (tx == null) {
      var o = double.tryParse(get(cOff).replaceAll(',', '.')) ?? 0;
      if (o.abs() < 1000) o *= 1e6;
      tx = math.max(0.0, (rx + o).roundToDouble()).toInt();
    }
    final m = get(cMode).toLowerCase();
    String mode;
    if (m.contains('dmr') && !m.contains('dpmr')) {
      mode = 'dmr';
    } else if (otherDigital.any(m.contains)) {
      continue;
    } else if (m.isEmpty || m.contains('fm') || m.contains('analog')) {
      mode = 'fm';
    } else {
      continue; // D-Star, C4FM, TETRA … können die Geräte nicht
    }
    double? num(String s) => double.tryParse(s.trim().replaceAll(',', '.'));
    var lat = num(get(cLat)), lon = num(get(cLon));
    if (lat == null) {
      final p = locatorToLatLon(get(cLoc));
      if (p != null) (lat, lon) = p;
    }
    out.add(Repeater(
      source: source,
      callsign: get(cCall).toUpperCase(),
      rxHz: rx,
      txHz: tx,
      colorCode: math.min(_u8(get(cCc)) ?? 1, 15),
      city: get(cCity),
      country: get(cCountry),
      network: get(cNet),
      mode: mode,
      tone: normalizeTone(get(cTone)),
      lat: lat,
      lon: lon,
    ));
  }
  return (out, notes);
}
