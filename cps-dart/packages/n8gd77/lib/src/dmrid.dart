/// DMR-ID-Datenbank im SPI-Flash der OpenGD77-Firmware (ab 0x30000).
///
/// 12 Byte Kopf `"ID-"`, Byte 3 = 0x4A + Satzlänge, Bytes 8..12 = Anzahl Sätze (LE). Danach
/// aufsteigend sortierte Sätze: 4 Byte ID als BCD (LE), dann Rufzeichen und Name.
library;

import 'dart:typed_data';

import 'csv.dart';
import 'plug.dart' show intToBcd;

const dmrIdFlashAddr = 0x30000;
const dmrIdMaxBytes = 0x70000 - 0x30000;
const _header = 12;

class DmrId {
  final int id;
  final String callsign;
  final String name;
  const DmrId(this.id, this.callsign, this.name);
  Map<String, dynamic> toJson() => {'id': id, 'callsign': callsign, 'name': name};
  factory DmrId.fromJson(Map<String, dynamic> j) => DmrId(j['id'], j['callsign'] ?? '', j['name'] ?? '');
}

List<int> _text(DmrId e, int len) {
  final parts = e.name.trim().split(RegExp(r'\s+'));
  final first = parts.isEmpty ? '' : parts.first;
  final s = first.isEmpty ? e.callsign : '${e.callsign} $first';
  final out = <int>[];
  for (final r in s.runes) {
    if (out.length >= len) break;
    out.add(r >= 0x20 && r < 0x7F ? r : 0x3F);
  }
  while (out.length < len) {
    out.add(0);
  }
  return out;
}

int dmrIdCapacity(int textLen) => (dmrIdMaxBytes - _header) ~/ (4 + textLen);

/// Baut das Flash-Abbild. [textLen] 6..16 (8 = nur Rufzeichen, 16 = mit Vorname). Passen nicht
/// alle hinein, werden Sätze mit bevorzugten Präfixen (z. B. 262, 263) zuerst genommen.
(Uint8List, int) buildDmrIds(List<DmrId> entries, int textLen, List<String> prefer) {
  textLen = textLen.clamp(6, 16);
  final cap = dmrIdCapacity(textLen);
  var list = entries.where((e) => e.id > 0 && e.id <= 16777215 && e.callsign.trim().isNotEmpty).toList()
    ..sort((a, b) => a.id.compareTo(b.id));
  final dedup = <DmrId>[];
  for (final e in list) {
    if (dedup.isEmpty || dedup.last.id != e.id) dedup.add(e);
  }
  list = dedup;
  if (list.length > cap) {
    bool preferred(DmrId e) {
      final s = '${e.id}';
      return prefer.any((p) => p.isNotEmpty && s.startsWith(p));
    }

    final chosen = list.where(preferred).take(cap).toList();
    chosen.addAll(list.where((e) => !preferred(e)).take(cap - chosen.length));
    chosen.sort((a, b) => a.id.compareTo(b.id));
    list = chosen;
  }
  final rec = 4 + textLen;
  final out = BytesBuilder(copy: false)
    ..add([0x49, 0x44, 0x2D, 0x4A + rec, 0x30, 0x30, 0x31, 0])
    ..add(_le32(list.length));
  for (final e in list) {
    out.add(_le32(intToBcd(e.id)));
    out.add(_text(e, textLen));
  }
  return (out.toBytes(), list.length);
}

List<int> _le32(int v) => [v & 0xFF, v >> 8 & 0xFF, v >> 16 & 0xFF, v >> 24 & 0xFF];

/// CSV im Format von radioid.net bzw. FreeRadioID (`RADIO_ID,CALLSIGN,FIRST_NAME,...`).
List<DmrId> parseDmrIdCsv(String data) {
  final out = <DmrId>[];
  for (final line in data.split('\n')) {
    final cols = splitCsvLine(line.replaceAll('\r', ''), ',');
    if (cols.isEmpty) continue;
    final id = int.tryParse(cols[0].trim());
    if (id == null) continue;
    out.add(DmrId(id, cols.length > 1 ? cols[1].trim().toUpperCase() : '', cols.length > 2 ? cols[2].trim() : ''));
  }
  return out;
}
