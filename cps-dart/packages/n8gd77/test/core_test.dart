import 'dart:collection';
import 'dart:typed_data';

import 'package:n8gd77/n8gd77.dart';
import 'package:n8gd77/src/freifunk.dart' as ff;
import 'package:test/test.dart';

Channel ch(int hz, Mode mode, int power) => Channel(rxHz: hz, txHz: hz, mode: mode, power: power);

/// Nachgebildeter TYT-Bootloader.
class FakeDfu implements DfuControl {
  int state = 2, pointer = 0, transfers = 0;
  final erased = <int>[];
  final flash = SplayTreeMap<int, int>();
  final commands = <List<int>>[];
  (int, List<int>)? pending;

  @override
  Future<void> out(int request, int value, List<int> data) async {
    transfers++;
    if (request == 1) {
      pending = (value, List.of(data));
      state = 4;
    } else if (request == 6 || request == 4) {
      state = 2;
    }
  }

  @override
  Future<Uint8List> input(int request, int value, int length) async {
    transfers++;
    switch (request) {
      case 5:
        return Uint8List.fromList([state]);
      case 3:
        final p = pending;
        if (p != null) {
          pending = null;
          final (block, data) = p;
          if (block == 0) {
            final a = data.length >= 5 ? data[1] | data[2] << 8 | data[3] << 16 | data[4] << 24 : null;
            if (data[0] == 0x41 && a != null) erased.add(a);
            if (data[0] == 0x21 && a != null) pointer = a;
            commands.add(data);
          } else {
            final base = pointer + (block - 2) * 1024;
            expect(erased.contains(sectorsFor(base, 1).first.$1), isTrue);
            for (var i = 0; i < data.length; i++) {
              expect(flash.containsKey(base + i), isFalse, reason: 'doppelt geschrieben');
              flash[base + i] = data[i];
            }
          }
          return Uint8List.fromList([0, 0, 0, 0, 4, 0]);
        }
        state = 5;
        return Uint8List.fromList([0, 0, 0, 0, 5, 0]);
      case 2:
        return Uint8List.fromList([...'DM-1701'.codeUnits, 0, ...List.filled(length - 8, 0xff)]);
    }
    return Uint8List(0);
  }

  @override
  Future<void> close() async {}
}

/// Nachgebildetes OpenGD77 am USB (EEPROM + Flash, Sektorpuffer).
class FakeRadio implements ByteLink {
  final eeprom = Uint8List(0x10000)..fillRange(0, 0x10000, 0xFF);
  final flash = Uint8List(0x100000)..fillRange(0, 0x100000, 0xFF);
  final out = <int>[];
  Uint8List? sectorBuf;
  int sector = 0, sectorWrites = 0, eepromWrites = 0;

  @override
  Future<void> write(List<int> d) async {
    final c = d[0];
    if (c == 0x52) {
      final addr = d[2] << 24 | d[3] << 16 | d[4] << 8 | d[5];
      final len = d[6] << 8 | d[7];
      final src = d[1] == 2 ? eeprom : flash;
      out.addAll([0x52, len >> 8, len & 0xFF, ...src.sublist(addr, addr + len)]);
    } else if (c == 0x57) {
      switch (d[1]) {
        case 1:
          sector = d[2] << 16 | d[3] << 8 | d[4];
          sectorBuf = Uint8List.fromList(flash.sublist(sector * 4096, sector * 4096 + 4096));
        case 2:
          final addr = d[2] << 24 | d[3] << 16 | d[4] << 8 | d[5];
          final len = d[6] << 8 | d[7];
          sectorBuf!.setRange(addr - sector * 4096, addr - sector * 4096 + len, d.sublist(8));
        case 3:
          flash.setRange(sector * 4096, sector * 4096 + 4096, sectorBuf!);
          sectorWrites++;
        case 4:
          final addr = d[2] << 24 | d[3] << 16 | d[4] << 8 | d[5];
          final len = d[6] << 8 | d[7];
          eeprom.setRange(addr, addr + len, d.sublist(8));
          eepromWrites++;
      }
      out.addAll([0x57, d[1]]);
    } else if (c == 0x43) {
      out.add(0x43);
    }
  }

  @override
  Future<Uint8List> read(int n, {Duration timeout = const Duration(seconds: 2)}) async {
    if (out.length < n) throw const ProtocolException('Zeitüberschreitung');
    final r = Uint8List.fromList(out.sublist(0, n));
    out.removeRange(0, n);
    return r;
  }

  @override
  Future<void> close() async {}
}

