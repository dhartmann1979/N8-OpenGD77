//! DMR-ID-Datenbank im SPI-Flash der OpenGD77-Firmware (ab 0x30000).
//!
//! Aufbau (siehe `dmrIDCacheInit` in der Firmware): 12 Byte Kopf `"ID-"`, Byte 3 = 0x4A + Satzlaenge,
//! Bytes 8..12 = Anzahl Saetze (little endian). Danach aufsteigend sortierte Saetze: 4 Byte ID als
//! BCD (little endian), dann der Text (Rufzeichen und Name), nicht nullterminiert.

use serde::{Deserialize, Serialize};

/// Startadresse im Flash.
pub const FLASH_ADDR: u32 = 0x30000;
/// Platz bis zum Beginn des Codeplugs im Flash.
pub const MAX_BYTES: usize = 0x70000 - 0x30000;
const HEADER: usize = 12;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct DmrId {
    pub id: u32,
    pub callsign: String,
    pub name: String,
}

fn bcd(mut v: u32) -> u32 {
    let mut out = 0u32;
    let mut shift = 0;
    while v > 0 && shift < 32 {
        out |= (v % 10) << shift;
        v /= 10;
        shift += 4;
    }
    out
}

/// Text eines Satzes: Rufzeichen, bei Platz auch der Vorname.
fn text(e: &DmrId, len: usize) -> Vec<u8> {
    let first = e.name.split_whitespace().next().unwrap_or("");
    let s = if first.is_empty() {
        e.callsign.clone()
    } else {
        format!("{} {}", e.callsign, first)
    };
    let mut out: Vec<u8> = s
        .chars()
        .map(|c| {
            if c.is_ascii() && !c.is_ascii_control() {
                c as u8
            } else {
                b'?'
            }
        })
        .take(len)
        .collect();
    out.resize(len, 0);
    out
}

/// Wie viele Saetze passen bei dieser Textlaenge in den Flash?
pub fn capacity(text_len: usize) -> usize {
    (MAX_BYTES - HEADER) / (4 + text_len)
}

/// Baut das Flash-Abbild. `text_len` 6..=16 Zeichen (8 = nur Rufzeichen, 16 = mit Vorname).
/// Doppelte IDs werden entfernt; passen nicht alle hinein, werden die Saetze mit den
/// bevorzugten Praefixen (z. B. `262`, `263` fuer Deutschland) zuerst genommen.
pub fn build(entries: &[DmrId], text_len: usize, prefer: &[&str]) -> (Vec<u8>, usize) {
    let text_len = text_len.clamp(6, 16);
    let cap = capacity(text_len);

    let mut list: Vec<&DmrId> = entries
        .iter()
        .filter(|e| e.id > 0 && e.id <= 16_777_215 && !e.callsign.trim().is_empty())
        .collect();
    list.sort_by_key(|e| e.id);
    list.dedup_by_key(|e| e.id);

    if list.len() > cap {
        let preferred = |e: &&DmrId| {
            let s = e.id.to_string();
            prefer.iter().any(|p| s.starts_with(p))
        };
        let mut chosen: Vec<&DmrId> = list.iter().copied().filter(preferred).take(cap).collect();
        let rest = cap - chosen.len();
        chosen.extend(list.iter().copied().filter(|e| !preferred(e)).take(rest));
        chosen.sort_by_key(|e| e.id);
        list = chosen;
    }

    let rec = 4 + text_len;
    let mut out = Vec::with_capacity(HEADER + list.len() * rec);
    out.extend_from_slice(b"ID-");
    out.push(0x4A + rec as u8);
    out.extend_from_slice(b"001\0");
    out.extend_from_slice(&(list.len() as u32).to_le_bytes());
    for e in &list {
        out.extend_from_slice(&bcd(e.id).to_le_bytes());
        out.extend_from_slice(&text(e, text_len));
    }
    (out, list.len())
}

/// Liest eine CSV-Datei im Format von radioid.net bzw. FreeRadioID
/// (`RADIO_ID,CALLSIGN,FIRST_NAME,...`). Die Kopfzeile wird erkannt und uebersprungen.
pub fn parse_csv(data: &str) -> Vec<DmrId> {
    let mut out = Vec::new();
    for line in data.lines() {
        let cols = split_csv(line);
        let Some(id) = cols.first().and_then(|s| s.trim().parse::<u32>().ok()) else {
            continue;
        };
        let callsign = cols
            .get(1)
            .map(|s| s.trim().to_uppercase())
            .unwrap_or_default();
        let name = cols
            .get(2)
            .map(|s| s.trim().to_string())
            .unwrap_or_default();
        out.push(DmrId { id, callsign, name });
    }
    out
}

fn split_csv(line: &str) -> Vec<String> {
    let mut cols = Vec::new();
    let mut cur = String::new();
    let mut quoted = false;
    let mut chars = line.chars().peekable();
    while let Some(c) = chars.next() {
        match c {
            '"' if quoted && chars.peek() == Some(&'"') => {
                cur.push('"');
                chars.next();
            }
            '"' => quoted = !quoted,
            ',' if !quoted => cols.push(std::mem::take(&mut cur)),
            _ => cur.push(c),
        }
    }
    cols.push(cur);
    cols
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn builds_sorted_bcd_records() {
        let ids = parse_csv(
            "RADIO_ID,CALLSIGN,FIRST_NAME,LAST_NAME,CITY\n\
             2621234,dl1abc,Daniel,X,Y\n\
             1234567,\"N0CALL\",\"Joe, Jr\",Z,W\n\
             2621234,DUP,,,\n",
        );
        assert_eq!(ids.len(), 3);
        let (img, n) = build(&ids, 8, &[]);
        assert_eq!(n, 2);
        assert_eq!(&img[0..3], b"ID-");
        assert_eq!(img[3], 0x4A + 12);
        assert_eq!(u32::from_le_bytes(img[8..12].try_into().unwrap()), 2);
        assert_eq!(&img[12..16], &0x0123_4567u32.to_le_bytes());
        assert_eq!(&img[16..24], b"N0CALL J");
        assert_eq!(&img[24..28], &0x0262_1234u32.to_le_bytes());
        assert_eq!(&img[28..36], b"DL1ABC D");
    }

    #[test]
    fn prefers_prefix_when_full() {
        let cap = capacity(16);
        let ids: Vec<DmrId> = (0..cap as u32 + 100)
            .map(|i| DmrId {
                id: 1_000_000 + i,
                callsign: "X".into(),
                name: String::new(),
            })
            .chain(std::iter::once(DmrId {
                id: 2_620_001,
                callsign: "DL".into(),
                name: String::new(),
            }))
            .collect();
        let (img, n) = build(&ids, 16, &["262"]);
        assert_eq!(n, cap);
        assert!(img.len() <= MAX_BYTES);
        let last = &img[img.len() - 20..img.len() - 16];
        assert_eq!(last, &0x0262_0001u32.to_le_bytes());
    }
}
