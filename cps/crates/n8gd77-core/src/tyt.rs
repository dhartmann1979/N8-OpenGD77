// SPDX-License-Identifier: GPL-3.0-or-later
//! Firmware fuer die STM32-Geraete (TYT/Baofeng): DM-1701, MD-UV380/390, MD-9600, MD-380/390.
//!
//! Diese Geraete haben einen Hersteller-Bootloader, der sich als USB-DFU-Geraet `0483:df11`
//! meldet. Er nimmt die Firmware **verschluesselt** an (XOR mit einem Schluessel je Modell) und
//! entschluesselt sie selbst. Unterstuetzt werden zwei Dateiarten:
//!
//! * **TYT-Container** (`OutSecurityBin` …), z. B. `N8-OpenRTX-DM-1701.wrapped.bin`: wird so
//!   uebertragen, wie er in der Datei steht.
//! * **Rohes Image** (`.bin` ab 0x0800C000, z. B. `N8-OpenRTX-DM-1701.bin` oder eine selbst
//!   besorgte OpenDM1701-Datei): wird lokal mit dem Modellschluessel verschluesselt.
//!
//! Containerformat, Schluesseltabellen und Ablauf nach **radio_tool** von Kieran Harkin (v0l),
//! GPL-3.0 – <https://github.com/v0l/radio_tool>. Deshalb steht dieses Modul unter
//! GPL-3.0-or-later (der CPS als Ganzes ist GPL-2.0-or-later und damit kombinierbar).
//!
//! Der Bootloader selbst (0x08000000–0x0800BFFF) wird **nie** geloescht oder beschrieben.

use crate::{Error, Result};
use serde::{Deserialize, Serialize};

/// Erste Adresse, die die Firmware belegen darf; alles darunter ist Bootloader.
pub const FLASH_START: u32 = 0x0800_C000;
/// Ende des internen Flashs (STM32F405, 1 MiB).
pub const FLASH_END: u32 = 0x0810_0000;

/// Loeschbare Sektoren ab der Firmware-Startadresse: (Start, Groesse).
pub const SECTORS: [(u32, u32); 9] = [
    (0x0800_C000, 0x4000),
    (0x0801_0000, 0x1_0000),
    (0x0802_0000, 0x2_0000),
    (0x0804_0000, 0x2_0000),
    (0x0806_0000, 0x2_0000),
    (0x0808_0000, 0x2_0000),
    (0x080A_0000, 0x2_0000),
    (0x080C_0000, 0x2_0000),
    (0x080E_0000, 0x2_0000),
];

const MAGIC_BEGIN: &[u8; 16] = b"OutSecurityBin\0\0";
const MAGIC_END: &[u8; 16] = b"OutputBinDataEnd";
const HEADER_LEN: usize = 0x80;
const DATA_OFFSET: usize = 0x100;

const KEY_DM1701: &[u8] = include_bytes!("data/tyt/dm1701.bin");
const KEY_UV3X0: &[u8] = include_bytes!("data/tyt/uv3x0.bin");
const KEY_MD380: &[u8] = include_bytes!("data/tyt/md380.bin");
const KEY_MD9600: &[u8] = include_bytes!("data/tyt/md9600.bin");

/// STM32-Funkgeraete mit TYT-Bootloader.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum StmRadio {
    #[serde(rename = "DM1701")]
    Dm1701,
    #[serde(rename = "MDUV380")]
    MdUv380,
    #[serde(rename = "MD9600")]
    Md9600,
    #[serde(rename = "MD380")]
    Md380,
}

impl StmRadio {
    pub const ALL: [StmRadio; 4] = [
        StmRadio::Dm1701,
        StmRadio::MdUv380,
        StmRadio::Md9600,
        StmRadio::Md380,
    ];

