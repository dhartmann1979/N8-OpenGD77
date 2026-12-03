//! SGL-Container des Hersteller-Bootloaders (GD-77-Familie).
//!
//! Das Verfahren stammt aus `bin2sgl.c` (Kai Ludwig DG4KLU) bzw.
//! `codec_dat_files_creator.c` (Roger Clark VK3KYY, Daniel F1RMB), BSD-Lizenz.

use crate::{model::Radio, Error, Result};

/// Schluesseltabelle (identisch fuer Ver- und Entschluesselung).
static TABLE: &[u8; 0x8000] = include_bytes!("data/sgl_table.bin");
const TABLE_WRAP: usize = 0x7fff;

#[inline]
fn encrypt_byte(b: u8, key: u8) -> u8 {
    let d = b ^ key;
    !d.rotate_right(3)
}

#[inline]
fn decrypt_byte(c: u8, key: u8) -> u8 {
    (!c).rotate_left(3) ^ key
}

/// Verschluesselt ein Roh-Image fuer den Bootloader. Ohne SGL-Header (der wird nur fuer Dateien gebraucht).
pub fn encrypt_payload(radio: Radio, image: &[u8]) -> Vec<u8> {
    let ids = radio.ids();
    let mut shift = ids.sgl_shift;
    let mut out = Vec::with_capacity(ids.sgl_length);
    for i in 0..ids.sgl_length {
        // Hinter dem Image wird mit 0xFF aufgefuellt (wie bin2sgl).
        let b = image.get(i).copied().unwrap_or(0xFF);
        out.push(encrypt_byte(b, TABLE[shift]));
        shift += 1;
        if shift >= TABLE_WRAP {
            shift = 0;
        }
    }
    out
}

/// Erzeugt eine vollstaendige `.sgl`-Datei (Header + verschluesselte Nutzdaten).
pub fn build_sgl_file(radio: Radio, image: &[u8]) -> Vec<u8> {
    let mut out = radio.ids().sgl_header.to_vec();
    out.extend(encrypt_payload(radio, image));
    out
}

/// Inhalt eines eingelesenen SGL-Containers.
pub struct SglContents<'a> {
    /// Verschluesselte Nutzdaten.
    pub payload: &'a [u8],
    /// Schluessel, den der Bootloader bei der Kennungsabfrage erwartet.
    pub encode_key: [u8; 4],
}

/// Liest Header eines SGL-Containers und liefert die verschluesselten Nutzdaten.
pub fn parse_sgl(file: &[u8]) -> Result<SglContents<'_>> {
    if file.len() < 0x10 || &file[0..4] != b"SGL!" {
        return Err(Error::NotSgl);
    }
    let tag = b"SGL!";
    let b: Vec<u8> = (0..4).map(|i| file[0x0C + i] ^ tag[i]).collect();
    let offset = b[0] as usize + 256 * b[1] as usize;
    let xor = [b[2], b[3]];
    let start = offset + 6;
    let hdr = file
        .get(start..start + 512)
        .ok_or(Error::BadSgl("Header abgeschnitten"))?;
    let hdr: Vec<u8> = hdr
        .iter()
        .enumerate()
        .map(|(i, v)| v ^ xor[i % 2])
        .collect();
    let length = u32::from_le_bytes([hdr[0], hdr[1], hdr[2], hdr[3]]) as usize;
    if length == 0 || length > file.len() {
        return Err(Error::BadSgl("Laengenangabe ungueltig"));
    }
    let encode_key = [hdr[0x5D], hdr[0x5E], hdr[0x5F], hdr[0x60]];
    Ok(SglContents {
        payload: &file[file.len() - length..],
        encode_key,
    })
}

/// Entschluesselt Nutzdaten mit gegebenem Startversatz in der Schluesseltabelle.
pub fn decrypt_payload(payload: &[u8], start_shift: usize) -> Vec<u8> {
    let mut shift = start_shift;
    payload
        .iter()
        .map(|&c| {
            let b = decrypt_byte(c, TABLE[shift]);
            shift += 1;
            if shift >= TABLE_WRAP {
                shift = 0;
            }
            b
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn byte_roundtrip() {
        for b in 0..=255u8 {
            for key in [0u8, 0x5a, 0xff, 0x13] {
                assert_eq!(decrypt_byte(encrypt_byte(b, key), key), b);
            }
        }
    }

    #[test]
    fn sgl_file_roundtrip() {
        for radio in Radio::ALL {
            let image: Vec<u8> = (0..0x1000u32).map(|i| (i * 7 + 3) as u8).collect();
            let file = build_sgl_file(radio, &image);
            let sgl = parse_sgl(&file).expect("eigener Header muss lesbar sein");
            assert_eq!(sgl.payload.len(), radio.ids().sgl_length);
            assert_eq!(sgl.encode_key, radio.ids().encode_key, "{radio:?}");
            let plain = decrypt_payload(sgl.payload, radio.ids().sgl_shift);
            assert_eq!(&plain[..image.len()], &image[..]);
            assert!(plain[image.len()..].iter().all(|&b| b == 0xFF));
        }
    }
}
