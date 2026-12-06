// Gemeinsame Schnittstelle für den USB-Zugriff und die Geräte-Aufgaben der App.
//
// Desktop: libserialport, hidapi und libusb über FFI – in einem Hintergrund-Isolate, damit
// die Oberfläche beim Lesen und Flashen flüssig bleibt. Android: USB-Host-API über USB-OTG.
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:n8gd77/n8gd77.dart';

import 'android.dart';
import 'desktop.dart';

abstract class DeviceAccess {
  Future<List<String>> cpsPorts();
  Future<ByteLink> openCps(String? port);

  /// HID-Bootloader der GD-77-Familie oder null, wenn keiner angesteckt ist.
  Future<HidLink?> openBootloader();

  /// STM32-DFU-Bootloader oder null, wenn keiner angesteckt ist.
  Future<DfuControl?> openDfu();
}

DeviceAccess _platform() => Platform.isAndroid ? AndroidDevices() : DesktopDevices();

typedef DeviceJob<T> = Future<T> Function(DeviceAccess d, Progress p);

Future<T> _isolateEntry<T>((DeviceJob<T>, SendPort) a) {
  final (job, port) = a;
  return job(DesktopDevices(), throttled((f, s) => port.send((f, s))));
}

/// Eigene Funktion, damit die Isolate-Closure nur [job] und [port] einfängt – nie [onProgress]
/// (das hängt an AppState mit der SQLite-Datenbank, die sich nicht in ein Isolate schicken lässt).
Future<T> _runInIsolate<T>(DeviceJob<T> job, SendPort port) => Isolate.run(() => _isolateEntry<T>((job, port)));

/// Führt eine Geräte-Aufgabe aus. [job] muss eine Funktion ohne Bezug auf die Oberfläche sein
/// (am besten eine der Funktionen unten), denn sie läuft auf dem Desktop in einem eigenen Isolate.
Future<T> runDeviceJob<T>(DeviceJob<T> job, Progress onProgress) async {
  if (Platform.isAndroid) return job(_platform(), throttled(onProgress));
  final rp = ReceivePort();
  rp.listen((m) {
    final (f, s) = m as (double, String);
    onProgress(f, s);
  });
  try {
    return await _runInIsolate(job, rp.sendPort);
  } finally {
    rp.close();
  }
}

// ------------------------------------------------------------------ Aufgaben

class ScanResult {
  final List<String> cpsPorts;
  final String? bootloader;
  final String? dfu;
  const ScanResult(this.cpsPorts, this.bootloader, this.dfu);
}

Future<ScanResult> scanDevices(DeviceAccess d, Progress _) async {
  final ports = await d.cpsPorts().catchError((_) => <String>[]);
  String? boot;
  try {
    final h = await d.openBootloader();
    if (h != null) {
      try {
        boot = (await Bootloader(h).probe())?.label ?? 'Unbekanntes Modell';
      } catch (e) {
        boot = 'Antwortet nicht: $e';
      } finally {
        await h.close();
      }
    }
  } catch (_) {}
  String? dfu;
  try {
    final c = await d.openDfu();
    if (c != null) {
      try {
        dfu = await Dfu(c).identify().catchError((_) => 'STM32-DFU');
      } finally {
        await c.close();
      }
    }
  } on N8Exception catch (e) {
    dfu = 'STM32-DFU, kein Zugriff: $e';
  } catch (_) {}
  return ScanResult(ports, boot, dfu);
}

DeviceJob<Uint8List> readCodeplugJob(String? port) => (d, p) async {
      final link = await d.openCps(port);
      try {
        return await Cps(link).readCodeplug(p);
      } finally {
        await link.close();
      }
    };

/// Schreibt den Codeplug. Mit [previous] (zuletzt vom selben Gerät gelesen) werden nur
/// geänderte Blöcke übertragen – das spart beim typischen Bearbeiten den Großteil der Zeit.
DeviceJob<void> writeCodeplugJob(String? port, Uint8List image, Uint8List? previous) => (d, p) async {
      final link = await d.openCps(port);
      try {
        await Cps(link).writeCodeplug(image, p, previous: previous);
      } finally {
        await link.close();
      }
    };

DeviceJob<void> writeDmrIdsJob(String? port, Uint8List image) => (d, p) async {
      final link = await d.openCps(port);
      try {
        await Cps(link).writeDmrIds(image, p);
      } finally {
        await link.close();
      }
    };

DeviceJob<void> flashMk22Job(Radio radio, Uint8List image) => (d, p) async {
      final h = await d.openBootloader();
      if (h == null) throw const NotFoundException('kein Funkgerät im Bootloader-Modus (USB 15a2:0073)');
      try {
        await Bootloader(h).flash(radio, image, p);
      } finally {
        await h.close();
      }
    };

DeviceJob<void> flashStmJob(Prepared fw) => (d, p) async {
      final c = await d.openDfu();
      if (c == null) throw const NotFoundException('kein STM32-Gerät im DFU-Bootloader (USB 0483:df11)');
      try {
        await Dfu(c).flash(fw, p);
      } finally {
        await c.close();
      }
    };