    pub fn name(self) -> &'static str {
        match self {
            StmRadio::Dm1701 => "Baofeng DM-1701 / Retevis RT84",
            StmRadio::MdUv380 => "TYT MD-UV380/390 / Retevis RT3S",
            StmRadio::Md9600 => "TYT MD-9600 / Retevis RT90",
            StmRadio::Md380 => "TYT MD-380/390",
        }
    }

    /// Name der OpenRTX-Datei im Release.
    pub fn artifact(self) -> &'static str {
        match self {
            StmRadio::Dm1701 => "N8-OpenRTX-DM-1701.wrapped.bin",
            StmRadio::MdUv380 => "N8-OpenRTX-MD-UV380-390.wrapped.bin",
            StmRadio::Md9600 => "N8-OpenRTX-MD-9600.wrapped.bin",
            StmRadio::Md380 => "N8-OpenRTX-MD-380-390.wrapped.bin",
        }
    }

    fn key(self) -> &'static [u8] {
        match self {
            StmRadio::Dm1701 => KEY_DM1701,
            StmRadio::MdUv380 => KEY_UV3X0,
            StmRadio::Md9600 => KEY_MD9600,
            StmRadio::Md380 => KEY_MD380,
        }
    }

    /// Modell zur Kennung im Container-Kopf (erstes Byte = Laenge des Rests).
    fn from_counter_magic(magic: &[u8]) -> Option<StmRadio> {
        match magic {
            [0x01, 0x0f] => Some(StmRadio::Dm1701),
            [0x02, 0x16 | 0x17, 0x0c] => Some(StmRadio::MdUv380),
            // MD-2017 nutzt denselben Schluessel wie die MD-UV380
            [0x01, 0x18 | 0x19] | [0x02, 0x18 | 0x19, 0x0c] => Some(StmRadio::MdUv380),
            [0x01, 0x14] => Some(StmRadio::Md9600),
            [0x01, 0x0d | 0x10 | 0x1b] => Some(StmRadio::Md380),
            _ => None,
        }
    }
}

impl std::str::FromStr for StmRadio {
    type Err = String;
    fn from_str(s: &str) -> std::result::Result<Self, Self::Err> {
        match s
            .to_ascii_uppercase()
            .replace(['-', '_', ' ', '/'], "")
            .as_str()
        {
            "DM1701" | "RT84" => Ok(StmRadio::Dm1701),
            "MDUV380" | "MDUV390" | "MDUV380390" | "UV380" | "UV390" | "RT3S" => {
                Ok(StmRadio::MdUv380)
            }
            "MD9600" | "RT90" => Ok(StmRadio::Md9600),
            "MD380" | "MD390" | "MD380390" => Ok(StmRadio::Md380),
            _ => Err(format!("unbekanntes STM32-Geraet: {s}")),
        }
    }
}

/// Ein Bereich, wie er an den Bootloader geht (bereits verschluesselt).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Region {
    pub address: u32,
    pub data: Vec<u8>,
}

/// Fertig vorbereitete Firmware fuer den Bootloader.
#[derive(Debug, Clone)]
pub struct Prepared {
    /// Modell laut Container; bei rohen Images das gewaehlte Modell.
    pub radio: StmRadio,
    /// War die Datei ein TYT-Container?
    pub container: bool,
    pub regions: Vec<Region>,
}

impl Prepared {
    pub fn len(&self) -> usize {
        self.regions.iter().map(|r| r.data.len()).sum()
    }

    pub fn is_empty(&self) -> bool {
        self.len() == 0
    }
}

fn xor(data: &mut [u8], key: &[u8]) {
    for (b, k) in data.iter_mut().zip(key.iter().cycle()) {
        *b ^= k;
    }
}

fn u32_at(b: &[u8], at: usize) -> Option<u32> {
    Some(u32::from_le_bytes(b.get(at..at + 4)?.try_into().ok()?))
}

/// Prueft, ob ein Bereich vollstaendig im erlaubten Flash liegt (nie im Bootloader).
fn check_range(address: u32, len: usize) -> Result<()> {
    let end = u64::from(address) + len as u64;
    if len == 0 || address < FLASH_START || end > u64::from(FLASH_END) {
        return Err(Error::Protocol(format!(
            "Firmware-Bereich {address:#010x}+{len:#x} liegt ausserhalb von \
             {FLASH_START:#010x}–{FLASH_END:#010x} (Bootloader wird nie ueberschrieben)"
        )));
    }
    Ok(())
}

/// Sieht der Anfang wie eine Cortex-M-Vektortabelle einer Firmware ab 0x0800C000 aus?
fn plain_vectors_ok(image: &[u8]) -> bool {
    let (Some(sp), Some(reset)) = (u32_at(image, 0), u32_at(image, 4)) else {
        return false;
    };
    // Stack im SRAM (0x2000_0000..) oder CCM (0x1000_0000..0x1001_0000)
    let sp_ok =
        (0x2000_0000..=0x2002_0000).contains(&sp) || (0x1000_0000..=0x1001_0000).contains(&sp);
    sp_ok && (FLASH_START..FLASH_END).contains(&reset) && reset & 1 == 1
}