void main() {
  test('Freifunk-Kanäle', () {
    expect(ff.channel(446006250), (FfBand.pmr446, 1));
    expect(ff.channel(446193750), (FfBand.pmr446, 16));
    expect(ff.channel(446010000), isNull);
    expect(ff.channel(149112500), (FfBand.freenet, 6));
    expect(ff.channel(149075000), isNull);
    expect(ff.band(145500000), isNull);
  });

  test('Freifunk-Regeln sind nicht abschaltbar', () {
    var c = enforce(ch(446006250, Mode.dmr, 9), false);
    expect(c.rxOnly, isFalse);
    expect(c.power, 3);
    expect(enforce(ch(446006250, Mode.fm, 0), false).power, 3);
    expect(enforce(ch(446006250, Mode.fm, 1), false).power, 1);
    expect(enforce(ch(446010000, Mode.fm, 1), false).rxOnly, isTrue);
    expect(enforce(ch(149025000, Mode.dmr, 1), false).rxOnly, isFalse);
    expect(enforce(ch(149025000, Mode.fm, 1), false).rxOnly, isFalse);
    expect(enforce(ch(149025000, Mode.fm, 9), false).power, 5);
    expect(enforce(ch(149025000, Mode.dmr, 0), false).power, 5);
    expect(enforce(ch(149025000, Mode.fm, 4), false).power, 4);
    expect(enforce(ch(446006250, Mode.dmr, 5), false).power, 3);
    expect(enforce(ch(446006250, Mode.fm, 1)..wide = true, false).rxOnly, isTrue);
    expect(enforce(ch(145500000, Mode.fm, 9), false).rxOnly, isFalse);
    expect(enforce(ch(145500000, Mode.fm, 9), true).rxOnly, isTrue);
    expect(enforce(ch(446006250, Mode.fm, 9)..txHz = 145500000, true).rxOnly, isTrue);
  });

  test('Töne', () {
    for (final t in ['', '67.0', '88.5', '250.3', 'D023N', 'D754I']) {
      expect(toneToString(toneFromString(t)), t);
    }
    expect(toneFromString('88.5'), 0x0885);
    expect(toneFromString('D999N'), 0xFFFF);
    expect(normalizeTone('D23'), 'D023N');
    expect(normalizeTone('88,5'), '88.5');
  });

  test('Fremde CSV mit Ablage', () {
    final (chs, notes) = channelsFromCsv('Name,Frequency,Offset,Tone,Mode\nDB0AB,145.6750,-0.6,77.0 Hz,FM\nX,abc,,,\n', Codeplug());
    expect(chs.length, 1);
    expect(notes.length, 1);
    expect(chs[0].txHz, 145075000);
    expect(chs[0].txTone, '77.0');
  });

  test('DFU schreibt jedes Byte einmal und schont den Bootloader', () async {
    final img = Uint8List.fromList(List.generate(0x23456, (i) => i % 253));
    img.setRange(0, 8, [0x00, 0x00, 0x02, 0x20, 0xC1, 0xC1, 0x00, 0x08]);
    final fw = prepareStm(img, StmRadio.dm1701);
    final fake = FakeDfu();
    var last = 0.0;
    await Dfu(fake).flash(fw, (f, _) => last = f);
    expect(last, 1.0);
    expect(fake.commands.first, [0x91, 0x31]);
    expect(fake.erased, [0x0800C000, 0x08010000, 0x08020000]);
    expect(fake.flash.length, img.length);
    final data = fw.regions.single.data;
    fake.flash.forEach((a, b) => expect(data[a - flashStart], b));
    // schneller: höchstens 4 Steuertransfers je 1-KiB-Block (bisher 5)
    expect(fake.transfers, lessThan((img.length / 1024).ceil() * 4 + 60));
  });

  test('DFU liest die Modellkennung', () async {
    expect(await Dfu(FakeDfu()).identify(), 'DM-1701');
  });

  test('Bootloader-Grenzen', () {
    final p = Uint8List.fromList(List.generate(0x1000, (i) => i % 251))..setRange(0, 8, [0, 0, 2, 0x20, 0xC1, 0xC1, 0, 8]);
    final c = wrapStm(StmRadio.mdUv380, p);
    expect(() => prepareStm(c, StmRadio.dm1701), throwsA(isA<ProtocolException>()));
    expect(prepareStm(c, StmRadio.mdUv380).radio, StmRadio.mdUv380);
    final bad = wrapStm(StmRadio.dm1701, p)..setRange(0x80, 0x84, [0, 0, 0, 8]);
    expect(() => prepareStm(bad, StmRadio.dm1701), throwsA(isA<ProtocolException>()));
    expect(() => prepareStm(Uint8List(4096), StmRadio.dm1701), throwsA(isA<ProtocolException>()));
  });

  test('Codeplug lesen und schreiben, unveränderte Teile werden übersprungen', () async {
    final radio = FakeRadio();
    final start = blankCodeplug();
    Codeplug(callsign: 'DL1ABC', dmrId: 2621234, channels: [Channel(number: 1, name: 'S20', rxHz: 145500000, txHz: 145500000)])
        .apply(start, false);
    final cps = Cps(radio);
    await cps.writeCodeplug(start, noProgress);
    final fullSectors = radio.sectorWrites, fullEeprom = radio.eepromWrites;
    final read = await cps.readCodeplug(noProgress);
    expect(read, start);
    final cp = Codeplug.parse(read)!..channels.add(Channel(number: 2, name: 'S21', rxHz: 145525000, txHz: 145525000));
    final next = Uint8List.fromList(read);
    cp.apply(next, false);
    radio.sectorWrites = 0;
    radio.eepromWrites = 0;
    await cps.writeCodeplug(next, noProgress, previous: read);
    expect(radio.sectorWrites, lessThan(fullSectors ~/ 4));
    expect(radio.eepromWrites, lessThan(fullEeprom ~/ 4));
    expect(await cps.readCodeplug(noProgress), next);
  });
}
