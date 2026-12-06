// Zustand der App: Datenbank, Codeplug, Einstellungen, Geräte und laufende Aufgaben.
import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:n8gd77/n8gd77.dart';
import 'package:n8gd77/freifunk.dart' as ff;
import 'package:path_provider/path_provider.dart';

import 'io/devices.dart';

const appVersion = '0.14.1';

String mhzText(int hz) {
  var s = (hz / 1e6).toStringAsFixed(5);
  if (s.endsWith('00')) {
    s = s.substring(0, s.length - 2);
  } else if (s.endsWith('0')) {
    s = s.substring(0, s.length - 1);
  }
  return s;
}

int? toHz(String s) {
  final v = double.tryParse(s.trim().replaceAll(',', '.'));
  return v == null ? null : (v * 1e6).round();
}

String deNum(int n) {
  final s = '$n';
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

const bandTx = {
  'afu': 'mit Amateurfunk-Zulassung',
  'pmr446': 'lizenzfrei (Freifunk)',
  'freenet': 'lizenzfrei (Freifunk)',
  'nein': 'nur Empfang',
};

/// Freifunk-Band einer Frequenz ("PMR446", "Freenet") oder null.
String? ffBandName(int hz) => ff.band(hz)?.label;

/// Zugelassener Freifunk-Kanal ("PMR446 Kanal 3") oder null.
String? ffChannelName(int hz) {
  final c = ff.channel(hz);
  return c == null ? null : '${c.$1.label} Kanal ${c.$2}';
}

class AppMessage {
  final String text;
  final bool bad;
  AppMessage(this.text, {this.bad = false});
}

class AppState extends ChangeNotifier {
  late Store store;
  late String dataDir;
  late String dbPath;
  bool ready = false;
  String? startError;

  Codeplug cp = Codeplug();
  bool freifunk = false;
  bool hasDeviceImage = false;
  Map<int, List<String>> notes = {};
  List<Band> bands = [];
  List<Preset> presets = [];
  Map<String, String> settings = {};
  IdStats idStats = const IdStats(0, 0, 0, 0);
  bool expert = false;

  ScanResult scan = const ScanResult([], null, null);
  String? port;

  /// Zuletzt mit dem Gerät ausgetauschter Codeplug: Grundlage für das schnelle Schreiben.
  Uint8List? _onDevice;
  String? _onDevicePort;

  bool busy = false;
  double? progress;
  String progressText = '';
  final messages = StreamController<AppMessage>.broadcast();
  String lastUpdate = '';
  List<UpdateResult> updateReport = [];

  static const settingKeys = ['repeatermap_token', ...profileKeys];

  Future<void> init() async {
    try {
      final dir = await getApplicationSupportDirectory();
      dataDir = dir.path;
      await Directory(dataDir).create(recursive: true);
      dbPath = '$dataDir${Platform.pathSeparator}n8-opengd77.sqlite';
      store = Store.open(dbPath);
      for (final k in settingKeys) {
        final v = store.setting(k);
        if (v != null) settings[k] = v;
      }
      expert = settings['expert'] == '1';
      bands = store.bands();
      presets = store.presets();
      idStats = store.idStats();
      _reload();
      ready = true;
    } catch (e) {
      startError = '$e';
    }
    notifyListeners();
    unawaited(rescan());
  }

  void _reload() {
    cp = store.loadCodeplug();
    freifunk = store.freifunkMode;
    hasDeviceImage = store.hasBaseImage;
    _computeNotes();
  }

  void _computeNotes() {
    notes = {
      for (final c in cp.channels)
        if (ff.notes(c, freifunk).isNotEmpty) c.number: ff.notes(c, freifunk),
    };
  }

  void toast(String text, {bool bad = false}) => messages.add(AppMessage(text, bad: bad));

  // ------------------------------------------------------------ Speichern

  Timer? _saveTimer;

  /// Änderungen am Codeplug übernehmen (kurz verzögert, damit Tippen nicht jedes Mal schreibt).
  void changed({bool now = false}) {
    _computeNotes();
    notifyListeners();
    _saveTimer?.cancel();
    if (now) {
      _save();
    } else {
      _saveTimer = Timer(const Duration(milliseconds: 400), _save);
    }
  }

  void _save() {
    _saveTimer?.cancel();
    _saveTimer = null;
    try {
      store.saveCodeplug(cp);
    } catch (e) {
      toast('$e', bad: true);
    }
  }

  void flush() {
    if (_saveTimer != null) _save();
  }

  // ------------------------------------------------------------ Einstellungen

  String setting(String k, [String def = '']) => settings[k] ?? def;

  void setSetting(String k, String v) {
    settings[k] = v;
    store.setSetting(k, v);
    notifyListeners();
  }

  void setExpert(bool on) {
    expert = on;
    setSetting('expert', on ? '1' : '');
  }

  void setFreifunk(bool on) {
    store.freifunkMode = on;
    freifunk = on;
    _computeNotes();
    notifyListeners();
  }

  // ------------------------------------------------------------ Grundeinstellungen

  /// Leistungsstufe für einen neuen Kanal: die Vorgabe, auf PMR446/Freenet höchstens deren Grenze.
  int defaultPower(int txHz) {
    final d = int.tryParse(setting('def_power', '0')) ?? 0;
    final m = ff.maxPowerFor(txHz);
    if (m == null) return d;
    return d == 0 || d > m ? m : d;
  }

  int get defaultColorCode => (int.tryParse(setting('def_cc', '1')) ?? 1).clamp(0, 15);
  int get defaultTimeslot => setting('def_ts', '1') == '2' ? 2 : 1;

  /// Grundeinstellungen auf den Codeplug anwenden (Rufzeichen, DMR-ID, Betriebsart).
  String? applyBase({bool force = false}) {
    if (!force && setting('base_apply') != '1') return null;
    final done = <String>[];
    final call = setting('base_callsign').trim().toUpperCase();
    if (call.isNotEmpty && call != cp.callsign) {
      cp.callsign = cut(call, 8);
      done.add('Rufzeichen');
    }
    final id = int.tryParse(setting('base_dmr_id')) ?? 0;
    if (id > 0 && id <= 16777215 && id != cp.dmrId) {
      cp.dmrId = id;
      done.add('DMR-ID');
    }
    if (done.isNotEmpty) changed(now: true);
    final mode = setting('base_mode');
    if ((mode == 'afu' && freifunk) || (mode == 'freifunk' && !freifunk)) {
      setFreifunk(mode == 'freifunk');
      done.add('Betriebsart');
    }
    notifyListeners();
    return done.isEmpty ? null : 'Grundeinstellungen übernommen: ${done.join(', ')}';
  }

  String exportProfileJson() {
    flush();
    return exportProfile(store);
  }

  String importProfileJson(String text) {
    final r = importProfile(store, text);
    for (final k in settingKeys) {
      final v = store.setting(k);
      if (v != null) settings[k] = v;
    }
    expert = settings['expert'] == '1';
    bands = store.bands();
    presets = store.presets();
    notifyListeners();
    return 'Grundeinstellungen geladen: $r';
  }

  /// Eigenen Bandplan übernehmen (CSV oder JSON).
  int importBandplan(String text) {
    final n = store.importBandplan(text);
    bands = store.bands();
    notifyListeners();
    return n;
  }

  void resetBandplan() {
    store.resetBandplan();
    bands = store.bands();
    notifyListeners();
  }

  static const idSourceNames = ['FreeRadioID', 'N8schicht', 'RadioID'];

  List<String> get idSources {
    final v = setting('id_sources', 'FreeRadioID,N8schicht').split(',').map((s) => s.trim()).where((s) => s.isNotEmpty);
    return v.where((s) => idSourceNames.contains(s) && (s != 'RadioID' || expert)).toList();
  }

  void setIdSources(List<String> on) {
    setSetting('id_sources', on.join(','));
    setSetting('use_radioid', on.contains('RadioID') ? '1' : '');
  }

  int idCountFor(String src) => switch (src) {
        'FreeRadioID' => idStats.freeradioid,
        'N8schicht' => idStats.n8schicht,
        _ => idStats.radioid,
      };

  // ------------------------------------------------------------ Aufgaben

  /// Führt eine Aufgabe aus: sperrt die Knöpfe, zeigt Fortschritt und meldet das Ergebnis.
  Future<void> run(Future<String?> Function() task) async {
    if (busy) return;
    busy = true;
    progress = null;
    notifyListeners();
    try {
      final msg = await task();
      if (msg != null && msg.isNotEmpty) toast(msg);
    } catch (e) {
      toast('$e', bad: true);
    } finally {
      busy = false;
      progress = null;
      notifyListeners();
    }
  }

  void onProgress(double f, String text) {
    progress = f.clamp(0, 1);
    progressText = text;
    notifyListeners();
  }

  void setPort(String? p) {
    port = p;
    notifyListeners();
  }

  Future<void> rescan() async {
    try {
      scan = await runDeviceJob(scanDevices, (_, _) {});
      if (port != null && !scan.cpsPorts.contains(port)) port = null;
    } catch (_) {}
    notifyListeners();
  }

  String get deviceText {
    if (scan.cpsPorts.isNotEmpty) return 'Verbunden: ${scan.cpsPorts.first}';
    if (scan.bootloader != null || scan.dfu != null) return 'Gerät steht im Bootloader. Für den Codeplug normal einschalten.';
    return 'Einschalten und per USB anstecken.';
  }

  /// Codeplug vom Gerät lesen, Sicherung ablegen und übernehmen.
  Future<String> readDevice() async {
    flush();
    final image = await runDeviceJob(readCodeplugJob(port), onProgress);
    final dir = Directory('$dataDir${Platform.pathSeparator}sicherungen');
    await dir.create(recursive: true);
    final stamp = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final backup = File('${dir.path}${Platform.pathSeparator}codeplug-$stamp.g77');
    await backup.writeAsBytes(image);
    store.importImage(image);
    _onDevice = image;
    _onDevicePort = port ?? scan.cpsPorts.firstOrNull;
    _reload();
    final base = applyBase();
    notifyListeners();
    return 'Codeplug gelesen. Sicherung: ${backup.path}${base == null ? '' : '. $base'}';
  }

  /// Codeplug aufs Gerät schreiben (immer mit den Freifunk-Regeln). Nur Geändertes wird übertragen,
  /// wenn das Gerät in dieser Sitzung schon gelesen oder beschrieben wurde.
  Future<String> writeDevice() async {
    flush();
    final image = store.exportImage();
    final samePort = _onDevicePort != null && _onDevicePort == (port ?? scan.cpsPorts.firstOrNull);
    final prev = samePort ? _onDevice : null;
    final sw = Stopwatch()..start();
    await runDeviceJob(writeCodeplugJob(port, image, prev), onProgress);
    _onDevice = image;
    _onDevicePort = port ?? scan.cpsPorts.firstOrNull;
    final s = (sw.elapsedMilliseconds / 1000).toStringAsFixed(1).replaceAll('.', ',');
    return 'Codeplug in $s s geschrieben${prev != null ? ' (nur Änderungen)' : ''}, Gerät startet neu';
  }

  Future<String> importFile(Uint8List image) async {
    store.importImage(image);
    _onDevice = null;
    _reload();
    final base = applyBase();
    notifyListeners();
    return base == null ? 'Codeplug geöffnet' : 'Codeplug geöffnet. $base';
  }

  Uint8List exportImage() {
    flush();
    return store.exportImage();
  }

  /// DMR-IDs, Relais und Talkgroups neu laden (im Hintergrund).
  Future<String> updateLists() async {
    flush();
    final rp = ReceivePort();
    var i = 0;
    final steps = setting('use_radioid') == '1' ? 7 : 6;
    rp.listen((m) => onProgress(i++ / steps, '$m wird geladen'));
    final path = dbPath, port = rp.sendPort;
    try {
      updateReport = await _updateListsIsolate(path, port);
    } finally {
      rp.close();
    }
    idStats = store.idStats();
    presets = store.presets();
    final now = DateTime.now();
    lastUpdate =
        'Zuletzt geholt: ${now.day}.${now.month}.${now.year} ${now.hour}:${now.minute.toString().padLeft(2, '0')}';
    notifyListeners();
    final bad = updateReport.where((r) => r.error != null).length;
    return bad == 0 ? 'Listen aktualisiert' : 'Listen aktualisiert, $bad Quellen nicht erreichbar';
  }

  /// DMR-IDs der gewählten Quellen bauen und ins Gerät schreiben.
  Future<String> writeDmrIds() async {
    final path = dbPath;
    final sources = idSources;
    final textLen = int.tryParse(setting('id_len', '16')) ?? 16;
    final prefer = setting('id_prefer', '262, 263, 264, 232, 228')
        .split(RegExp(r'[ ,;]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    onProgress(0, 'DMR-IDs werden zusammengestellt');
    final (image, n, total) = await _buildDmrIdsIsolate(path, sources, textLen, prefer);
    if (total == 0) throw const N8Exception('Noch keine DMR-IDs geladen – bitte zuerst „Listen holen“');
    await runDeviceJob(writeDmrIdsJob(port, image), onProgress);
    return '${deNum(n)} von ${deNum(total)} DMR-IDs geschrieben, Gerät startet neu';
  }

  // ------------------------------------------------------------ Listen

  void reloadLists() {
    presets = store.presets();
    idStats = store.idStats();
    notifyListeners();
  }

  /// Band einer Frequenz. Überlappen sich Bereiche, gewinnt ein Sendeband vor einem reinen
  /// Empfangsband, danach der schmalste Bereich.
  Band? bandOf(int hz) {
    final hits = bands.where((b) => hz >= b.fromHz && hz <= b.toHz).toList();
    hits.sort((x, y) {
      final a = (x.tx == 'nein' ? 1 : 0) - (y.tx == 'nein' ? 1 : 0);
      return a != 0 ? a : (x.toHz - x.fromHz) - (y.toHz - y.fromHz);
    });
    return hits.firstOrNull;
  }

  String bandGroup(int hz) => bandOf(hz)?.name.split(':').first.trim() ?? '';

  // ------------------------------------------------------------ Codeplug-Helfer

  int? freeChannelNumber() {
    final used = cp.channels.map((c) => c.number).toSet();
    for (var n = 1; n <= 1024; n++) {
      if (!used.contains(n)) return n;
    }
    return null;
  }

  int? freeContactNumber() {
    final used = cp.contacts.map((c) => c.number).toSet();
    for (var n = 1; n <= 1024; n++) {
      if (!used.contains(n)) return n;
    }
    return null;
  }

  List<Contact> get groupContacts => cp.contacts.where((c) => c.callType == CallType.group).toList();

  /// Kanäle anhängen; mit [zoneName] zusätzlich als Zone(n) zu je höchstens 80 Kanälen.
  String addChannels(List<Channel> list, String? zoneName) {
    final numbers = <int>[];
    var full = false;
    for (final c in list) {
      final n = freeChannelNumber();
      if (n == null) {
        full = true;
        break;
      }
      c.number = n;
      cp.channels.add(c);
      numbers.add(n);
    }
    cp.channels.sort((a, b) => a.number.compareTo(b.number));
    var zoneText = '';
    if (zoneName != null && numbers.isNotEmpty) {
      for (var i = 0, part = 1; i < numbers.length; i += 80, part++) {
        if (cp.zones.length >= 68) {
          toast('Höchstens 68 Zonen', bad: true);
          break;
        }
        final name = numbers.length > 80 ? '${_cut(zoneName, 13)} $part' : _cut(zoneName, 16);
        cp.zones.add(Zone(name: name, channels: numbers.sublist(i, (i + 80).clamp(0, numbers.length))));
        zoneText = ' und Zone „$name“ angelegt';
      }
    }
    changed(now: true);
    return '${numbers.length} Kanäle hinzugefügt$zoneText${full ? ' – alle 1024 Kanäle sind belegt' : ''}';
  }

  /// Name einer Talkgroup aus den Listen (genaue Nummer), sonst null.
  String? talkgroupName(int id) {
    for (final t in store.talkgroups('$id', 20)) {
      if (t.id == id && t.name.isNotEmpty) return t.name;
    }
    return null;
  }

  String addContact(String name, int id, CallType type) {
    if (cp.contacts.any((c) => c.id == id && c.callType == type)) return '$name ist schon da';
    final n = freeContactNumber();
    if (n == null) return 'Alle 1024 Kontakte sind belegt';
    cp.contacts.add(Contact(number: n, name: _cut(name, 16), id: id, callType: type));
    cp.contacts.sort((a, b) => a.number.compareTo(b.number));
    changed(now: true);
    return '$name hinzugefügt';
  }

  void removeContacts(Set<int> numbers) {
    cp.contacts.removeWhere((c) => numbers.contains(c.number));
    for (final g in cp.rxGroups) {
      g.contacts.removeWhere(numbers.contains);
    }
    for (final c in cp.channels) {
      if (numbers.contains(c.contact)) c.contact = 0;
    }
    changed(now: true);
  }

  void removeChannels(Set<int> numbers) {
    cp.channels.removeWhere((c) => numbers.contains(c.number));
    for (final z in cp.zones) {
      z.channels.removeWhere(numbers.contains);
    }
    changed(now: true);
  }

  /// Zonen, die zu einer Frequenzliste gehören (gleicher Name, bei mehr als 80 Kanälen mit Teilnummer).
  List<Zone> listZones(String list) {
    final full = _cut(list, 16), part = '${_cut(list, 13)} ';
    return cp.zones
        .where((z) => z.name == full || (z.name.startsWith(part) && RegExp(r'^\d+$').hasMatch(z.name.substring(part.length))))
        .toList();
  }

  Channel channelFromPreset(Preset p, {int contact = 0}) => Channel(
        name: _cut(p.name, 16),
        rxHz: p.rxHz,
        txHz: p.txHz,
        mode: p.dmr ? Mode.dmr : Mode.fm,
        txTone: p.tone,
        rxOnly: p.rxOnly,
        power: defaultPower(p.txHz),
        colorCode: defaultColorCode,
        timeslot: defaultTimeslot,
        contact: p.dmr ? contact : 0,
      );

  @override
  void dispose() {
    flush();
    store.close();
    messages.close();
    super.dispose();
  }
}

String _cut(String s, int n) => s.length > n ? s.substring(0, n) : s;
String cut(String s, int n) => _cut(s, n);

// Isolate-Aufgaben als freie Funktionen: Ihre Closures fangen so nur die übergebenen Werte ein und
// nie AppState mit der SQLite-Datenbank, die sich nicht in ein Isolate schicken lässt.
Future<List<UpdateResult>> _updateListsIsolate(String path, SendPort port) => Isolate.run(() async {
      final s = Store.open(path, seed: false);
      try {
        return await updateAll(s, progress: port.send);
      } finally {
        s.close();
      }
    });

Future<(Uint8List, int, int)> _buildDmrIdsIsolate(String path, List<String> sources, int textLen, List<String> prefer) =>
    Isolate.run(() {
      final s = Store.open(path, seed: false);
      try {
        final ids = s.dmrIdsFrom(sources);
        final (img, n) = buildDmrIds(ids, textLen, prefer);
        return (img, n, ids.length);
      } finally {
        s.close();
      }
    });
