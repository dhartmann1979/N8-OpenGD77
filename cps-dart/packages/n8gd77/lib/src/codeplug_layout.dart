/// Speicherlayout des Codeplugs (128-KiB-`.g77`-Format). Dateioffsets unter 0xB000 liegen im
/// EEPROM (gleiche Adresse), ab 0xB000 im SPI-Flash bei Offset + 0x70000.
library;

const codeplugSize = 0x20000;
const flashOffset = 0x70000;

enum Area { eeprom, flash }

class Region {
  final Area area;
  final int fileStart;
  final int fileEnd;
  const Region(this.area, this.fileStart, this.fileEnd);
  int deviceAddr(int fileOffset) => area == Area.eeprom ? fileOffset : fileOffset + flashOffset;
  int get length => fileEnd - fileStart;
}

const regions = [
  Region(Area.eeprom, 0x00E0, 0x6000),
  Region(Area.eeprom, 0x7500, 0xB000),
  Region(Area.flash, 0xB000, 0x1EE60),
];

int totalBytes() => regions.fold(0, (a, r) => a + r.length);

/// Rufzeichen und DMR-ID (BCD) aus einem Codeplug.
(String, int)? identity(List<int> cp) {
  if (cp.length < 0xEC) return null;
  final cs = StringBuffer();
  for (var i = 0xE0; i < 0xE8; i++) {
    if (cp[i] == 0xFF || cp[i] == 0) break;
    cs.writeCharCode(cp[i]);
  }
  var id = 0;
  for (var i = 0xE8; i < 0xEC; i++) {
    final hi = cp[i] >> 4, lo = cp[i] & 0x0F;
    if (hi > 9 || lo > 9) return (cs.toString(), 0);
    id = id * 100 + hi * 10 + lo;
  }
  return (cs.toString().trim(), id);
}
