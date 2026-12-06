/// Neueste N8-Firmware direkt aus dem GitHub-Release laden: passendes Asset je Gerät und Firmware-Linie.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'errors.dart';
import 'model.dart';
import 'tyt.dart';

/// Release-Liste des Projekts (neuestes zuerst).
const githubReleases = 'https://api.github.com/repos/dhartmann1979/N8-OpenGD77/releases?per_page=10';

/// Firmware-Linien, die der CPS aus dem Release anbietet.
enum FirmwareLine {
  openN8('OpenN8', 'OpenGD77 für DM-1701 und RT3S im N8-Design; Codec lokal aus der offiziellen TYT MD-9600 v26.45'),
  dmrRtx('N8-DMR-RTX', 'eigene N8-Firmware mit freiem N8-Vocoder, kein Codec nötig'),
  next('N8-OpenGD77-NEXT', 'OpenGD77 Stand 2023 mit DMR, Talker Alias und APRS-Position; Codec aus GD-77 4.3.6'),
  classic('N8-OpenGD77', 'klassisches OpenGD77; Codec aus GD-77 3.1.1'),
  openrtx('N8-OpenRTX', 'OpenRTX: FM und M17, kein DMR');

  final String label;
  final String note;
  const FirmwareLine(this.label, this.note);
}

/// Ein Gerät im GitHub-Flasher: wie es geflasht wird (MK22 oder STM32) und wie es in Asset-Namen heißt.
enum FlashTarget {
  gd77('Radioddity GD-77', 'GD77', mk22: Radio.gd77),
  gd77s('Radioddity GD-77S', 'GD77s', mk22: Radio.gd77s),
  dm1801('Baofeng DM-1801 / DM-860', 'DM1801', mk22: Radio.dm1801),
  dm1801a('Baofeng DM-1801A', 'DM1801A', mk22: Radio.dm1801),
  rd5r('Baofeng RD-5R / DM-5R Tier 2', 'RD5R', mk22: Radio.rd5r),
  rt3s('Retevis RT3S / TYT MD-UV380/390', 'RT3S', stm: StmRadio.mdUv380),
  rt3s10w('TYT MD-UV380/390 Plus (10 W)', 'RT3S-10W', stm: StmRadio.mdUv380),
  dm1701('Baofeng DM-1701 / Retevis RT84', 'DM1701', stm: StmRadio.dm1701),
  md9600('TYT MD-9600 / Retevis RT90', 'MD9600', stm: StmRadio.md9600),
  md380('TYT MD-380/390', 'MD380', stm: StmRadio.md380);

  final String label;
  final String tag;
  final Radio? mk22;
  final StmRadio? stm;
  const FlashTarget(this.label, this.tag, {this.mk22, this.stm});

  /// Mögliche Asset-Namen je Linie, bevorzugte zuerst.
  List<String> assetNames(FirmwareLine line) => switch (line) {
    FirmwareLine.openN8 => switch (this) {
      rt3s || rt3s10w || dm1701 => ['OpenN8-$tag-nocodec.bin'],
      _ => const [],
    },
    FirmwareLine.dmrRtx => switch (this) {
      rt3s || rt3s10w => ['N8-DMR-RTX-RT3S-MD-UV380.bin', 'N8-DMR-RTX-MDUV380.bin', 'N8-DMR-RTX-RT3S.bin'],
      dm1801a => ['N8-DMR-RTX-DM1801A.bin', 'N8-DMR-RTX-DM1801.bin'],
      gd77s => ['N8-DMR-RTX-GD77s.bin', 'N8-DMR-RTX-GD77S.bin'],
      _ => ['N8-DMR-RTX-$tag.bin'],
    },
    FirmwareLine.next => mk22 == null ? const [] : ['N8-OpenGD77-NEXT-$tag-nocodec.bin'],
    FirmwareLine.classic => switch (this) {
      dm1801a => ['N8-OpenGD77-DM1801-nocodec.bin'],
      _ when mk22 != null => ['N8-OpenGD77-$tag-nocodec.bin'],
      _ => const [],
    },
    FirmwareLine.openrtx => stm == null ? const [] : [stm!.artifact],
  };
}

class ReleaseAsset {
  final String name;
  final String url;
  final int size;
  const ReleaseAsset(this.name, this.url, this.size);
}

class Release {
  final String tag;
  final String name;
  final bool prerelease;
  final List<ReleaseAsset> assets;
  const Release(this.tag, this.name, this.prerelease, this.assets);

  /// Passendes Asset für Gerät und Linie, oder null.
  ReleaseAsset? find(FlashTarget t, FirmwareLine line) {
    for (final n in t.assetNames(line)) {
      for (final a in assets) {
        if (a.name.toLowerCase() == n.toLowerCase()) return a;
      }
    }
    return null;
  }

  /// Linien, die es in diesem Release für das Gerät gibt.
  List<FirmwareLine> linesFor(FlashTarget t) => [
    for (final l in FirmwareLine.values)
      if (find(t, l) != null) l,
  ];
}

/// GitHub-Antwort (Liste von Releases) lesen.
List<Release> parseReleases(String json) {
  final out = <Release>[];
  for (final r in jsonDecode(json) as List) {
    if (r is! Map || r['draft'] == true) continue;
    out.add(
      Release('${r['tag_name'] ?? ''}', '${r['name'] ?? r['tag_name'] ?? ''}', r['prerelease'] == true, [
        for (final a in (r['assets'] as List? ?? const []))
          if (a is Map) ReleaseAsset('${a['name']}', '${a['browser_download_url']}', (a['size'] as num?)?.toInt() ?? 0),
      ]),
    );
  }
  return out;
}

/// Neuestes veröffentlichtes Release (ohne Vorabversionen, außer es gibt nur solche).
Future<Release> latestRelease({http.Client? client}) async {
  final c = client ?? http.Client();
  try {
    final r = await c
        .get(Uri.parse(githubReleases), headers: {'Accept': 'application/vnd.github+json', 'User-Agent': 'N8-OpenGD77-CPS'})
        .timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) throw N8Exception('GitHub: HTTP ${r.statusCode}');
    final all = parseReleases(utf8.decode(r.bodyBytes));
    if (all.isEmpty) throw const N8Exception('GitHub: kein Release gefunden');
    return all.firstWhere((x) => !x.prerelease, orElse: () => all.first);
  } on N8Exception {
    rethrow;
  } catch (e) {
    throw N8Exception('GitHub nicht erreichbar: $e');
  } finally {
    if (client == null) c.close();
  }
}

/// Asset herunterladen, mit Fortschritt (0..1).
Future<Uint8List> downloadAsset(ReleaseAsset a, {void Function(double)? progress, http.Client? client}) async {
  final c = client ?? http.Client();
  try {
    final req = http.Request('GET', Uri.parse(a.url))..headers['User-Agent'] = 'N8-OpenGD77-CPS';
    final res = await c.send(req).timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) throw N8Exception('${a.name}: HTTP ${res.statusCode}');
    final total = res.contentLength ?? a.size;
    final b = BytesBuilder(copy: false);
    await for (final chunk in res.stream.timeout(const Duration(seconds: 60))) {
      b.add(chunk);
      if (total > 0) progress?.call(b.length / total);
    }
    final out = b.takeBytes();
    if (a.size > 0 && out.length != a.size) throw N8Exception('${a.name}: unvollständig (${out.length} von ${a.size} Bytes)');
    return out;
  } on N8Exception {
    rethrow;
  } catch (e) {
    throw N8Exception('${a.name}: $e');
  } finally {
    if (client == null) c.close();
  }
}
