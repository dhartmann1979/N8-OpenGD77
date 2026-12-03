// Schlanke FFI-Anbindung an libusb-1.0 für USB-DFU (STM32-Bootloader) auf dem Desktop.
//
// Linux: libusb aus dem System. Windows: libusb-1.0.dll liegt neben der .exe (vom Build
// mitgeliefert). macOS: libusb-1.0.dylib im App-Bundle (Frameworks), sonst Homebrew.
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:n8gd77/n8gd77.dart';

typedef _InitN = Int32 Function(Pointer<Pointer<Void>>);
typedef _InitD = int Function(Pointer<Pointer<Void>>);
typedef _OpenN = Pointer<Void> Function(Pointer<Void>, Uint16, Uint16);
typedef _OpenD = Pointer<Void> Function(Pointer<Void>, int, int);
typedef _HIntN = Int32 Function(Pointer<Void>, Int32);
typedef _HIntD = int Function(Pointer<Void>, int);
typedef _CtrlN = Int32 Function(Pointer<Void>, Uint8, Uint8, Uint16, Uint16, Pointer<Uint8>, Uint16, Uint32);
typedef _CtrlD = int Function(Pointer<Void>, int, int, int, int, Pointer<Uint8>, int, int);
typedef _VoidPN = Void Function(Pointer<Void>);
typedef _VoidPD = void Function(Pointer<Void>);

DynamicLibrary _load() {
  final exeDir = File(Platform.resolvedExecutable).parent.path;
  final candidates = Platform.isWindows
      ? ['$exeDir\\libusb-1.0.dll', 'libusb-1.0.dll']
      : Platform.isMacOS
          ? [
              '$exeDir/../Frameworks/libusb-1.0.dylib',
              '/opt/homebrew/lib/libusb-1.0.dylib',
              '/usr/local/lib/libusb-1.0.dylib',
              'libusb-1.0.dylib',
            ]
          : ['libusb-1.0.so.0', 'libusb-1.0.so'];
  for (final c in candidates) {
    try {
      return DynamicLibrary.open(c);
    } catch (_) {}
  }
  throw const N8Exception('libusb-1.0 fehlt – sie wird für STM32-Geräte (DFU) gebraucht');
}

class _LibUsb {
  final DynamicLibrary lib;
  late final init = lib.lookupFunction<_InitN, _InitD>('libusb_init');
  late final openVidPid = lib.lookupFunction<_OpenN, _OpenD>('libusb_open_device_with_vid_pid');
  late final autoDetach = lib.lookupFunction<_HIntN, _HIntD>('libusb_set_auto_detach_kernel_driver');
  late final claim = lib.lookupFunction<_HIntN, _HIntD>('libusb_claim_interface');
  late final release = lib.lookupFunction<_HIntN, _HIntD>('libusb_release_interface');
  late final control = lib.lookupFunction<_CtrlN, _CtrlD>('libusb_control_transfer');
  late final close = lib.lookupFunction<_VoidPN, _VoidPD>('libusb_close');
  late final exit = lib.lookupFunction<_VoidPN, _VoidPD>('libusb_exit');
  _LibUsb(this.lib);
}

/// DFU-Steuertransfers (Klasse, Schnittstelle 0) über libusb.
class LibUsbDfu implements DfuControl {
  final _LibUsb _u;
  final Pointer<Void> _ctx;
  final Pointer<Void> _h;
  final Pointer<Uint8> _buf = calloc<Uint8>(4096);
  static const _timeoutMs = 5000;
  LibUsbDfu._(this._u, this._ctx, this._h);

  /// Öffnet das STM32-DFU-Gerät oder liefert null, wenn keins angesteckt ist.
  static LibUsbDfu? open() {
    final u = _LibUsb(_load());
    final pctx = calloc<Pointer<Void>>();
    try {
      final rc = u.init(pctx);
      if (rc != 0) throw N8Exception('libusb: Start fehlgeschlagen ($rc)');
      final ctx = pctx.value;
      final h = u.openVidPid(ctx, dfuVid, dfuPid);
      if (h == nullptr) {
        u.exit(ctx);
        return null;
      }
      u.autoDetach(h, 1);
      final c = u.claim(h, 0);
      if (c != 0) {
        u.close(h);
        u.exit(ctx);
        throw N8Exception(Platform.isWindows
            ? 'STM32-DFU: kein Zugriff ($c). Einmalig den WinUSB-Treiber mit Zadig installieren.'
            : 'STM32-DFU: kein Zugriff ($c). Unter Linux die udev-Regel aus dem Handbuch anlegen.');
      }
      return LibUsbDfu._(u, ctx, h);
    } finally {
      calloc.free(pctx);
    }
  }

  void _check(int rc, String what) {
    if (rc < 0) throw ProtocolException('DFU $what: USB-Fehler $rc');
  }

  @override
  Future<void> out(int request, int value, List<int> data) async {
    _buf.asTypedList(data.length).setAll(0, data);
    _check(_u.control(_h, 0x21, request, value, 0, _buf, data.length, _timeoutMs), 'senden');
  }

  @override
  Future<Uint8List> input(int request, int value, int length) async {
    final n = _u.control(_h, 0xA1, request, value, 0, _buf, length, _timeoutMs);
    _check(n, 'lesen');
    return Uint8List.fromList(_buf.asTypedList(n));
  }

  @override
  Future<void> close() async {
    _u.release(_h, 0);
    _u.close(_h);
    _u.exit(_ctx);
    calloc.free(_buf);
  }
}
