//! Speicherlayout des Codeplugs (kompatibel zum bekannten 128-KiB-`.g77`-Format).
//!
//! Dateioffsets unter `0xB000` liegen im EEPROM des Geraets (gleiche Adresse),
//! Dateioffsets ab `0xB000` liegen im SPI-Flash bei `Offset + 0x70000`.

/// Groesse einer Codeplug-Datei.
pub const CODEPLUG_SIZE: usize = 0x20000;
/// Versatz zwischen Dateioffset und Flash-Adresse fuer den Flash-Teil.
pub const FLASH_OFFSET: u32 = 0x70000;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Area {
    Eeprom,
    Flash,
}

/// Ein zusammenhaengender Bereich, der gelesen/geschrieben wird.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Region {
    pub area: Area,
    /// Offset in der Codeplug-Datei.
    pub file_start: usize,
    pub file_end: usize,
}

impl Region {
    /// Geraeteadresse fuer einen Dateioffset in diesem Bereich.
    pub fn device_addr(&self, file_offset: usize) -> u32 {
        match self.area {
            Area::Eeprom => file_offset as u32,
            Area::Flash => file_offset as u32 + FLASH_OFFSET,
        }
    }
    pub fn len(&self) -> usize {
        self.file_end - self.file_start
    }
    pub fn is_empty(&self) -> bool {
        self.len() == 0
    }
}

/// Bereiche, die der CPS liest und schreibt.
pub const REGIONS: [Region; 3] = [
    Region {
        area: Area::Eeprom,
        file_start: 0x00E0,
        file_end: 0x6000,
    },
    Region {
        area: Area::Eeprom,
        file_start: 0x7500,
        file_end: 0xB000,
    },
    Region {
        area: Area::Flash,
        file_start: 0xB000,
        file_end: 0x1EE60,
    },
];

/// Anzahl Bytes, die bei einem vollstaendigen Lese-/Schreibvorgang uebertragen werden.
pub fn total_bytes() -> usize {
    REGIONS.iter().map(Region::len).sum()
}

/// Rufzeichen und DMR-ID aus einem Codeplug lesen.
pub fn identity(codeplug: &[u8]) -> Option<(String, u32)> {
    let cs = codeplug.get(0xE0..0xE8)?;
    let callsign: String = cs
        .iter()
        .take_while(|&&b| b != 0xFF && b != 0)
        .map(|&b| b as char)
        .collect();
    // DMR-ID als BCD, 4 Bytes, hoechstwertige Stelle zuerst.
    let id_bytes = codeplug.get(0xE8..0xEC)?;
    let mut id = 0u32;
    for &b in id_bytes {
        let (hi, lo) = (b >> 4, b & 0x0F);
        if hi > 9 || lo > 9 {
            return Some((callsign, 0));
        }
        id = id * 100 + (hi as u32) * 10 + lo as u32;
    }
    Some((callsign.trim().to_string(), id))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn regions_are_sorted_and_in_bounds() {
        let mut last = 0;
        for r in REGIONS {
            assert!(
                r.file_start >= last && r.file_end > r.file_start && r.file_end <= CODEPLUG_SIZE
            );
            last = r.file_end;
        }
        // Kanaele 129+ liegen im Flash bei 0x7B1C0 (siehe firmware codeplug.c)
        assert_eq!(REGIONS[2].device_addr(0xB1C0), 0x7B1C0);
        // Kontakte im Flash bei 0x87620
        assert_eq!(REGIONS[2].device_addr(0x17620), 0x87620);
    }

    #[test]
    fn identity_parses_bcd() {
        let mut cp = vec![0xFFu8; CODEPLUG_SIZE];
        cp[0xE0..0xE6].copy_from_slice(b"DL1ABC");
        cp[0xE8..0xEC].copy_from_slice(&[0x02, 0x62, 0x12, 0x34]);
        assert_eq!(identity(&cp), Some(("DL1ABC".into(), 2621234)));
    }
}
