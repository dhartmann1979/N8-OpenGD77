// SPDX-License-Identifier: GPL-3.0-or-later
/// Firmware für die STM32-Geräte (DM-1701, MD-UV380/390 = Retevis RT3S, MD-9600, MD-380/390).
///
/// Der Hersteller-Bootloader (USB-DFU 0483:df11) nimmt die Firmware XOR-verschlüsselt mit einem
/// Schlüssel je Modell. TYT-Container (`OutSecurityBin` …) gehen unverändert hinaus, rohe Images
/// ab 0x0800C000 werden lokal verschlüsselt. Containerformat, Schlüssel und Ablauf nach radio_tool
/// (Kieran Harkin v0l, GPL-3.0). Der Bootloader (0x08000000–0x0800BFFF) wird nie berührt.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'bytes.dart';
import 'data.g.dart' as data;
import 'errors.dart';

const flashStart = 0x0800C000;
const flashEnd = 0x08100000;

const sectors = [
  (0x0800C000, 0x4000),
  (0x08010000, 0x10000),
  (0x08020000, 0x20000),
  (0x08040000, 0x20000),
  (0x08060000, 0x20000),
  (0x08080000, 0x20000),
  (0x080A0000, 0x20000),
  (0x080C0000, 0x20000),
  (0x080E0000, 0x20000),
];

final _magicBegin = Uint8List.fromList([...ascii.encode('OutSecurityBin'), 0, 0]);
final _magicEnd = ascii.encode('OutputBinDataEnd');
const _headerLen = 0x80;
const _dataOffset = 0x100;

enum StmRadio {
  dm1701('DM1701', 'Baofeng DM-1701 / Retevis RT84', 'N8-OpenRTX-DM-1701.wrapped.bin'),
  mdUv380('MDUV380', 'TYT MD-UV380/390 / Retevis RT3S', 'N8-OpenRTX-MD-UV380-390.wrapped.bin'),
  md9600('MD9600', 'TYT MD-9600 / Retevis RT90', 'N8-OpenRTX-MD-9600.wrapped.bin'),
  md380('MD380', 'TYT MD-380/390', 'N8-OpenRTX-MD-380-390.wrapped.bin');

  final String id;
  final String label;
  final String artifact;
  const StmRadio(this.id, this.label, this.artifact);

  Uint8List get key => switch (this) {
        StmRadio.dm1701 => data.tytKeyDm1701,
        StmRadio.mdUv380 => data.tytKeyUv3x0,
        StmRadio.md9600 => data.tytKeyMd9600,
        StmRadio.md380 => data.tytKeyMd380,
      };

  static StmRadio? _fromCounterMagic(List<int> m) {
    if (m.length == 2 && m[0] == 0x01) {
      return switch (m[1]) {
        0x0f => StmRadio.dm1701,
        0x18 || 0x19 => StmRadio.mdUv380, // MD-2017 nutzt den Schlüssel der MD-UV380
        0x14 => StmRadio.md9600,
        0x0d || 0x10 || 0x1b => StmRadio.md380,
        _ => null,
      };
    }
    if (m.length == 3 && m[0] == 0x02 && m[2] == 0x0c && const [0x16, 0x17, 0x18, 0x19].contains(m[1])) {
      return StmRadio.mdUv380;
    }
    return null;
  }

  static StmRadio parse(String s) {
    switch (s.toUpperCase().replaceAll(RegExp(r'[-_ /]'), '')) {
      case 'DM1701' || 'RT84':
        return StmRadio.dm1701;
      case 'MDUV380' || 'MDUV390' || 'MDUV380390' || 'UV380' || 'UV390' || 'RT3S':
        return StmRadio.mdUv380;
      case 'MD9600' || 'RT90':
        return StmRadio.md9600;
      case 'MD380' || 'MD390' || 'MD380390':
        return StmRadio.md380;
    }
    throw ArgumentError('unbekanntes STM32-Gerät: $s');
  }
}

class StmRegion {
  final int address;
  final Uint8List data;
  StmRegion(this.address, this.data);
}

class Prepared {
  final StmRadio radio;
  final bool container;
  final List<StmRegion> regions;
  Prepared(this.radio, this.container, this.regions);
  int get length => regions.fold(0, (a, r) => a + r.data.length);
}

void _xor(Uint8List d, Uint8List key) {
  for (var i = 0; i < d.length; i++) {
    d[i] ^= key[i % key.length];
  }
}

void _checkRange(int address, int len) {
  if (len == 0 || address < flashStart || address + len > flashEnd) {
    throw ProtocolException('Firmware-Bereich 0x${address.toRadixString(16)}+0x${len.toRadixString(16)} liegt außerhalb '
        'des Firmware-Flashs (Bootloader wird nie überschrieben)');
  }
}

