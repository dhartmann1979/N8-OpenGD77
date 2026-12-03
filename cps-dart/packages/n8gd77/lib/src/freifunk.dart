/// Freifunk-Regeln (lizenzfreier Funk): Senden nur auf den zugelassenen Kanälen mit höchstens
/// 0,5 W ERP, empfangen darf man alles. Entspricht `freifunk.c` der Firmware, nicht abschaltbar.
library;

import 'plug.dart';

/// Höchste erlaubte Leistungsstufe (3 = 500 mW).
const maxPower = 3;

/// Marker im Codeplug, den die N8-Firmware auswertet ("FK").
const markerAddr = 0xEE;
const marker = [0x46, 0x4B];

enum FfBand {
  pmr446('PMR446'),
  freenet('Freenet');

  final String label;
  const FfBand(this.label);
}

const pmr446FirstHz = 446006250;
const pmr446StepHz = 12500;
const pmr446Channels = 16;
const freenetHz = [149025000, 149037500, 149050000, 149087500, 149100000, 149112500];

FfBand? band(int hz) {
  if (hz >= 446000000 && hz <= 446200000) return FfBand.pmr446;
  if (hz >= 149018750 && hz <= 149118750) return FfBand.freenet;
  return null;
}

/// Zugelassener Freifunk-Kanal? Liefert Band und Kanalnummer.
(FfBand, int)? channel(int hz) {
  switch (band(hz)) {
    case FfBand.pmr446:
      final off = hz - pmr446FirstHz;
      if (off >= 0 && off % pmr446StepHz == 0 && off ~/ pmr446StepHz < pmr446Channels) {
        return (FfBand.pmr446, off ~/ pmr446StepHz + 1);
      }
      return null;
    case FfBand.freenet:
      final i = freenetHz.indexOf(hz);
      return i < 0 ? null : (FfBand.freenet, i + 1);
    case null:
      return null;
  }
}

/// Warum auf diesem Kanal nicht gesendet werden darf (null = Senden erlaubt).
String? txBlockReason(Channel ch, bool freifunkMode) {
  final b = band(ch.txHz);
  if (b == null) return freifunkMode ? 'Freifunk-Modus: hier ist nur Empfang erlaubt' : null;
  if (channel(ch.txHz) == null) return '${b.label}: keine zugelassene Kanalfrequenz';
  if (ch.wide) return '${b.label}: nur 12,5 kHz erlaubt';
  if (b == FfBand.freenet && ch.mode == Mode.dmr) return 'Freenet: nur analoges FM erlaubt';
  return null;
}

/// Wendet die Regeln an: unzulässiges Senden wird „nur Empfang“, Leistung auf Freifunk-Kanälen
/// höchstens 500 mW (Stufe 0 = Grundeinstellung des Geräts zählt als zu hoch).
Channel enforce(Channel ch, bool freifunkMode) {
  final c = ch.copy();
  if (txBlockReason(c, freifunkMode) != null) c.rxOnly = true;
  if (band(c.txHz) != null && (c.power == 0 || c.power > maxPower)) c.power = maxPower;
  return c;
}

/// Hinweise für die Oberfläche (was beim Schreiben geändert wird).
List<String> notes(Channel ch, bool freifunkMode) {
  final out = <String>[];
  if (!ch.rxOnly) {
    final r = txBlockReason(ch, freifunkMode);
    if (r != null) out.add('$r – Kanal wird auf „nur Empfang“ gesetzt');
  }
  if (band(ch.txHz) != null && (ch.power == 0 || ch.power > maxPower)) out.add('Leistung wird auf 500 mW begrenzt');
  return out;
}
