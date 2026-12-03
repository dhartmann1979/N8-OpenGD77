// SPDX-License-Identifier: GPL-3.0-or-later
/// Flashen der STM32-Geräte über den TYT-Bootloader (USB-DFU 0483:df11), Ablauf nach radio_tool:
/// 1. Herstellerbefehl `91 31`, 2. jeden berührten Sektor löschen (`41` + Adresse),
/// 3. je Sektor einmal die Adresse setzen (`21` + Adresse), dann 1-KiB-Blöcke ab Blocknummer 2.
///
/// Schneller als bisher: Ist der Bootloader nach einem Block nachweislich wieder im Zustand
/// dfuDNLOAD-IDLE, entfällt die zusätzliche Zustandsabfrage vor dem nächsten Block.
library;

import 'dart:typed_data';

import 'errors.dart';
import 'tyt.dart';

const dfuVid = 0x0483;
const dfuPid = 0xDF11;
const _block = 1024;

const _reqDnload = 0x01, _reqUpload = 0x02, _reqGetStatus = 0x03, _reqClrStatus = 0x04, _reqGetState = 0x05, _reqAbort = 0x06;
const _stIdle = 0x02, _stDnBusy = 0x04, _stDnIdle = 0x05, _stUpIdle = 0x09, _stError = 0x0a;

/// USB-Steuertransfers der DFU-Klasse (Schnittstelle 0).
abstract class DfuControl {
  Future<void> out(int request, int value, List<int> data);
  Future<Uint8List> input(int request, int value, int length);
  Future<void> close();
}

class Dfu {
  final DfuControl c;
  int? _known; // zuletzt sicher bekannter Zustand
  Dfu(this.c);

  Future<int> _state() async {
    final r = await c.input(_reqGetState, 0, 1);
    if (r.isEmpty) throw const ProtocolException('DFU: kein Zustand');
    return r[0];
  }

  Future<(int, int, int)> _status() async {
    final r = await c.input(_reqGetStatus, 0, 6);
    if (r.length < 6) throw const ProtocolException('DFU: Status zu kurz');
    return (r[0], r[1] | r[2] << 8 | r[3] << 16, r[4]);
  }

  Future<void> _settle(List<int> ready) async {
    if (_known != null && ready.contains(_known)) return;
    for (var i = 0; i < 10; i++) {
      final s = await _state();
      if (ready.contains(s)) {
        _known = s;
        return;
      }
      await c.out(s == _stError ? _reqClrStatus : _reqAbort, 0, const []);
    }
    throw const ProtocolException(
        'DFU: Bootloader wird nicht bereit – Gerät aus- und wieder in den Bootloader-Modus schalten');
  }

  Future<void> download(List<int> data, int block) async {
    await _settle([_stIdle, _stDnIdle]);
    _known = null;
    await c.out(_reqDnload, block, data);
    var (status, poll, state) = await _status();
    if (status != 0 || state != _stDnBusy) {
      throw ProtocolException('DFU: Befehl abgelehnt (Status 0x${status.toRadixString(16)}, Zustand $state)');
    }
    if (poll > 0) await Future<void>.delayed(Duration(milliseconds: poll > 10000 ? 10000 : poll));
    (status, poll, state) = await _status();
    if (status != 0 || state != _stDnIdle) {
      throw ProtocolException('DFU: Befehl nicht abgeschlossen (Status 0x${status.toRadixString(16)}, Zustand $state)');
    }
    _known = _stDnIdle;
  }

  Future<void> _command(int cmd, int address) =>
      download([cmd, address & 0xFF, address >> 8 & 0xFF, address >> 16 & 0xFF, address >> 24 & 0xFF], 0);

  /// Modellkennung des Bootloaders, z. B. "DM-1701".
  Future<String> identify() async {
    await download(const [0xa2, 0x01], 0);
    await _settle([_stIdle, _stUpIdle]);
    _known = null;
    final r = await c.input(_reqUpload, 0, _block);
    var end = r.indexOf(0);
    if (end < 0) end = r.length;
    if (end > 32) end = 32;
    return String.fromCharCodes(r.sublist(0, end).where((b) => b >= 0x20 && b < 0x7f)).trim();
  }

  Future<void> flash(Prepared fw, Progress progress) async {
    final plan = <(int, int)>{};
    for (final r in fw.regions) {
      if (r.address < flashStart || r.address + r.data.length > flashEnd) {
        throw const ProtocolException('Bereich außerhalb des Firmware-Flashs');
      }
      plan.addAll(sectorsFor(r.address, r.data.length));
    }
    final sorted = plan.toList()..sort((a, b) => a.$1.compareTo(b.$1));
    progress(0, 'Bootloader vorbereiten');
    await download(const [0x91, 0x31], 0);
    for (var i = 0; i < sorted.length; i++) {
      progress(0.02 + 0.18 * i / sorted.length, 'Lösche Sektor 0x${sorted[i].$1.toRadixString(16)}');
      await _command(0x41, sorted[i].$1);
    }
    final total = fw.length < 1 ? 1 : fw.length;
    var done = 0;
    for (final r in fw.regions) {
      final end = r.address + r.data.length;
      for (final (sector, size) in sorted) {
        final s = sector > r.address ? sector : r.address;
        final e = sector + size < end ? sector + size : end;
        if (s >= e) continue;
        await _command(0x21, s);
        var block = 2;
        for (var off = s - r.address; off < e - r.address; off += _block) {
          final stop = off + _block < e - r.address ? off + _block : e - r.address;
          await download(Uint8List.sublistView(r.data, off, stop), block++);
          done += stop - off;
          progress(0.2 + 0.8 * done / total, 'Schreibe ${done ~/ 1024} / ${total ~/ 1024} KiB');
        }
      }
    }
    progress(1, 'Fertig – Gerät aus- und wieder einschalten');
  }
}