bool _plainVectorsOk(List<int> image) {
  if (image.length < 8) return false;
  final sp = u32le(image, 0), reset = u32le(image, 4);
  final spOk = (sp >= 0x20000000 && sp <= 0x20020000) || (sp >= 0x10000000 && sp <= 0x10010000);
  return spOk && reset >= flashStart && reset < flashEnd && reset & 1 == 1;
}

Prepared _parseContainer(Uint8List file) {
  ProtocolException bad(String w) => ProtocolException('TYT-Container beschädigt: $w');
  if (file.length < _headerLen) throw bad('zu kurz');
  final len = file[0x30];
  if (len > 3) throw bad('Modellkennung');
  final radio = StmRadio._fromCounterMagic(file.sublist(0x30, 0x31 + len));
  if (radio == null) throw const ProtocolException('TYT-Container für ein unbekanntes Modell');
  var count = u32le(file, 0x7c);
  if (count == 0xFFFFFFFF) count = 1;
  if (count == 0 || count > 16) throw bad('Bereichszahl');
  final regions = <StmRegion>[];
  var at = _dataOffset;
  for (var i = 0; i < count; i++) {
    if (_headerLen + i * 8 + 8 > file.length) throw bad('Bereichstabelle');
    final address = u32le(file, _headerLen + i * 8);
    final size = u32le(file, _headerLen + i * 8 + 4);
    _checkRange(address, size);
    if (at + size > file.length) throw bad('Daten abgeschnitten');
    regions.add(StmRegion(address, Uint8List.fromList(file.sublist(at, at + size))));
    at += size;
  }
  return Prepared(radio, true, regions);
}

/// Bereitet eine Firmware-Datei für das gewählte Gerät vor.
Prepared prepareStm(Uint8List file, StmRadio radio) {
  if (startsWith(file, _magicBegin)) {
    final p = _parseContainer(file);
    if (p.radio != radio) throw ProtocolException('Die Datei ist für ${p.radio.label}, gewählt ist ${radio.label}');
    return p;
  }
  if (startsWith(file, ascii.encode('SGL!'))) {
    throw const ProtocolException('Das ist eine SGL-Datei für GD-77/DM-1801/RD-5R, nicht für STM32-Geräte');
  }
  if (!_plainVectorsOk(file)) {
    throw const ProtocolException(
        'Keine Firmware für STM32-Geräte erkannt (weder TYT-Container noch Image ab 0x0800C000)');
  }
  _checkRange(flashStart, file.length);
  final d = Uint8List.fromList(file);
  _xor(d, radio.key);
  return Prepared(radio, false, [StmRegion(flashStart, d)]);
}

List<(int, int)> sectorsFor(int address, int len) =>
    sectors.where((s) => s.$1 < address + len && s.$1 + s.$2 > address).toList();

/// Baut einen TYT-Container (für Tests und zum Weitergeben eigener Images).
Uint8List wrapStm(StmRadio radio, List<int> image) {
  final magic = switch (radio) {
    StmRadio.dm1701 => [0x01, 0x0f],
    StmRadio.mdUv380 => [0x02, 0x17, 0x0c],
    StmRadio.md9600 => [0x01, 0x14],
    StmRadio.md380 => [0x01, 0x0d],
  };
  final model = ascii.encode(switch (radio) { StmRadio.dm1701 => 'DM1701', StmRadio.md380 => 'JST51', _ => 'MD-9600' });
  final out = BytesBuilder()..add(_magicBegin);
  final field = Uint8List(16)..fillRange(0, 16, 0xff);
  field.setRange(0, model.length, model);
  field[model.length] = 0;
  field[model.length + 1] = 0;
  out.add(field);
  for (final v in [0x30000230, 0x47004000, 0, 0]) {
    out.add(le32(v));
  }
  final counter = Uint8List(76);
  for (var i = 0; i < 76; i++) {
    counter[i] = i > 0x20 ? 0xff : i;
  }
  counter.setRange(0, magic.length, magic);
  out
    ..add(counter)
    ..add(le32(1))
    ..add(le32(flashStart))
    ..add(le32(image.length));
  final head = out.toBytes();
  final res = BytesBuilder()
    ..add(head)
    ..add(List.filled(_dataOffset - head.length, 0xff));
  final d = Uint8List.fromList(image);
  _xor(d, radio.key);
  res
    ..add(d)
    ..add(List.filled(0x100 - 16, 0xff))
    ..add(_magicEnd);
  return res.toBytes();
}
