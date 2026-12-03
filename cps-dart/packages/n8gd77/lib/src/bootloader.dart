/// Firmware-Übertragung an den Hersteller-Bootloader der GD-77-Familie (USB-HID 15a2:0073).
///
/// Ablauf nach dem quelloffenen OpenGD77-FirmwareLoader (Roger Clark VK3KYY, Daniel F1RMB):
/// Kennungs-Handshake, Löschen, dann 32-Byte-Blöcke mit Prüfsumme je KiB.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'bytes.dart';
import 'errors.dart';
import 'model.dart';
import 'sgl.dart';
import 'transport.dart';

const bootVid = 0x15A2;
const bootPid = 0x0073;
const _reportLen = 42;
const _ok = [0x41];

class Bootloader {
  final HidLink link;
  Bootloader(this.link);

  Future<Uint8List> _transfer(List<int> cmd) async {
    final buf = Uint8List(_reportLen);
    buf[0] = 1; // Report-ID
    buf[2] = cmd.length & 0xFF;
    buf[3] = cmd.length >> 8;
    buf.setRange(4, 4 + cmd.length, cmd);
    await link.write(buf);
    final resp = await link.read();
    if (resp.length < 4) throw const ProtocolException('keine Antwort vom Bootloader');
    return Uint8List.sublistView(resp, 4);
  }

  Future<void> _expect(List<int> cmd, List<int> want, String step) async {
    final got = await _transfer(cmd);
    final ok = got.length >= want.length &&
        bytesEqual(got.sublist(0, want.length), want) &&
        got.sublist(want.length).every((b) => b == 0);
    if (!ok) {
      final hex = got.take(8).map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');
      throw ProtocolException('$step: unerwartete Antwort $hex');
    }
  }

  /// Gerätekennung (GD-77S und RD-5R melden beide DV02).
  Future<Radio?> probe() async {
    await _expect(ascii.encode('DOWNLOAD'), ascii.encode('#UPDATE?'), 'DOWNLOAD');
    await _expect(ascii.encode('A'), _ok, 'ACK');
    return Radio.fromTag(await _transfer(List.filled(8, 0xFF)));
  }

  /// Überträgt ein fertig gepatchtes Roh-Image (mit Codec bzw. N8-DMR-RTX).
  Future<void> flash(Radio radio, List<int> image, Progress progress) async {
    final ids = radio.ids;
    final payload = encryptPayload(radio, image);
    progress(0, 'Handshake mit dem Bootloader');
    await _expect(ascii.encode('DOWNLOAD'), ascii.encode('#UPDATE?'), 'DOWNLOAD');
    await _expect(ascii.encode('A'), _ok, 'ACK');
    await _expect([...ids.modelTag, ...ids.encodeKey], ids.modelTag, 'Schlüssel');
    await _expect([...ascii.encode('F-PROG'), 0xff, 0xff], _ok, 'F-PROG');
    await _expect(ids.modem1, _ok, 'Modell 1');
    await _expect(ids.modem2, _ok, 'Modell 2');
    await _expect(ascii.encode('V1.00.01'), _ok, 'Version');
    progress(0.02, 'Flash wird gelöscht');
    await _expect([...ascii.encode('F-ERASE'), 0xff], _ok, 'F-ERASE');
    await _expect(ascii.encode('A'), _ok, 'ACK nach Löschen');
    await _expect([...ascii.encode('PROGRAM'), 0x0f], _ok, 'PROGRAM');

    const chunk = 0x20, block = 0x400;
    final len = payload.length;
    var addr = 0, blockStart = 0;
    final end = [0x45, 0x4E, 0x44, 0xFF]; // "END\xff"
    while (addr < len) {
      if (addr % block == 0) blockStart = addr;
      final n = chunk < len - addr ? chunk : len - addr;
      await _expect([...be32(addr), ...be16(n), ...payload.sublist(addr, addr + n)], _ok, 'Datenblock');
      addr += n;
      if (addr % block == 0 || addr == len) {
        var sum = 0;
        for (var i = blockStart; i < addr; i++) {
          sum = (sum + payload[i]) & 0xFFFFFFFF;
        }
        await _expect([...end, ...le32(sum)], _ok, 'Prüfsumme');
        progress(0.03 + 0.97 * addr / len, 'Firmware wird übertragen');
      }
    }
    progress(1, 'Fertig – Gerät startet neu');
  }
}
