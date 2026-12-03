//! Unterstuetzte Funkgeraete.

use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum Radio {
    #[serde(rename = "GD77")]
    Gd77,
    #[serde(rename = "GD77S")]
    Gd77s,
    #[serde(rename = "DM1801")]
    Dm1801,
    #[serde(rename = "RD5R")]
    Rd5r,
}

/// Bootloader-spezifische Kennungen, aus den Herstellerdateien bzw. per USB-Mitschnitt ermittelt.
#[cfg_attr(not(feature = "hardware"), allow(dead_code))]
pub(crate) struct BootloaderIds {
    /// Antwort auf die Kennungsabfrage ("DV01" ...).
    pub model_tag: &'static [u8; 4],
    /// Schluessel, der mit der Kennung gesendet wird.
    pub encode_key: [u8; 4],
    pub modem1: &'static [u8],
    pub modem2: &'static [u8],
    /// Startversatz in der Schluesseltabelle und erwartete Laenge (inkl. 1 Fuellbyte).
    pub sgl_shift: usize,
    pub sgl_length: usize,
    pub sgl_header: &'static [u8],
}

impl Radio {
    pub const ALL: [Radio; 4] = [Radio::Gd77, Radio::Gd77s, Radio::Dm1801, Radio::Rd5r];

    pub fn name(self) -> &'static str {
        match self {
            Radio::Gd77 => "Radioddity GD-77",
            Radio::Gd77s => "Radioddity GD-77S",
            Radio::Dm1801 => "Baofeng DM-1801 / DM-1801A",
            Radio::Rd5r => "Baofeng RD-5R",
        }
    }

    /// Name des CI-Artefakts ohne Codec.
    pub fn artifact(self) -> &'static str {
        match self {
            Radio::Gd77 => "N8-OpenGD77-GD77-nocodec.bin",
            Radio::Gd77s => "N8-OpenGD77-GD77s-nocodec.bin",
            Radio::Dm1801 => "N8-OpenGD77-DM1801-nocodec.bin",
            Radio::Rd5r => "N8-OpenGD77-RD5R-nocodec.bin",
        }
    }

    pub fn from_tag(tag: &[u8]) -> Option<Radio> {
        Radio::ALL
            .into_iter()
            .find(|r| tag.starts_with(r.ids().model_tag))
    }

    pub(crate) fn ids(self) -> BootloaderIds {
        match self {
            Radio::Gd77 => BootloaderIds {
                model_tag: b"DV01",
                encode_key: [0x61, 0x6D, 0x6E, 0x62],
                modem1: b"SG-MD-760\xff\xff\xff\xff\xff\xff\xff",
                modem2: b"MD-760\xff\xff",
                sgl_shift: 0x0807,
                sgl_length: 0x77001,
                sgl_header: include_bytes!("data/header318_0x0807.bin"),
            },
            Radio::Gd77s => BootloaderIds {
                model_tag: b"DV02",
                encode_key: [0x6D, 0x40, 0x7D, 0x63],
                modem1: b"SG-MD-730\xff\xff\xff\xff\xff\xff\xff",
                modem2: b"MD-730\xff\xff",
                sgl_shift: 0x2a8e,
                sgl_length: 0x77001,
                sgl_header: include_bytes!("data/header120_0x2a8e.bin"),
            },
            Radio::Dm1801 => BootloaderIds {
                model_tag: b"DV03",
                encode_key: [0x74, 0x21, 0x44, 0x39],
                modem1: b"BF-DMR\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff",
                modem2: b"1801\xff\xff\xff\xff",
                sgl_shift: 0x2c7c,
                sgl_length: 0x78001,
                sgl_header: include_bytes!("data/header219_0x2c7c.bin"),
            },
            Radio::Rd5r => BootloaderIds {
                // Der RD-5R meldet sich ebenfalls als DV02, Unterscheidung nur ueber den Schluessel.
                model_tag: b"DV02",
                encode_key: [0x53, 0x36, 0x37, 0x62],
                modem1: b"BF-5R\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff",
                modem2: b"BF-5R\xff\xff\xff",
                sgl_shift: 0x306e,
                sgl_length: 0x78001,
                sgl_header: include_bytes!("data/header217_0x306e.bin"),
            },
        }
    }
}

impl std::str::FromStr for Radio {
    type Err = String;
    fn from_str(s: &str) -> Result<Self, Self::Err> {
        match s.to_ascii_uppercase().replace(['-', '_', ' '], "").as_str() {
            "GD77" => Ok(Radio::Gd77),
            "GD77S" => Ok(Radio::Gd77s),
            "DM1801" | "DM1801A" | "DM860" => Ok(Radio::Dm1801),
            "RD5R" | "DM5R" => Ok(Radio::Rd5r),
            _ => Err(format!("unbekanntes Geraet: {s}")),
        }
    }
}
