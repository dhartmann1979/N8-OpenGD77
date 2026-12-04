import 'dart:convert';

import 'package:n8gd77/n8gd77.dart';
import 'package:test/test.dart';

void main() {
  test('DMR-Extras im Kanal: Talker Alias, eigene DMR-ID, VOX, Talkaround, Piep, Eco', () {
    final img = blankCodeplug();
    final ch = Channel(
      number: 1,
      name: 'TG 262',
      rxHz: 439000000,
      txHz: 431400000,
      mode: Mode.dmr,
      colorCode: 1,
      taTs1: 1,
      taTs2: 3,
      dmrId: 2621234,
      vox: true,
      talkaround: true,
      noBeep: true,
      noEco: true,
    );
    Codeplug(
      callsign: 'DL1ABC',
      dmrId: 2620001,
      channels: [
        ch,
        Channel(number: 2, name: 'FM', rxHz: 145500000, txHz: 145500000),
      ],
    ).apply(img, false);
    final back = Codeplug.parse(img)!;
    expect(back.channels[0], ch);
    final o = channelOffset(0);
    expect(img[o + 38] & 0xE0, 0xE0);
    expect([img[o + 39], img[o + 40], img[o + 41]], [0x27, 0xFF, 0x32]);
    expect(img[o + 48] & 0x0F, 1 | 3 << 2);
    expect(back.channels[1].taTs1 + back.channels[1].dmrId, 0);
    // Zurücksetzen löscht die Flags, ID-Bytes bekommen den Firmware-Standard
    Codeplug(
      callsign: 'DL1ABC',
      dmrId: 2620001,
      channels: [Channel(number: 1, name: 'TG 262', rxHz: 439000000, txHz: 431400000, mode: Mode.dmr)],
    ).apply(img, false);
    expect(img[o + 38] & 0xE0, 0);
    expect(img[o + 40], 0x16);
    expect(Codeplug.parse(img)!.channels[0].toJson().containsKey('dmr_id'), isFalse);
  });

  test('DMR-Extras bleiben in der Datenbank erhalten', () {
    final st = Store.inMemory();
    final ch = Channel(
      number: 5,
      name: 'DMR',
      rxHz: 439000000,
      txHz: 431400000,
      mode: Mode.dmr,
      colorCode: 1,
      taTs2: 1,
      dmrId: 2621234,
      vox: true,
    );
    st.saveCodeplug(
      Codeplug(
        callsign: 'DL1ABC',
        dmrId: 2620001,
        channels: [
          ch,
          Channel(number: 6, name: 'FM', rxHz: 145500000, txHz: 145500000),
        ],
      ),
    );
    final back = st.loadCodeplug();
    expect(back.channels[0], ch);
    expect(back.channels[1].toJson().containsKey('vox'), isFalse);
    st.close();
  });

  test('GitHub-Release: passendes Asset je Gerät und Linie', () {
    final json = jsonEncode([
      {'tag_name': 'v0.8.0-rc', 'prerelease': true, 'assets': []},
      {
        'tag_name': 'v0.7.0',
        'assets': [
          for (final n in [
            'N8-DMR-RTX-GD77.bin',
            'N8-DMR-RTX-DM1801.bin',
            'N8-DMR-RTX-RT3S-MD-UV380.bin',
            'N8-DMR-RTX-DM1701.bin',
            'N8-OpenGD77-NEXT-GD77-nocodec.bin',
            'N8-OpenGD77-NEXT-DM1801A-nocodec.bin',
            'N8-OpenGD77-DM1801-nocodec.bin',
            'N8-OpenRTX-DM-1701.wrapped.bin',
          ])
            {'name': n, 'browser_download_url': 'https://example.invalid/$n', 'size': 1},
        ],
      },
    ]);
    final rel = parseReleases(json).firstWhere((r) => !r.prerelease);
    expect(rel.tag, 'v0.7.0');
    expect(rel.find(FlashTarget.rt3s, FirmwareLine.dmrRtx)?.name, 'N8-DMR-RTX-RT3S-MD-UV380.bin');
    expect(rel.find(FlashTarget.dm1701, FirmwareLine.dmrRtx)?.name, 'N8-DMR-RTX-DM1701.bin');
    expect(rel.find(FlashTarget.dm1801a, FirmwareLine.dmrRtx)?.name, 'N8-DMR-RTX-DM1801.bin');
    expect(rel.find(FlashTarget.dm1801a, FirmwareLine.next)?.name, 'N8-OpenGD77-NEXT-DM1801A-nocodec.bin');
    expect(rel.find(FlashTarget.dm1801a, FirmwareLine.classic)?.name, 'N8-OpenGD77-DM1801-nocodec.bin');
    expect(rel.find(FlashTarget.rt3s, FirmwareLine.next), isNull);
    expect(rel.linesFor(FlashTarget.dm1701), [FirmwareLine.dmrRtx, FirmwareLine.openrtx]);
    expect(rel.linesFor(FlashTarget.gd77), [FirmwareLine.dmrRtx, FirmwareLine.next]);
  });
}
