/// Listen aus dem Netz laden: DMR-IDs (FreeRadioID, N8schicht, RadioID), Relais und Talkgroups.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'dmrid.dart';
import 'errors.dart';
import 'store.dart';

/// DMR-IDs von FreeRadioID.net (enthält auch die RadioID-Amateurfunk-IDs).
const freeRadioIdIds = 'https://freeradioid.net/api/subscriber_ids.csv';

/// Amateurfunk-DMR-IDs von RadioID.net.
const radioIdIds = 'https://database.radioid.net/static/user.csv';

/// Relais und Hotspots von RadioID.net.
const radioIdRepeaters = 'https://radioid.net/static/rptrs.json';

/// FreeRadioID-Relais und -Talkgroups (N8schicht-Liste).
const freeRadioIdRepeaters = 'https://raw.githubusercontent.com/dhartmann1979/n8schicht/main/repeaters.json';
const freeRadioIdTalkgroups = 'https://raw.githubusercontent.com/dhartmann1979/n8schicht/main/talkgroup_ids.json';

/// DMR-IDs der N8schicht (eigene Nutzerliste).
const n8schichtIds = 'https://raw.githubusercontent.com/dhartmann1979/n8schicht/main/users.json';

/// FM- und DMR-Relais in Deutschland (API-Schlüssel auf Anfrage beim Betreiber).
const repeatermap = 'https://repeatermap.de/api/v1/repeaters.php';

/// Umkreissuche von repeatermap.de (50 km um den Locator, ohne API-Schlüssel).
const repeatermapSearch = 'https://repeatermap.de/search.php';

/// Adresse der repeatermap.de-Umkreissuche für einen Locator.
String repeatermapSearchUrl(String locator) =>
    '$repeatermapSearch?q=${Uri.encodeQueryComponent(locator.trim().toUpperCase())}';

/// Relais im Umkreis (50 km) des Locators von repeatermap.de holen; ersetzt die repeatermap.de-Liste.
Future<int> fetchRepeatermapLocator(Store store, String locator, {http.Client? client}) async {
  if (locatorToLatLon(locator) == null) throw N8Exception('Ungültiger Locator: "$locator"');
  return store.importRepeatermapSearch(await fetchText(repeatermapSearchUrl(locator), client: client));
}

const _userAgent = 'OpenN8-CPS/0.14.1';

/// Text von einer Adresse laden.
Future<String> fetchText(String url, {Map<String, String> headers = const {}, http.Client? client}) async {
  final c = client ?? http.Client();
  try {
    final r = await c
        .get(Uri.parse(url), headers: {'User-Agent': _userAgent, ...headers})
        .timeout(const Duration(minutes: 5));
    if (r.statusCode != 200) throw N8Exception('$url: HTTP ${r.statusCode}');
    return utf8.decode(r.bodyBytes, allowMalformed: true);
  } on N8Exception {
    rethrow;
  } catch (e) {
    throw N8Exception('$url: $e');
  } finally {
    if (client == null) c.close();
  }
}

/// Ergebnis einer Aktualisierung: Name der Liste mit Anzahl oder Fehlertext.
typedef UpdateResult = ({String name, int? count, String? error});

/// Alle Listen aktualisieren. Fehler einer Quelle halten die anderen nicht auf.
Future<List<UpdateResult>> updateAll(Store store,
    {void Function(String step)? progress, http.Client? client}) async {
  final report = <UpdateResult>[];
  Future<void> step(String name, Future<int> Function() f) async {
    progress?.call(name);
    try {
      report.add((name: name, count: await f(), error: null));
    } catch (e) {
      report.add((name: name, count: null, error: '$e'));
    }
  }

  Future<String> get(String url, [Map<String, String> h = const {}]) => fetchText(url, headers: h, client: client);

  // RadioID.net nur auf Wunsch: FreeRadioID enthält die Amateurfunk-IDs schon
  if (store.setting('use_radioid') == '1') {
    await step('DMR-IDs RadioID', () async => store.importDmrIds('RadioID', parseDmrIdCsv(await get(radioIdIds))));
  }
  await step('DMR-IDs FreeRadioID',
      () async => store.importDmrIds('FreeRadioID', parseDmrIdCsv(await get(freeRadioIdIds))));
  await step('DMR-IDs N8schicht',
      () async => store.importDmrIds('N8schicht', parseN8schichtUsers(await get(n8schichtIds))));
  await step('Relais RadioID', () async => store.importRepeaters('RadioID', await get(radioIdRepeaters)));
  await step('Relais FreeRadioID', () async => store.importRepeaters('FreeRadioID', await get(freeRadioIdRepeaters)));
  // repeatermap.de (FM- und DMR-Relais in DL): mit eigenem API-Schlüssel die ganze Liste,
  // sonst ohne Schlüssel die Umkreissuche (50 km) um den eigenen Locator
  final token = store.setting('repeatermap_token')?.trim() ?? '';
  final locator = store.setting('locator')?.trim() ?? '';
  if (token.isNotEmpty) {
    await step('Relais repeatermap.de (FM + DMR)',
        () async => store.importRepeatermap(await get(repeatermap, {'X-API-Token': token})));
  } else if (locatorToLatLon(locator) != null) {
    await step('Relais repeatermap.de um $locator (FM + DMR)',
        () async => store.importRepeatermapSearch(await get(repeatermapSearchUrl(locator))));
  }
  await step('Talkgroups FreeRadioID',
      () async => store.importTalkgroups('FreeRadioID', await get(freeRadioIdTalkgroups)));
  return report;
}

/// Nutzerliste der N8schicht (`{"users":[{"radio_id":..,"callsign":..,"fname":..}]}`).
List<DmrId> parseN8schichtUsers(String json) {
  final Object? v;
  try {
    v = jsonDecode(json);
  } catch (e) {
    throw N8Exception('N8schicht-Liste: $e');
  }
  if (v is! Map || v['users'] is! List) throw const N8Exception('N8schicht-Liste: Feld "users" fehlt');
  String s(Object? x) => x is String ? x : '';
  final out = <DmrId>[];
  for (final u in v['users'] as List) {
    if (u is! Map) continue;
    final raw = u['radio_id'] ?? u['id'];
    final id = switch (raw) {
      int i => i,
      String t => int.tryParse(t.trim()),
      _ => null,
    };
    if (id == null || id <= 0 || id > 0xFFFFFF) continue;
    final name = s(u['fname']).trim().isEmpty ? s(u['name']) : s(u['fname']);
    out.add(DmrId(id, s(u['callsign']).trim(), name.trim()));
  }
  return out;
}
