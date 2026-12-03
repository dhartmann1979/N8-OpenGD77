/// AMBE-Codec aus der offiziellen GD-77-Firmware lokal in ein N8-Image einsetzen.
///
/// Der Codec wird **nie** mit dem Projekt verteilt. Layouts: Classic (Spender GD-77 3.1.1)
/// und Next (Spender GD-77 4.3.6).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'bytes.dart';
import 'errors.dart';
import 'sgl.dart';

const classicImageSize = 0x77000;
const nextImageSize = 0x50000 + 163984;

enum Layout {
  classic([(0x0400, 0x4000), (0x4C000, 0x77000)], classicImageSize, 0, 'GD-77 3.1.1'),
  next([(0x0400, 0x4400), (0x50000, 0x50000 + 163984)], nextImageSize, 17611, 'GD-77 4.3.6');

  final List<(int, int)> ranges;
  final int imageSize;
  final int keyStart;
  final String donor;
  const Layout(this.ranges, this.imageSize, this.keyStart, this.donor);

  static Layout? ofImage(List<int> image) => switch (image.length) {
        classicImageSize => Layout.classic,
        nextImageSize => Layout.next,
        _ => null,
      };
}

const _nextSignatures = [(0x0400, 0x0300EA81), (0x50000, 0xD01C2802)];

class OfficialFirmware {
  final Uint8List plain;
  final Layout layout;
  OfficialFirmware(this.plain, this.layout);
}

bool _vectorsOk(List<int> image) {
  if (image.length < 8) return false;
  final sp = u32le(image, 0), reset = u32le(image, 4);
  return sp >= 0x1FFF0000 && sp <= 0x20010000 && reset >= 0x4000 && reset < 0x80000 && reset & 1 == 1;
}

bool nextSignaturesOk(List<int> image) =>
    _nextSignatures.every((s) => image.length >= s.$1 + 4 && u32le(image, s.$1) == s.$2);

/// Entschlüsselt eine offizielle GD-77-Firmware und erkennt das passende Layout.
OfficialFirmware decryptOfficialFirmware(Uint8List sglFile) {
  final c = parseSgl(sglFile);
  for (final layout in Layout.values) {
    final plain = decryptPayload(c.payload, layout.keyStart);
    if (plain.length < layout.imageSize || !_vectorsOk(plain)) continue;
    if (layout == Layout.next && !nextSignaturesOk(plain)) continue;
    return OfficialFirmware(plain, layout);
  }
  throw const WrongOfficialFirmwareException('Keine passende GD-77-Firmware (3.1.1 oder 4.3.6)');
}

/// Kennung der eigenen N8-Firmware N8-DMR-RTX (braucht keinen Hersteller-Codec).
final n8DmrRtxMarker = ascii.encode('N8-DMR-RTX');

bool isN8DmrRtx(List<int> image) => indexOfBytes(image, n8DmrRtxMarker) >= 0;

bool hasCodec(List<int> image) {
  final layout = Layout.ofImage(image) ?? Layout.classic;
  for (final (s, e) in layout.ranges) {
    if (e > image.length) continue;
    for (var i = s; i < e; i++) {
      if (image[i] != 0) return true;
    }
  }
  return false;
}

bool needsCodec(List<int> image) => !isN8DmrRtx(image) && !hasCodec(image);

Uint8List patchCodec(List<int> n8Image, OfficialFirmware official) {
  final layout = Layout.ofImage(n8Image);
  if (layout == null) throw BadImageSizeException(n8Image.length);
  if (official.layout != layout) {
    throw WrongOfficialFirmwareException(layout == Layout.classic
        ? 'Dieses Image braucht die GD-77-Firmware 3.1.1 als Spender'
        : 'Dieses NEXT-Image braucht die GD-77-Firmware 4.3.6 als Spender');
  }
  if (hasCodec(n8Image)) throw const CodecAlreadyPresentException();
  final out = Uint8List.fromList(n8Image);
  for (final (s, e) in layout.ranges) {
    out.setRange(s, e, official.plain, s);
  }
  return out;
}
