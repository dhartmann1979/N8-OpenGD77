// Geräte-Zugriff auf Windows, macOS und Linux: seriell (libserialport), HID (hidapi), DFU (libusb).
// Alles hier ist synchrones FFI und läuft deshalb in einem Hintergrund-Isolate (siehe devices.dart).
import 'dart:typed_data';

import 'package:flutter_libserialport/flutter_libserialport.dart';
import 'package:hidapi/hidapi.dart';
import 'package:n8gd77/n8gd77.dart';

import 'devices.dart';
import 'libusb.dart';

class DesktopDevices implements DeviceAccess {
  @override
  Future<List<String>> cpsPorts() async {
    final out = <String>[];
    for (final name in SerialPort.availablePorts) {
      final p = SerialPort(name);
      try {
        if (p.vendorId == cpsVid && p.productId == cpsPid) out.add(name);
      } catch (_) {
      } finally {
        p.dispose();
      }
    }
    return out;
  }

  @override
  Future<ByteLink> openCps(String? port) async {
    final name = port ?? (await cpsPorts()).firstOrNull;
    if (name == null) throw const NotFoundException('kein Funkgerät mit OpenN8 am USB (1fc9:0094)');
    return SerialLink.open(name);
  }

  @override
  Future<HidLink?> openBootloader() async {
    hidInit();
    if (hidEnumerate(vendorId: bootVid, productId: bootPid).isEmpty) return null;
    return HidapiLink(hidOpen(bootVid, bootPid));
  }

  @override
  Future<DfuControl?> openDfu() async => LibUsbDfu.open();
}

class SerialLink implements ByteLink {
  final SerialPort _p;
  SerialLink._(this._p);

  static SerialLink open(String name) {
    final p = SerialPort(name);
    if (!p.openReadWrite()) {
      final e = SerialPort.lastError;
      p.dispose();
      throw N8Exception('$name lässt sich nicht öffnen${e == null ? '' : ': ${e.message}'}');
    }
    final cfg = SerialPortConfig()
      ..baudRate = 115200
      ..bits = 8
      ..stopBits = 1
      ..parity = SerialPortParity.none
      ..dtr = SerialPortDtr.on
      ..rts = SerialPortRts.on
      ..setFlowControl(SerialPortFlowControl.none);
    p.config = cfg;
    cfg.dispose();
    p.flush();
    return SerialLink._(p);
  }

  @override
  Future<void> write(List<int> data) async {
    final b = data is Uint8List ? data : Uint8List.fromList(data);
    if (_p.write(b, timeout: 2000) != b.length) throw const ProtocolException('Senden an das Gerät abgebrochen');
  }

  @override
  Future<Uint8List> read(int n, {Duration timeout = const Duration(seconds: 2)}) async {
    final r = _p.read(n, timeout: timeout.inMilliseconds);
    if (r.length != n) throw ProtocolException('Zeitüberschreitung (${r.length} von $n Bytes)');
    return r;
  }

  @override
  Future<void> close() async {
    _p.close();
    _p.dispose();
  }
}

class HidapiLink implements HidLink {
  final HidDevice _d;
  HidapiLink(this._d);

  @override
  Future<void> write(List<int> report) async {
    _d.write(Uint8List.fromList(report));
  }

  @override
  Future<Uint8List> read({Duration timeout = const Duration(seconds: 5)}) async {
    final r = _d.read(64, timeout: timeout);
    if (r.isEmpty) throw const ProtocolException('Bootloader antwortet nicht');
    return r;
  }

  @override
  Future<void> close() async {
    _d.close();
    hidExit();
  }
}
