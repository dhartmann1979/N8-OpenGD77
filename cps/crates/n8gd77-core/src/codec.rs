//! AMBE-Codec aus der offiziellen GD-77-Firmware in ein N8-Image einsetzen.
//!
//! Der Codec wird **nie** mit dem Projekt verteilt. Der Nutzer laedt die offizielle
//! Firmware selbst beim Hersteller und der CPS setzt die Bereiche lokal ein.
//!
//! Es gibt zwei Speicherlayouts:
//! * **Classic** (N8-OpenGD77, Stand open-ham 2022): Spender GD-77 V3.1.1
//! * **Next** (N8-OpenGD77-NEXT, Stand 2023, experimentell): Spender GD-77 V4.3.6

use crate::{sgl, Error, Result};

/// Codec-Bereiche des klassischen Images als Image-Offsets (Image-Basis = Flash 0x4000).
pub const CODEC_RANGES: [(usize, usize); 2] = [(0x0400, 0x4000), (0x4C000, 0x77000)];
/// Groesse eines klassischen N8-OpenGD77-Images.
pub const IMAGE_SIZE: usize = 0x77000;

/// Codec-Bereiche des NEXT-Images: Flash 0x4400 (16 KiB) und 0x54000 (163984 Bytes).
pub const CODEC_RANGES_NEXT: [(usize, usize); 2] = [(0x0400, 0x4400), (0x50000, 0x50000 + 163_984)];
/// Groesse eines N8-OpenGD77-NEXT-Images.
pub const IMAGE_SIZE_NEXT: usize = 0x50000 + 163_984;

/// Kennungen, die die Firmware von 2023 in `codecIsAvailable()` prueft.
const NEXT_SIGNATURES: [(usize, u32); 2] = [(0x0400, 0x0300_EA81), (0x50000, 0xD01C_2802)];

/// Speicherlayout eines Firmware-Images.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Layout {
    Classic,
    Next,
}

impl Layout {
    /// Erkennt das Layout an der Groesse eines N8-Images.
    pub fn of_image(image: &[u8]) -> Option<Layout> {
        match image.len() {
            IMAGE_SIZE => Some(Layout::Classic),
            IMAGE_SIZE_NEXT => Some(Layout::Next),
            _ => None,
        }
    }

    pub fn ranges(self) -> &'static [(usize, usize); 2] {
        match self {
            Layout::Classic => &CODEC_RANGES,
            Layout::Next => &CODEC_RANGES_NEXT,
        }
    }

    pub fn image_size(self) -> usize {
        match self {
            Layout::Classic => IMAGE_SIZE,
            Layout::Next => IMAGE_SIZE_NEXT,
        }
    }

    /// Startposition in der SGL-Schluesseltabelle der passenden Spender-Firmware.
    fn key_start(self) -> usize {
        match self {
            Layout::Classic => 0,
            Layout::Next => 17611,
        }
    }

    /// Name der offiziellen Firmware, aus der der Codec stammt.
    pub fn donor(self) -> &'static str {
        match self {
            Layout::Classic => "GD-77 3.1.1",
            Layout::Next => "GD-77 4.3.6",
        }
    }
}

/// Entschluesselte offizielle Firmware mit dem Layout, zu dem sie als Spender passt.
pub struct OfficialFirmware {
    pub plain: Vec<u8>,
    pub layout: Layout,
}

fn u32_at(image: &[u8], at: usize) -> Option<u32> {
    image
        .get(at..at + 4)
        .map(|b| u32::from_le_bytes(b.try_into().unwrap()))
}

fn vectors_ok(image: &[u8]) -> bool {
    // Vektortabelle mit Stack-Pointer im SRAM und Reset-Vektor im Flash (Thumb).
    let (Some(sp), Some(reset)) = (u32_at(image, 0), u32_at(image, 4)) else {
        return false;
    };
    (0x1FFF_0000..=0x2001_0000).contains(&sp)
        && (0x4000..0x8_0000).contains(&reset)
        && reset & 1 == 1
}

fn next_signatures_ok(image: &[u8]) -> bool {
    NEXT_SIGNATURES
        .iter()
        .all(|&(at, sig)| u32_at(image, at) == Some(sig))
}

/// Entschluesselt eine offizielle GD-77-Firmware (`.sgl`) und erkennt, ob sie als Spender fuer
/// das klassische Image (V3.1.1) oder fuer NEXT (V4.3.6) taugt.
pub fn decrypt_official_firmware(sgl_file: &[u8]) -> Result<OfficialFirmware> {
    let contents = sgl::parse_sgl(sgl_file)?;
    for layout in [Layout::Classic, Layout::Next] {
        let plain = sgl::decrypt_payload(contents.payload, layout.key_start());
        if plain.len() < layout.image_size() || !vectors_ok(&plain) {
            continue;
        }
        if layout == Layout::Next && !next_signatures_ok(&plain) {
            continue;
        }
        return Ok(OfficialFirmware { plain, layout });
    }
    Err(Error::WrongOfficialFirmware(
        "Keine passende GD-77-Firmware (3.1.1 oder 4.3.6)",
    ))
}