/// Liest einen TYT-Container (Daten bleiben verschluesselt, so wie sie der Bootloader erwartet).
fn parse_container(file: &[u8]) -> Result<Prepared> {
    let bad = |what: &str| Error::Protocol(format!("TYT-Container beschaedigt: {what}"));
    let header = file.get(..HEADER_LEN).ok_or_else(|| bad("zu kurz"))?;
    let len = header[0x30] as usize;
    if len > 3 {
        return Err(bad("Modellkennung"));
    }
    let radio = StmRadio::from_counter_magic(&header[0x30..0x31 + len])
        .ok_or_else(|| Error::Protocol("TYT-Container fuer ein unbekanntes Modell".into()))?;
    let mut count = u32_at(header, 0x7c).ok_or_else(|| bad("Bereichszahl"))?;
    if count == u32::MAX {
        count = 1;
    }
    if count == 0 || count > 16 {
        return Err(bad("Bereichszahl"));
    }
    let mut regions = Vec::new();
    let mut at = DATA_OFFSET;
    for i in 0..count as usize {
        let address = u32_at(file, HEADER_LEN + i * 8).ok_or_else(|| bad("Bereichstabelle"))?;
        let size =
            u32_at(file, HEADER_LEN + i * 8 + 4).ok_or_else(|| bad("Bereichstabelle"))? as usize;
        check_range(address, size)?;
        let data = file
            .get(at..at.checked_add(size).ok_or_else(|| bad("Laenge"))?)
            .ok_or_else(|| bad("Daten abgeschnitten"))?
            .to_vec();
        at += size;
        regions.push(Region { address, data });
    }
    Ok(Prepared {
        radio,
        container: true,
        regions,
    })
}

/// Bereitet eine Firmware-Datei fuer das gewaehlte Geraet vor.
///
/// Ein Container fuer ein anderes Modell wird abgelehnt. Ein rohes Image wird mit dem Schluessel
/// des gewaehlten Modells verschluesselt und an 0x0800C000 gelegt.
pub fn prepare(file: &[u8], radio: StmRadio) -> Result<Prepared> {
    if file.starts_with(MAGIC_BEGIN) {
        let p = parse_container(file)?;
        if p.radio != radio {
            return Err(Error::Protocol(format!(
                "Die Datei ist fuer {}, gewaehlt ist {}",
                p.radio.name(),
                radio.name()
            )));
        }
        return Ok(p);
    }
    if file.starts_with(b"SGL!") {
        return Err(Error::Protocol(
            "Das ist eine SGL-Datei fuer GD-77/DM-1801/RD-5R, nicht fuer STM32-Geraete".into(),
        ));
    }
    if !plain_vectors_ok(file) {
        return Err(Error::Protocol(
            "Keine Firmware fuer STM32-Geraete erkannt (weder TYT-Container noch Image ab 0x0800C000)"
                .into(),
        ));
    }
    check_range(FLASH_START, file.len())?;
    let mut data = file.to_vec();
    xor(&mut data, radio.key());
    Ok(Prepared {
        radio,
        container: false,
        regions: vec![Region {
            address: FLASH_START,
            data,
        }],
    })
}

/// Sektoren, die ein Bereich beruehrt: (Startadresse des Sektors, Groesse).
pub fn sectors_for(address: u32, len: usize) -> Vec<(u32, u32)> {
    let end = u64::from(address) + len as u64;
    SECTORS
        .iter()
        .copied()
        .filter(|&(s, size)| {
            u64::from(s) < end && u64::from(s) + u64::from(size) > u64::from(address)
        })
        .collect()
}

