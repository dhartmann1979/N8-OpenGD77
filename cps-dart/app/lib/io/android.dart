// Android: USB-OTG über die USB-Host-API (Kotlin-Teil: android/.../UsbBridge.kt).

import 'package:flutter/services.dart';
import 'package:n8gd77/n8gd77.dart';

import 'devices.dart';

const _ch = MethodChannel('de.n8schicht.cps/usb');

Future<T> _call<T>(String m, [Map<String, Object?>? a]) async {
  try {
    return await _ch.invokeMethod<T>(m, a) as T;
  } on PlatformException catch (e) {
    throw N8Exception(e.message ?? e.code);
  }
}

/// Öffnet ein USB-Gerät (fragt beim ersten Mal nach der Erlaubnis). [kind]: cdc, hid oder dfu.
Future<int?> _open(int vid, int pid, String kind) => _call<int?>('open', {'vid': vid, 'pid': pid, 'kind': kind});

class AndroidDevices implements DeviceAccess {
  @override
  Future<List<String>> cpsPorts() async =>
      ((await _call<List?>('list', {'vid': cpsVid, 'pid': cpsPid})) ?? const []).cast<String>();

  @override
  Future<ByteLink> openCps(String? port) async {
    final h = await _open(cpsVid, cpsPid, 'cdc');
    if (h == null) throw const NotFoundException('kein Funkgerät mit OpenN8 am USB-OTG (1fc9:0094)');
    return _AndroidByteLink(h);
  }

  @override
  Future<HidLink?> openBootloader() async {
    final h = await _open(bootVid, bootPid, 'hid');
    return h == null ? null : _AndroidHid(h);
  }

  @override
  Future<DfuControl?> openDfu() async {
    final h = await _open(dfuVid, dfuPid, 'dfu');
    return h == null ? null : _AndroidDfu(h);
  }
}

class _AndroidByteLink implements ByteLink {
  final int h;
  _AndroidByteLink(this.h);
  @override
  Future<void> write(List<int> data) => _call('write', {'h': h, 'data': Uint8List.fromList(data)});
  @override
  Future<Uint8List> read(int n, {Duration timeout = const Duration(seconds: 2)}) async {
    final r = await _call<Uint8List?>('read', {'h': h, 'n': n, 'timeout': timeout.inMilliseconds});
    if (r == null || r.length != n) throw ProtocolException('Zeitüberschreitung (${r?.length ?? 0} von $n Bytes)');
    return r;
  }

  @override
  Future<void> close() => _call('close', {'h': h});
}

class _AndroidHid implements HidLink {
  final int h;
  _AndroidHid(this.h);
  @override
  Future<void> write(List<int> report) => _call('write', {'h': h, 'data': Uint8List.fromList(report)});
  @override
  Future<Uint8List> read({Duration timeout = const Duration(seconds: 5)}) async {
    final r = await _call<Uint8List?>('readPacket', {'h': h, 'timeout': timeout.inMilliseconds});
    if (r == null || r.isEmpty) throw const ProtocolException('Bootloader antwortet nicht');
    return r;
  }

  @override
  Future<void> close() => _call('close', {'h': h});
}

class _AndroidDfu implements DfuControl {
  final int h;
  _AndroidDfu(this.h);
  @override
  Future<void> out(int request, int value, List<int> data) =>
      _call('control', {'h': h, 'type': 0x21, 'request': request, 'value': value, 'data': Uint8List.fromList(data)});
  @override
  Future<Uint8List> input(int request, int value, int length) async =>
      (await _call<Uint8List?>('control', {'h': h, 'type': 0xA1, 'request': request, 'value': value, 'length': length})) ??
      Uint8List(0);
  @override
  Future<void> close() => _call('close', {'h': h});
}
