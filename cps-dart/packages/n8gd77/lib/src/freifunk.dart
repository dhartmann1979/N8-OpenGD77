/// Freifunk-Regeln (lizenzfreier Funk): Senden nur auf den zugelassenen Kanälen mit 12,5 kHz,
/// PMR446 mit höchstens 500 mW, Freenet (Vfg. 45/2025) mit höchstens 1 W, jeweils FM oder DMR.
/// Empfangen darf man alles. Entspricht `freifunk.c` der Firmware, nicht abschaltbar.
///
/// Betriebsart: AFU (alle Amateurfunkbänder frei) oder Freifunk (nur PMR446 und Freenet). Sie steht
/// im Codeplug und lässt sich auch am Gerät umschalten; die OpenN8-Firmware sperrt dann selbst.
library;

import 'plug.dart';

/// Höchste erlaubte Leistungsstufe auf PMR446 (Index in [powerMw]: 3 = 500 mW).
const maxPowerPmr446 = 3;

/// Höchste erlaubte Leistungsstufe auf Freenet (5 = 1 W).
const maxPowerFreenet = 5;

/// Marker im Codeplug, den die OpenN8-Firmware auswertet: "FK" = Freifunk, "AF" = AFU.
const markerAddr = 0xEE;
const marker = [0x46, 0x4B];
const markerAfu = [0x41, 0x46];

enum FfBand {
  pmr446('PMR446', maxPowerPmr446, '500 mW'),
  freenet('Freenet', maxPowerFreenet, '1 W');

  final String label;
  final int maxPower;
  final String maxLabel;
  const FfBand(this.label, this.maxPower, this.maxLabel);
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
  return null;
}

/// Höchste Leistungsstufe auf dieser Sendefrequenz, null = keine Freifunk-Grenze.
int? maxPowerFor(int txHz) => band(txHz)?.maxPower;

bool _tooStrong(Channel c) {
  final m = maxPowerFor(c.txHz);
  return m != null && (c.power == 0 || c.power > m);
}

/// Wendet die Regeln an: unzulässiges Senden wird „nur Empfang“, Leistung auf Freifunk-Kanälen
/// höchstens 500 mW (PMR446) bzw. 1 W (Freenet); Stufe 0 = Grundeinstellung des Geräts zählt als zu hoch.
///
/// [freifunkMode] setzt zusätzlich alle anderen Kanäle auf „nur Empfang“. Für die OpenN8-Firmware
/// ist das nicht nötig (sie sperrt im Freifunk-Modus selbst, und am Gerät lässt sich auf AFU zurückschalten);
/// gebraucht wird es für Exporte in Hersteller-Firmware.
Channel enforce(Channel ch, bool freifunkMode) {
  final c = ch.copy();
  if (txBlockReason(c, freifunkMode) != null) c.rxOnly = true;
  if (_tooStrong(c)) c.power = maxPowerFor(c.txHz)!;
  return c;
}

/// Hinweise für die Oberfläche (was beim Schreiben geändert wird bzw. was die Firmware sperrt).
List<String> notes(Channel ch, bool freifunkMode) {
  final out = <String>[];
  if (!ch.rxOnly) {
    final r = txBlockReason(ch, false);
    if (r != null) {
      out.add('$r – Kanal wird auf „nur Empfang“ gesetzt');
    } else if (freifunkMode && band(ch.txHz) == null) {
      out.add('Freifunk-Modus: hier sendet das Gerät nicht (in der Betriebsart AFU schon)');
    }
  }
  if (_tooStrong(ch)) out.add('Leistung wird auf ${band(ch.txHz)!.maxLabel} begrenzt');
  return out;
}