/// Baut einen TYT-Container (fuer Tests und zum Weitergeben eigener Images).
pub fn wrap(radio: StmRadio, image: &[u8]) -> Vec<u8> {
    let magic: &[u8] = match radio {
        StmRadio::Dm1701 => &[0x01, 0x0f],
        StmRadio::MdUv380 => &[0x02, 0x17, 0x0c],
        StmRadio::Md9600 => &[0x01, 0x14],
        StmRadio::Md380 => &[0x01, 0x0d],
    };
    let model: &[u8] = match radio {
        StmRadio::Dm1701 => b"DM1701",
        StmRadio::Md380 => b"JST51",
        _ => b"MD-9600",
    };
    let mut out = Vec::with_capacity(DATA_OFFSET + image.len() + 0x100);
    out.extend_from_slice(MAGIC_BEGIN);
    let mut field = [0xffu8; 16];
    field[..model.len()].copy_from_slice(model);
    field[model.len()] = 0;
    field[model.len() + 1] = 0;
    out.extend_from_slice(&field);
    for v in [0x3000_0230u32, 0x4700_4000, 0, 0] {
        out.extend_from_slice(&v.to_le_bytes());
    }
    let mut counter = [0u8; 76];
    for (i, c) in counter.iter_mut().enumerate() {
        *c = if i > 0x20 { 0xff } else { i as u8 };
    }
    counter[..magic.len()].copy_from_slice(magic);
    out.extend_from_slice(&counter);
    out.extend_from_slice(&1u32.to_le_bytes());
    out.extend_from_slice(&FLASH_START.to_le_bytes());
    out.extend_from_slice(&(image.len() as u32).to_le_bytes());
    out.resize(DATA_OFFSET, 0xff);
    let mut data = image.to_vec();
    xor(&mut data, radio.key());
    out.extend_from_slice(&data);
    out.resize(out.len() + 0x100 - 16, 0xff);
    out.extend_from_slice(MAGIC_END);
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    fn plain(len: usize) -> Vec<u8> {
        let mut v: Vec<u8> = (0..len).map(|i| (i % 251) as u8).collect();
        v[0..4].copy_from_slice(&0x2002_0000u32.to_le_bytes());
        v[4..8].copy_from_slice(&0x0800_C1C1u32.to_le_bytes());
        v
    }

    #[test]
    fn keys_have_full_length() {
        for r in StmRadio::ALL {
            assert_eq!(r.key().len(), 1024);
        }
    }

    #[test]
    fn plain_image_and_container_give_the_same_bytes() {
        let img = plain(0x3_1234);
        let a = prepare(&img, StmRadio::Dm1701).unwrap();
        let b = prepare(&wrap(StmRadio::Dm1701, &img), StmRadio::Dm1701).unwrap();
        assert!(!a.container && b.container);
        assert_eq!(a.regions, b.regions);
        assert_eq!(a.regions[0].address, FLASH_START);
        // verschluesselt, nicht roh
        assert_ne!(a.regions[0].data, img);
    }

    #[test]
    fn wrong_model_container_is_refused() {
        let c = wrap(StmRadio::MdUv380, &plain(0x1000));
        assert!(prepare(&c, StmRadio::Dm1701).is_err());
        assert_eq!(
            prepare(&c, StmRadio::MdUv380).unwrap().radio,
            StmRadio::MdUv380
        );
    }

    #[test]
    fn bootloader_is_never_touched() {
        let mut c = wrap(StmRadio::Dm1701, &plain(0x1000));
        c[HEADER_LEN..HEADER_LEN + 4].copy_from_slice(&0x0800_0000u32.to_le_bytes());
        assert!(prepare(&c, StmRadio::Dm1701).is_err());
        // zu gross fuer den Flash
        assert!(prepare(&plain(0xF_4001), StmRadio::Dm1701).is_err());
        // keine Firmware
        assert!(prepare(&[0u8; 4096], StmRadio::Dm1701).is_err());
        assert!(prepare(b"SGL!xxxx", StmRadio::Dm1701).is_err());
    }

    #[test]
    fn sectors_cover_exactly_the_image() {
        assert_eq!(sectors_for(FLASH_START, 1), vec![(0x0800_C000, 0x4000)]);
        assert_eq!(
            sectors_for(FLASH_START, 0x4001),
            vec![(0x0800_C000, 0x4000), (0x0801_0000, 0x1_0000)]
        );
        let all = sectors_for(FLASH_START, (FLASH_END - FLASH_START) as usize);
        assert_eq!(all.len(), SECTORS.len());
        let covered: u32 = all.iter().map(|s| s.1).sum();
        assert_eq!(covered, FLASH_END - FLASH_START);
    }
}
