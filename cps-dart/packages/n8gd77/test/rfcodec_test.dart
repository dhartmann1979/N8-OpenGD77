// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Die N8schicht
//
// Codec-Einbau für N8-GD-88 (DM-1701, RT3S): gegen die Python-Referenz von N8-GD-88. Die Testdateien sind synthetisch
// (Zufallsinhalt im Aufbau echter Spenderdateien) und entstehen mit
//   python3 tools/gen_rfcodec.py <n8-gd-88> --vectors <dir>   und   RFCODEC_VECTORS=<dir> dart test
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:n8gd77/n8gd77.dart';
import 'package:n8gd77/src/bytes.dart';
import 'package:test/test.dart';

void main() {
  test('BL kodieren und dekodieren', () {
    final b = Uint8List(4);
    for (final (at, target) in [(0x080D0000, 0x080E2200), (0x080E0000, 0x080D0010), (0x08010000, 0x08010004)]) {
      putBl(b, 0, at, target);
      expect(blTarget(b, 0, at), target);
    }
  });

  test('CRC-32 wie zlib', () {
    expect(crc32(ascii.encode('123456789')), 0xCBF43926);
  });

  test('ausgelieferte Profile laden', () {
    final db = RfCodecData.shipped;
    expect(db.profiles.where((p) => p['board'] == 'dm1701'), isNotEmpty);
    expect(db.profiles.where((p) => p['board'] == 'mduv380'), isNotEmpty);
    // Daniels Spender für die DM-1701
    expect(db.find('d8a653307222e576ee416ab6d4704d14758fa71c1b0e826ffd840f26266cf11f', 'dm1701'), isNotNull);
    for (final p in db.profiles) {
      expect(db.maps.containsKey(p['map']), isTrue, reason: '${p['name']}');
    }
  });

  final dir = Platform.environment['RFCODEC_VECTORS'];
  test('synthetische Spender wie die Python-Referenz', () {
    final index = jsonDecode(File('$dir/index.json').readAsStringSync()) as List;
    final image = File('$dir/image.bin').readAsBytesSync();
    for (var i = 0; i < index.length; i++) {
      final c = index[i] as Map<String, dynamic>;
      final db = RfCodecData(c['data'] as Map<String, dynamic>);
      final stock = File('$dir/stock$i.bin').readAsBytesSync();
      final key = File('$dir/key$i.bin').readAsBytesSync();
      final want = File('$dir/merged$i.bin').readAsBytesSync();
      final got = rfMerge(image, stock, c['board'] as String, db: db, key: key);
      expect(got.length, want.length, reason: 'Fall $i');
      expect(bytesEqual(got, want), isTrue, reason: 'Fall $i (${c['board']})');
    }
  }, skip: dir == null ? 'RFCODEC_VECTORS nicht gesetzt' : false);
}
