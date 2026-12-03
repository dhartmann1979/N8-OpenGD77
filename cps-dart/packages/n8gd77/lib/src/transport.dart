import 'dart:typed_data';

/// Byte-Strom zum Gerät (USB-CDC seriell). Implementierungen: Desktop über libserialport,
/// Android über USB-OTG, Tests über einen nachgebildeten Funk.
abstract class ByteLink {
  Future<void> write(List<int> data);

  /// Liest genau [n] Bytes oder wirft nach [timeout] eine Ausnahme.
  Future<Uint8List> read(int n, {Duration timeout = const Duration(seconds: 2)});
  Future<void> close();
}

/// HID-Gerät mit festen Berichten (Hersteller-Bootloader der GD-77-Familie).
abstract class HidLink {
  Future<void> write(List<int> report);
  Future<Uint8List> read({Duration timeout = const Duration(seconds: 5)});
  Future<void> close();
}
