import 'dart:convert';
import 'dart:typed_data';

import 'data.g.dart' as data;

/// Bootloader-Kennungen je Gerät (aus Herstellerdateien bzw. USB-Mitschnitt).
class BootloaderIds {
  final Uint8List modelTag;
  final Uint8List encodeKey;
  final Uint8List modem1;
  final Uint8List modem2;
  final int sglShift;
  final int sglLength;
  final Uint8List sglHeader;
  const BootloaderIds(this.modelTag, this.encodeKey, this.modem1, this.modem2, this.sglShift,
      this.sglLength, this.sglHeader);
}

Uint8List _b(String s, [int ff = 0]) =>
    Uint8List.fromList([...latin1.encode(s), ...List.filled(ff, 0xFF)]);

/// Unterstützte OpenGD77-Geräte (MK22-Familie).
enum Radio {
  gd77('GD77', 'Radioddity GD-77', 'N8-OpenGD77-GD77-nocodec.bin'),
  gd77s('GD77S', 'Radioddity GD-77S', 'N8-OpenGD77-GD77s-nocodec.bin'),
  dm1801('DM1801', 'Baofeng DM-1801 / DM-1801A', 'N8-OpenGD77-DM1801-nocodec.bin'),
  rd5r('RD5R', 'Baofeng RD-5R', 'N8-OpenGD77-RD5R-nocodec.bin');

  final String id;
  final String label;
  final String artifact;
  const Radio(this.id, this.label, this.artifact);

  BootloaderIds get ids => switch (this) {
        Radio.gd77 => BootloaderIds(_b('DV01'), Uint8List.fromList([0x61, 0x6D, 0x6E, 0x62]),
            _b('SG-MD-760', 7), _b('MD-760', 2), 0x0807, 0x77001, data.sglHeader318),
        Radio.gd77s => BootloaderIds(_b('DV02'), Uint8List.fromList([0x6D, 0x40, 0x7D, 0x63]),
            _b('SG-MD-730', 7), _b('MD-730', 2), 0x2a8e, 0x77001, data.sglHeader120),
        Radio.dm1801 => BootloaderIds(_b('DV03'), Uint8List.fromList([0x74, 0x21, 0x44, 0x39]),
            _b('BF-DMR', 10), _b('1801', 4), 0x2c7c, 0x78001, data.sglHeader219),
        // Der RD-5R meldet sich ebenfalls als DV02, Unterscheidung nur über den Schlüssel.
        Radio.rd5r => BootloaderIds(_b('DV02'), Uint8List.fromList([0x53, 0x36, 0x37, 0x62]),
            _b('BF-5R', 11), _b('BF-5R', 3), 0x306e, 0x78001, data.sglHeader217),
      };

  static Radio? fromTag(List<int> tag) {
    for (final r in Radio.values) {
      final t = r.ids.modelTag;
      if (tag.length >= t.length && List.generate(t.length, (i) => tag[i] == t[i]).every((x) => x)) {
        return r;
      }
    }
    return null;
  }

  static Radio parse(String s) {
    switch (s.toUpperCase().replaceAll(RegExp(r'[-_ ]'), '')) {
      case 'GD77':
        return Radio.gd77;
      case 'GD77S':
        return Radio.gd77s;
      case 'DM1801' || 'DM1801A' || 'DM860':
        return Radio.dm1801;
      case 'RD5R' || 'DM5R':
        return Radio.rd5r;
    }
    throw ArgumentError('unbekanntes Gerät: $s');
  }
}
