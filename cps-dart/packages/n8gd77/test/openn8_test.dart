import 'dart:convert';
import 'dart:typed_data';

import 'package:n8gd77/n8gd77.dart';
import 'package:test/test.dart';

void main() {
  Uint8List fakeImage() {
    final img = Uint8List(openN8CodecOffset + openN8CodecSize + 0x100);
    img.fillRange(openN8CodecOffset, openN8CodecOffset + openN8CodecSize, 0xFF);
    img.setRange(0x200, 0x206, ascii.encode('OpenN8'));
    return img;
  }

  test('OpenN8-Image erkennen und fehlenden Codec feststellen', () {
    final img = fakeImage();
    expect(isOpenN8(img), isTrue);
    expect(openN8NeedsCodec(img), isTrue);
    expect(isOpenN8(Uint8List(0x1000)), isFalse);
  });

  test('Codec aus Spender entschlüsseln: wie der OpenGD77-Loader (MD-9600-Schlüssel, versetzt)', () {
    // Spender, dessen Klartext-Codec ein bekanntes Muster ist
    final plain = Uint8List.fromList(List.generate(openN8CodecSize, (i) => (i * 7 + 3) & 0xFF));
    final donor = Uint8List(md9600DonorOffset + openN8CodecSize);
    final key = StmRadio.md9600.key;
    expect(key.length, 1024);
    for (var j = 0; j < plain.length; j++) {
      donor[md9600DonorOffset + j] = plain[j] ^ key[(j + openN8CodecOffset % 1024) % 1024];
    }
    final out = patchOpenN8Codec(fakeImage(), donor, verify: false);
    expect(out.sublist(openN8CodecOffset, openN8CodecOffset + openN8CodecSize), plain);
    expect(openN8NeedsCodec(out), isFalse);
    expect(out.sublist(0x200, 0x206), ascii.encode('OpenN8'));
  });

  test('Falsche Spender-Datei wird abgelehnt', () {
    final donor = Uint8List(md9600DonorOffset + openN8CodecSize);
    expect(isMd9600Donor(donor), isFalse);
    expect(() => patchOpenN8Codec(fakeImage(), donor), throwsA(isA<N8Exception>()));
    expect(() => patchOpenN8Codec(fakeImage(), Uint8List(10), verify: false), throwsA(isA<N8Exception>()));
  });

  test('OpenN8 im GitHub-Release finden', () {
    final json = jsonEncode([
      {
        'tag_name': 'v0.8.0',
        'assets': [
          for (final n in [
            'OpenN8-RT3S-nocodec.bin',
            'OpenN8-RT3S-10W-nocodec.bin',
            'OpenN8-DM1701-nocodec.bin',
            'OpenN8-GD77-nocodec.bin',
            'OpenN8-DM1801A-nocodec.bin',
          ])
            {'name': n, 'browser_download_url': 'https://example.invalid/$n', 'size': 1},
        ],
      },
    ]);
    final rel = parseReleases(json).single;
    expect(rel.find(FlashTarget.rt3s, FirmwareLine.openN8)?.name, 'OpenN8-RT3S-nocodec.bin');
    expect(rel.find(FlashTarget.rt3s10w, FirmwareLine.openN8)?.name, 'OpenN8-RT3S-10W-nocodec.bin');
    expect(rel.find(FlashTarget.dm1701, FirmwareLine.openN8)?.name, 'OpenN8-DM1701-nocodec.bin');
    expect(rel.find(FlashTarget.gd77, FirmwareLine.openN8)?.name, 'OpenN8-GD77-nocodec.bin');
    expect(rel.find(FlashTarget.dm1801a, FirmwareLine.openN8)?.name, 'OpenN8-DM1801A-nocodec.bin');
    expect(rel.find(FlashTarget.rd5r, FirmwareLine.openN8), isNull);
    expect(rel.linesFor(FlashTarget.dm1701), [FirmwareLine.openN8]);
  });
}
