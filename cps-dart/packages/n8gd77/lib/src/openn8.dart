/// OpenN8 (OpenGD77 für DM-1701 und RT3S/MD-UV380): AMBE-Codec lokal aus der Spender-Firmware einsetzen.
///
/// Die OpenN8-Images im Release enthalten keinen Codec: der Bereich ab Offset 0x6937C (0x48BB0 Bytes,
/// Flash 0x0807537C) ist 0xFF. Der Codec kommt aus der offiziellen TYT-MD-9600-Firmware v26.45, die der
/// Nutzer selbst herunterlädt. Dort liegt er verschlüsselt ab Dateioffset 0xC2C7C; entschlüsselt wird mit
/// dem MD-9600-Schlüssel, versetzt um 0x6937C mod 1024 (wie im Firmware-Loader des OpenGD77-Teams).
/// Der Codec verlässt nie den Rechner des Nutzers.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'data.g.dart' as data;
import 'errors.dart';

const openN8CodecOffset = 0x6937C;
const openN8CodecSize = 0x48BB0;
const md9600DonorOffset = 0xC2C7C;

/// SHA-256 der offiziellen TYT-MD-9600-Firmware v26.45 (einzige passende Spender-Datei).
const md9600DonorSha256 = 'd8a653307222e576ee416ab6d4704d14758fa71c1b0e826ffd840f26266cf11f';
const md9600DonorLabel = 'TYT MD-9600 v26.45';

bool _contains(List<int> hay, List<int> needle) {
  outer:
  for (var i = 0; i + needle.length <= hay.length; i++) {
    for (var j = 0; j < needle.length; j++) {
      if (hay[i + j] != needle[j]) continue outer;
    }
    return true;
  }
  return false;
}

/// Ist das ein OpenN8-Image (roh ab 0x0800C000)? Erkannt am Schriftzug im Startbild.
bool isOpenN8(List<int> image) => image.length > openN8CodecOffset + openN8CodecSize && _contains(image, ascii.encode('OpenN8'));

/// Fehlt im OpenN8-Image noch der Codec (Bereich ist geloeschter Flash)?
bool openN8NeedsCodec(List<int> image) {
  if (image.length < openN8CodecOffset + openN8CodecSize) return false;
  for (var i = openN8CodecOffset; i < openN8CodecOffset + openN8CodecSize; i++) {
    if (image[i] != 0xFF) return false;
  }
  return true;
}

/// Ist die Datei die passende Spender-Firmware?
bool isMd9600Donor(List<int> file) =>
    file.length >= md9600DonorOffset + openN8CodecSize && sha256.convert(file).toString() == md9600DonorSha256;

/// Codec aus der Spender-Datei entschlüsseln.
Uint8List extractOpenN8Codec(List<int> donor, {bool verify = true}) {
  if (donor.length < md9600DonorOffset + openN8CodecSize) {
    throw const N8Exception('Spender-Firmware zu kurz – bitte die offizielle $md9600DonorLabel (.bin) wählen');
  }
  if (verify && !isMd9600Donor(donor)) {
    throw const N8Exception('Das ist nicht die offizielle $md9600DonorLabel. OpenN8 braucht genau diese Datei als Codec-Spender.');
  }
  final key = data.tytKeyMd9600;
  final out = Uint8List.fromList(donor.sublist(md9600DonorOffset, md9600DonorOffset + openN8CodecSize));
  const shift = openN8CodecOffset % 1024;
  for (var j = 0; j < out.length; j++) {
    out[j] ^= key[(j + shift) % key.length];
  }
  return out;
}

/// Codec lokal in ein OpenN8-Image einsetzen. Das Ergebnis bleibt auf diesem Rechner.
Uint8List patchOpenN8Codec(List<int> image, List<int> donor, {bool verify = true}) {
  if (image.length < openN8CodecOffset + openN8CodecSize) {
    throw const N8Exception('OpenN8-Image zu kurz für den Codec-Bereich');
  }
  final codec = extractOpenN8Codec(donor, verify: verify);
  final out = Uint8List.fromList(image);
  out.setRange(openN8CodecOffset, openN8CodecOffset + openN8CodecSize, codec);
  return out;
}
