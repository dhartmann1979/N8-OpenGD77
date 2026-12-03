//! AMBE-Codec aus der offiziellen GD-77-Firmware 3.1.1 in ein N8-Image einsetzen.
//!
//! Der Codec wird **nie** mit dem Projekt verteilt. Der Nutzer laedt die offizielle
//! Firmware selbst beim Hersteller und der CPS setzt die Bereiche lokal ein.

use crate::{sgl, Error, Result};

/// Codec-Bereiche als Image-Offsets (Image-Basis = Flash 0x4000).
pub const CODEC_RANGES: [(usize, usize); 2] = [(0x0400, 0x4000), (0x4C000, 0x77000)];
/// Groesse eines N8-OpenGD77-Images.
pub const IMAGE_SIZE: usize = 0x77000;

/// Entschluesselt die offizielle GD-77-Firmware 3.1.1 (`.sgl`) und prueft sie auf Plausibilitaet.
pub fn decrypt_official_firmware(sgl_file: &[u8]) -> Result<Vec<u8>> {
    let contents = sgl::parse_sgl(sgl_file)?;
    // Die Schluesseltabelle beginnt bei Firmware 3.1.1 an Position 0.
    let image = sgl::decrypt_payload(contents.payload, 0);
    if image.len() < IMAGE_SIZE {
        return Err(Error::WrongOfficialFirmware("Datei zu klein"));
    }
    // Plausibilitaet: Vektortabelle mit Stack-Pointer im SRAM und Reset-Vektor im Flash (Thumb).
    let sp = u32::from_le_bytes(image[0..4].try_into().unwrap());
    let reset = u32::from_le_bytes(image[4..8].try_into().unwrap());
    let sp_ok = (0x1FFF_0000..=0x2001_0000).contains(&sp);
    let reset_ok = (0x4000..0x8_0000).contains(&reset) && reset & 1 == 1;
    if !sp_ok || !reset_ok {
        return Err(Error::WrongOfficialFirmware(
            "Entschluesselung ergibt keine gueltige Vektortabelle",
        ));
    }
    Ok(image)
}

/// Prueft, ob die Codec-Bereiche eines Images leer sind.
pub fn has_codec(image: &[u8]) -> bool {
    CODEC_RANGES
        .iter()
        .any(|&(s, e)| image.get(s..e).is_some_and(|r| r.iter().any(|&b| b != 0)))
}

/// Kopiert die Codec-Bereiche aus der entschluesselten offiziellen Firmware ins N8-Image.
pub fn patch_codec(n8_image: &[u8], official_plain: &[u8]) -> Result<Vec<u8>> {
    if n8_image.len() != IMAGE_SIZE {
        return Err(Error::BadImageSize(n8_image.len()));
    }
    if has_codec(n8_image) {
        return Err(Error::CodecAlreadyPresent);
    }
    let mut out = n8_image.to_vec();
    for (s, e) in CODEC_RANGES {
        out[s..e].copy_from_slice(&official_plain[s..e]);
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
        let official = vec![0xAB; IMAGE_SIZE];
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
}
