/// SGL-Container des Hersteller-Bootloaders (GD-77-Familie).
///
/// Verfahren nach `bin2sgl.c` (Kai Ludwig DG4KLU) bzw. `codec_dat_files_creator.c`
/// (Roger Clark VK3KYY, Daniel F1RMB), BSD-Lizenz.
library;

import 'dart:typed_data';

import 'data.g.dart' as data;
import 'errors.dart';
import 'model.dart';

const _tableWrap = 0x7fff;

int encryptByte(int b, int key) {
  final d = (b ^ key) & 0xFF;
  final r = ((d >> 3) | (d << 5)) & 0xFF;
  return (~r) & 0xFF;
}

int decryptByte(int c, int key) {
  final n = (~c) & 0xFF;
  return (((n << 3) | (n >> 5)) & 0xFF) ^ key;
}

/// Verschlüsselt ein Roh-Image für den Bootloader (ohne SGL-Header).
Uint8List encryptPayload(Radio radio, List<int> image) {
  final ids = radio.ids;
  final table = data.sglTable;
  var shift = ids.sglShift;
  final out = Uint8List(ids.sglLength);
  for (var i = 0; i < ids.sglLength; i++) {
    // Hinter dem Image wird mit 0xFF aufgefüllt (wie bin2sgl).
    final b = i < image.length ? image[i] : 0xFF;
    out[i] = encryptByte(b, table[shift]);
    shift++;
    if (shift >= _tableWrap) shift = 0;
  }
  return out;
}

/// Vollständige `.sgl`-Datei (Header + verschlüsselte Nutzdaten).
Uint8List buildSglFile(Radio radio, List<int> image) =>
    Uint8List.fromList([...radio.ids.sglHeader, ...encryptPayload(radio, image)]);

class SglContents {
  final Uint8List payload;
  final Uint8List encodeKey;
  SglContents(this.payload, this.encodeKey);
}

SglContents parseSgl(Uint8List file) {
  const tag = [0x53, 0x47, 0x4C, 0x21]; // "SGL!"
  if (file.length < 0x10 || !List.generate(4, (i) => file[i] == tag[i]).every((x) => x)) {
    throw const NotSglException();
  }
  final b = List.generate(4, (i) => file[0x0C + i] ^ tag[i]);
  final offset = b[0] + 256 * b[1];
  final xor = [b[2], b[3]];
  final start = offset + 6;
  if (start + 512 > file.length) throw const BadSglException('Header abgeschnitten');
  final hdr = List.generate(512, (i) => file[start + i] ^ xor[i % 2]);
  final length = hdr[0] | hdr[1] << 8 | hdr[2] << 16 | hdr[3] << 24;
  if (length == 0 || length > file.length) throw const BadSglException('Längenangabe ungültig');
  return SglContents(Uint8List.sublistView(file, file.length - length),
      Uint8List.fromList([hdr[0x5D], hdr[0x5E], hdr[0x5F], hdr[0x60]]));
}

Uint8List decryptPayload(List<int> payload, int startShift) {
  final table = data.sglTable;
  var shift = startShift;
  final out = Uint8List(payload.length);
  for (var i = 0; i < payload.length; i++) {
    out[i] = decryptByte(payload[i], table[shift]);
    shift++;
    if (shift >= _tableWrap) shift = 0;
  }
  return out;
}