/// Prueft, ob die Codec-Bereiche eines Images belegt sind.
/// Kennung der eigenen N8-Firmware N8-DMR-RTX (OpenRTX-Basis). Sie braucht keinen
/// Hersteller-Codec, weil sie den freien N8-Vocoder mitbringt.
pub const N8_DMR_RTX_MARKER: &[u8] = b"N8-DMR-RTX";

/// true, wenn das Image die eigene N8-Firmware N8-DMR-RTX ist.
pub fn is_n8_dmr_rtx(image: &[u8]) -> bool {
    image
        .windows(N8_DMR_RTX_MARKER.len())
        .any(|w| w == N8_DMR_RTX_MARKER)
}

/// true, wenn vor dem Flashen noch der Codec aus der Hersteller-Firmware eingesetzt werden muss.
pub fn needs_codec(image: &[u8]) -> bool {
    !is_n8_dmr_rtx(image) && !has_codec(image)
}

pub fn has_codec(image: &[u8]) -> bool {
    let layout = Layout::of_image(image).unwrap_or(Layout::Classic);
    layout
        .ranges()
        .iter()
        .any(|&(s, e)| image.get(s..e).is_some_and(|r| r.iter().any(|&b| b != 0)))
}

/// Kopiert die Codec-Bereiche aus der entschluesselten offiziellen Firmware ins N8-Image.
pub fn patch_codec(n8_image: &[u8], official: &OfficialFirmware) -> Result<Vec<u8>> {
    let layout = Layout::of_image(n8_image).ok_or(Error::BadImageSize(n8_image.len()))?;
    if official.layout != layout {
        return Err(Error::WrongOfficialFirmware(match layout {
            Layout::Classic => "Dieses Image braucht die GD-77-Firmware 3.1.1 als Spender",
            Layout::Next => "Dieses NEXT-Image braucht die GD-77-Firmware 4.3.6 als Spender",
        }));
    }
    if has_codec(n8_image) {
        return Err(Error::CodecAlreadyPresent);
    }
    let mut out = n8_image.to_vec();
    for &(s, e) in layout.ranges() {
        out[s..e].copy_from_slice(&official.plain[s..e]);
    }
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn patch_fills_only_codec_ranges() {
        let n8 = {
            let mut v = vec![0u8; IMAGE_SIZE];
            v[0] = 0x11; // ausserhalb der Codec-Bereiche
            v[0x5000] = 0x22;
            v
        };
        let official = OfficialFirmware {
            plain: vec![0xAB; IMAGE_SIZE],
            layout: Layout::Classic,
        };
        let out = patch_codec(&n8, &official).unwrap();
        assert_eq!(out[0], 0x11);
        assert_eq!(out[0x5000], 0x22);
        assert!(out[0x400..0x4000].iter().all(|&b| b == 0xAB));
        assert!(out[0x4C000..0x77000].iter().all(|&b| b == 0xAB));
        assert!(has_codec(&out));
        assert!(matches!(
            patch_codec(&out, &official),
            Err(Error::CodecAlreadyPresent)
        ));
    }

    #[test]
    fn next_layout_needs_next_donor() {
        let n8 = vec![0u8; IMAGE_SIZE_NEXT];
        let classic = OfficialFirmware {
            plain: vec![0xAB; IMAGE_SIZE_NEXT],
            layout: Layout::Classic,
        };
        assert!(matches!(
            patch_codec(&n8, &classic),
            Err(Error::WrongOfficialFirmware(_))
        ));
        let next = OfficialFirmware {
            plain: vec![0xCD; IMAGE_SIZE_NEXT],
            layout: Layout::Next,
        };
        let out = patch_codec(&n8, &next).unwrap();
        assert!(out[0x400..0x4400].iter().all(|&b| b == 0xCD));
        assert!(out[0x4400..0x50000].iter().all(|&b| b == 0));
        assert!(out[0x50000..].iter().all(|&b| b == 0xCD));
        assert!(has_codec(&out));
    }

    /// Prueft mit einer lokal vorhandenen Spender-Firmware (nie im Repository):
    /// `N8_DONOR_436=/pfad/GD-77_V4.3.6.sgl cargo test -- --ignored`
    #[test]
    #[ignore]
    fn real_donor_436() {
        let Ok(path) = std::env::var("N8_DONOR_436") else {
            return;
        };
        let off = decrypt_official_firmware(&std::fs::read(path).unwrap()).unwrap();
        assert_eq!(off.layout, Layout::Next);
        assert!(next_signatures_ok(&off.plain));
    }

    #[test]
    fn n8_dmr_rtx_needs_no_codec() {
        let mut img = vec![0u8; 300 * 1024];
        assert!(needs_codec(&img));
        img[1234..1244].copy_from_slice(b"N8-DMR-RTX");
        assert!(is_n8_dmr_rtx(&img));
        assert!(!needs_codec(&img));
    }
}
