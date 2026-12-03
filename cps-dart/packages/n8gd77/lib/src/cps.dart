/// Serielle CPS-Schnittstelle der OpenGD77-Firmware (USB-CDC 1fc9:0094), nach `usb_com.c`:
/// `R <bereich> <addr:u32 BE> <len:u16 BE>` → `R <len:u16 BE> <daten>` (max. 32 Bytes);
/// `W 1 <sektor:u24>` wählt einen 4-KiB-Flash-Sektor, `W 2 …` schreibt in den Sektorpuffer,
/// `W 3` schreibt ihn zurück, `W 4 …` schreibt direkt ins EEPROM; `-` heißt Fehler.
///
/// Schneller als bisher: Beim Schreiben werden EEPROM-Blöcke und Flash-Sektoren übersprungen, die
/// sich gegenüber dem zuvor vom selben Gerät gelesenen Stand nicht geändert haben.
library;

import 'dart:typed_data';

import 'bytes.dart';
import 'codeplug_layout.dart';
import 'dmrid.dart';
import 'errors.dart';
import 'transport.dart';

const cpsVid = 0x1FC9;
const cpsPid = 0x0094;
const _chunk = 32;
const _sector = 4096;

enum Access { flash, eeprom, mcuRom, display }

int _accessCode(Access a) => switch (a) { Access.flash => 1, Access.eeprom => 2, Access.mcuRom => 5, Access.display => 6 };

class Cps {
  final ByteLink link;
  Cps(this.link);

  Future<Uint8List> _exchange(List<int> cmd, int respLen) async {
    await link.write(cmd);
    final first = await link.read(1);
    if (first[0] == 0x2D) throw ProtocolException("Gerät meldet Fehler bei Befehl '${String.fromCharCode(cmd[0])}'");
    if (respLen <= 1) return first;
    final rest = await link.read(respLen - 1);
    return Uint8List.fromList([first[0], ...rest]);
  }

  Future<Uint8List> read(Access access, int addr, int len) async {
    if (len > _chunk) len = _chunk;
    final resp = await _exchange([0x52, _accessCode(access), ...be32(addr), ...be16(len)], 3 + len);
    if (resp[0] != 0x52 || u16be(resp, 1) != len) {
      throw ProtocolException('Lesen 0x${addr.toRadixString(16)}: unerwartete Antwort');
    }
    return Uint8List.sublistView(resp, 3);
  }

  Future<void> _writeCmd(List<int> cmd) async {
    final r = await _exchange(cmd, 2);
    if (r[0] != 0x57 || r[1] != cmd[1]) throw ProtocolException('Schreiben (W${cmd[1]}) fehlgeschlagen');
  }

  Future<void> _writeEeprom(int addr, List<int> data) async {
    for (var off = 0; off < data.length; off += _chunk) {
      final end = off + _chunk < data.length ? off + _chunk : data.length;
      await _writeCmd([0x57, 4, ...be32(addr + off), ...be16(end - off), ...data.sublist(off, end)]);
    }
  }

  /// Schreibt in den SPI-Flash, sektorweise mit Lesen-Ändern-Schreiben im Gerät.
  /// [skipSector] liefert true für Sektoren, die unverändert bleiben dürfen.
  Future<void> _writeFlash(int addr, List<int> data, void Function(int) onBytes,
      {bool Function(int pos, int end)? skip}) async {
    final end = addr + data.length;
    var pos = addr;
    while (pos < end) {
      final sector = pos ~/ _sector;
      final sectorEnd = (sector + 1) * _sector < end ? (sector + 1) * _sector : end;
      if (skip != null && skip(pos, sectorEnd)) {
        onBytes(sectorEnd - pos);
        pos = sectorEnd;
        continue;
      }
      await _writeCmd([0x57, 1, sector >> 16 & 0xFF, sector >> 8 & 0xFF, sector & 0xFF]);
      while (pos < sectorEnd) {
        final n = _chunk < sectorEnd - pos ? _chunk : sectorEnd - pos;
        final off = pos - addr;
        await _writeCmd([0x57, 2, ...be32(pos), ...be16(n), ...data.sublist(off, off + n)]);
        pos += n;
        onBytes(n);
      }
      await _writeCmd([0x57, 3]);
    }
  }

  Future<void> writeDmrIds(Uint8List image, Progress progress) async {
    if (image.length > dmrIdMaxBytes || image.length < 3 || image[0] != 0x49 || image[1] != 0x44 || image[2] != 0x2D) {
      throw const ProtocolException('DMR-ID-Datenbank ist ungültig oder zu groß');
    }
    final p = throttled(progress);
    var done = 0;
    await _writeFlash(dmrIdFlashAddr, image, (n) {
      done += n;
      p(done / image.length, 'DMR-IDs werden geschrieben');
    });
    await saveAndReboot();
  }

  Future<void> showScreen(bool on) async {
    await link.write(on ? [0x43, 0] : [0x43, 5]);
    await link.read(1);
  }

  Future<void> saveAndReboot() async {
    await link.write([0x43, 6, 0]);
    try {
      await link.read(1, timeout: const Duration(milliseconds: 800));
    } catch (_) {}
  }

  /// Liest den kompletten Codeplug (Bereiche außerhalb von [regions] bleiben 0xFF).
  Future<Uint8List> readCodeplug(Progress progress) async {
    final p = throttled(progress);
    final cp = Uint8List(codeplugSize)..fillRange(0, codeplugSize, 0xFF);
    final total = totalBytes();
    var done = 0;
    for (final r in regions) {
      final access = r.area == Area.eeprom ? Access.eeprom : Access.flash;
      for (var off = r.fileStart; off < r.fileEnd; off += _chunk) {
        final n = _chunk < r.fileEnd - off ? _chunk : r.fileEnd - off;
        cp.setRange(off, off + n, await read(access, r.deviceAddr(off), n));
        done += n;
        p(done / total, 'Codeplug wird gelesen');
      }
    }
    return cp;
  }

  /// Schreibt den Codeplug. Mit [previous] (zuvor vom selben Gerät gelesen) werden unveränderte
  /// Teile übersprungen, das spart meist den Großteil der Zeit.
  Future<void> writeCodeplug(Uint8List cp, Progress progress, {Uint8List? previous}) async {
    if (cp.length != codeplugSize) throw ProtocolException('Codeplug hat ${cp.length} statt $codeplugSize Bytes');
    final prev = previous != null && previous.length == codeplugSize ? previous : null;
    bool same(int s, int e) {
      if (prev == null) return false;
      for (var i = s; i < e; i++) {
        if (cp[i] != prev[i]) return false;
      }
      return true;
    }

    final p = throttled(progress);
    final total = totalBytes();
    var done = 0;
    for (final r in regions) {
      if (r.area == Area.eeprom) {
        for (var off = r.fileStart; off < r.fileEnd; off += 256) {
          final end = off + 256 < r.fileEnd ? off + 256 : r.fileEnd;
          if (!same(off, end)) await _writeEeprom(r.deviceAddr(off), cp.sublist(off, end));
          done += end - off;
          p(done / total, 'EEPROM wird geschrieben');
        }
      } else {
        final base = r.deviceAddr(r.fileStart);
        await _writeFlash(base, cp.sublist(r.fileStart, r.fileEnd), (n) {
          done += n;
          p(done / total, 'Flash wird geschrieben');
        }, skip: prev == null ? null : (s, e) => same(s - base + r.fileStart, e - base + r.fileStart));
      }
    }
    await saveAndReboot();
  }
}
