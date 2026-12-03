//! Inhalt des Codeplugs: Kanaele, Zonen, Kontakte, RX-Gruppen, Rufzeichen und DMR-ID.
//!
//! Die Layouts entsprechen `firmware/opengd77/source/functions/codeplug.c`. Beim Zurueckschreiben
//! werden nur die bekannten Felder geaendert, alle anderen Bytes der Vorlage bleiben erhalten.

use serde::{Deserialize, Serialize};

use crate::codeplug::{CODEPLUG_SIZE, FLASH_OFFSET};
use crate::freifunk;

pub const CHANNELS_MAX: usize = 1024;
pub const CHANNEL_SIZE: usize = 56;
pub const CHANNELS_PER_BANK: usize = 128;
pub const ZONES_MAX: usize = 68;
pub const ZONE_CHANNELS: usize = 80;
pub const CONTACTS_MAX: usize = 1024;
pub const RX_GROUPS_MAX: usize = 76;
pub const RX_GROUP_CONTACTS: usize = 32;

const ADDR_SETTINGS: usize = 0xE0;
const ADDR_CHANNEL_HEADER_EEPROM: usize = 0x3780;
const ADDR_CHANNEL_EEPROM: usize = 0x3790;
const ADDR_CHANNEL_HEADER_FLASH: usize = 0x7B1B0 - FLASH_OFFSET as usize;
const BANK_STRIDE: usize = CHANNELS_PER_BANK * CHANNEL_SIZE + 16;
const ADDR_ZONE_INUSE: usize = 0x8010;
const ZONE_INUSE_SIZE: usize = 32;
const ADDR_ZONE_LIST: usize = 0x8030;
const ZONE_SIZE: usize = 16 + 2 * ZONE_CHANNELS;
const ZONE_SIZE_LEGACY: usize = 16 + 2 * 16;
const ADDR_CONTACTS: usize = 0x87620 - FLASH_OFFSET as usize;
const CONTACT_SIZE: usize = 24;
const ADDR_RX_GROUP_LEN: usize = 0x8D620 - FLASH_OFFSET as usize;
const ADDR_RX_GROUP: usize = 0x8D6A0 - FLASH_OFFSET as usize;
const RX_GROUP_SIZE: usize = 80;

/// Betriebsart eines Kanals.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "lowercase")]
pub enum Mode {
    #[default]
    Fm,
    Dmr,
}

/// Leistungsstufen der Firmware (Index + 1 wird im Kanal gespeichert, 0 = Grundeinstellung).
pub const POWER_LEVELS: [&str; 10] = [
    "50 mW", "250 mW", "500 mW", "750 mW", "1 W", "2 W", "3 W", "4 W", "5 W", "5 W+",
];
/// Leistung je Stufe in Milliwatt (Stufe 0 = Grundeinstellung des Geraets, unbekannt).
pub const POWER_MW: [u32; 11] = [0, 50, 250, 500, 750, 1000, 2000, 3000, 4000, 5000, 5000];

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize, Default)]
pub struct Channel {
    /// Kanalnummer 1..=1024
    pub number: u16,
    pub name: String,
    /// Empfangsfrequenz in Hz
    pub rx_hz: u32,
    /// Sendefrequenz in Hz
    pub tx_hz: u32,
    pub mode: Mode,
    /// 0 = Grundeinstellung des Geraets, 1..=10 = 50 mW .. 5 W+
    pub power: u8,
    /// 25 kHz (breit) statt 12,5 kHz
    pub wide: bool,
    pub rx_only: bool,
    /// CTCSS/DCS: "" = aus, "88.5", "D023N", "D023I"
    pub rx_tone: String,
    pub tx_tone: String,
    pub color_code: u8,
    /// Zeitschlitz 1 oder 2
    pub timeslot: u8,
    /// Kontaktnummer (0 = keiner)
    pub contact: u16,
    /// RX-Gruppe (0 = keine)
    pub rx_group: u8,
    /// Sendezeitbegrenzung in Sekunden (0 = aus, Schritte zu 15 s)
    pub tot: u16,
    /// Rauschsperre 0..=21 (0 = Grundeinstellung)
    pub squelch: u8,
    /// Beim Suchlauf in allen Kanaelen ueberspringen
    pub skip_all: bool,
    /// Beim Suchlauf in der Zone ueberspringen
    pub skip_zone: bool,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize, Default)]
pub struct Zone {
    pub name: String,
    pub channels: Vec<u16>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "lowercase")]
pub enum CallType {
    #[default]
    Group,
    Private,
    All,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize, Default)]
pub struct Contact {
    /// Kontaktnummer 1..=1024
    pub number: u16,
    pub name: String,
    pub id: u32,
    pub call_type: CallType,
    /// Zeitschlitz erzwingen: 0 = nein, 1 oder 2
    pub timeslot: u8,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize, Default)]
pub struct RxGroup {
    /// Gruppennummer 1..=76
    pub number: u8,
    pub name: String,
    pub contacts: Vec<u16>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize, Default)]
pub struct Codeplug {
    pub callsign: String,
    pub dmr_id: u32,
    pub channels: Vec<Channel>,
    pub zones: Vec<Zone>,
    pub contacts: Vec<Contact>,
    pub rx_groups: Vec<RxGroup>,
}

// ---------------------------------------------------------------- Hilfsfunktionen

/// Hoechste Frequenz, die 8 BCD-Stellen in 10-Hz-Schritten fassen.
const FREQ_MAX_HZ: u32 = 999_999_990;

fn bcd_to_u32(mut v: u32) -> Option<u32> {
    let mut out = 0u32;
    let mut mul = 1u32;
    for _ in 0..8 {
        let d = v & 0xF;
        if d > 9 {
            return None;
        }
        out += d * mul;
        mul = mul.saturating_mul(10);
        v >>= 4;
    }
    Some(out)
}

fn u32_to_bcd(mut v: u32) -> u32 {
    let mut out = 0u32;
    let mut shift = 0;
    while v > 0 && shift < 32 {
        out |= (v % 10) << shift;
        v /= 10;
        shift += 4;
    }
    out
}

fn read_name(b: &[u8]) -> String {
    b.iter()
        .take_while(|&&c| c != 0xFF && c != 0)
        .map(|&c| if c.is_ascii() { c as char } else { '?' })
        .collect::<String>()
        .trim_end()
        .to_string()
}

fn write_name(dst: &mut [u8], name: &str) {
    dst.fill(0xFF);
    for (d, c) in dst.iter_mut().zip(
        name.chars()
            .filter(|c| c.is_ascii() && !c.is_ascii_control()),
    ) {
        *d = c as u8;
    }
}

fn le16(b: &[u8], o: usize) -> u16 {
    u16::from_le_bytes([b[o], b[o + 1]])
}

fn le32(b: &[u8], o: usize) -> u32 {
    u32::from_le_bytes([b[o], b[o + 1], b[o + 2], b[o + 3]])
}

/// Codeplug-Tonwert (BCD bzw. oktal mit DCS-Flags) in Text umwandeln.
pub fn tone_to_string(raw: u16) -> String {
    if raw == 0xFFFF || raw == 0 {
        return String::new();
    }
    if raw & 0xC000 == 0 {
        match bcd_to_u32(raw as u32) {
            Some(t) => format!("{}.{}", t / 10, t % 10),
            None => String::new(),
        }
    } else {
        let code = raw & 0x0FFF;
        let digits = format!("{:03x}", code);
        let inv = if raw & 0x4000 != 0 { 'I' } else { 'N' };
        format!("D{digits}{inv}")
    }
}

/// Text in einen Codeplug-Tonwert umwandeln. Unbekanntes ergibt "aus".
pub fn tone_from_string(s: &str) -> u16 {
    let s = s.trim().to_ascii_uppercase();
    if s.is_empty() {
        return 0xFFFF;
    }
    if let Some(rest) = s.strip_prefix('D') {
        let (digits, inv) = match rest.strip_suffix('I') {
            Some(d) => (d, true),
            None => (rest.strip_suffix('N').unwrap_or(rest), false),
        };
        if digits.len() == 3 && digits.chars().all(|c| ('0'..='7').contains(&c)) {
            let code = u16::from_str_radix(digits, 16).unwrap_or(0);
            return 0x8000 | if inv { 0x4000 } else { 0 } | code;
        }
        return 0xFFFF;
    }
    match s.parse::<f32>() {
        Ok(f) if (60.0..=260.0).contains(&f) => u32_to_bcd((f * 10.0).round() as u32) as u16,
        _ => 0xFFFF,
    }
}

// ---------------------------------------------------------------- Kanaele

fn channel_offset(index: usize) -> usize {
    if index < CHANNELS_PER_BANK {
        ADDR_CHANNEL_EEPROM + index * CHANNEL_SIZE
    } else {
        let i = index - CHANNELS_PER_BANK;
        ADDR_CHANNEL_HEADER_FLASH
            + (i / CHANNELS_PER_BANK) * BANK_STRIDE
            + 16
            + (i % CHANNELS_PER_BANK) * CHANNEL_SIZE
    }
}

fn bank_header_offset(bank: usize) -> usize {
    if bank == 0 {
        ADDR_CHANNEL_HEADER_EEPROM
    } else {
        ADDR_CHANNEL_HEADER_FLASH + (bank - 1) * BANK_STRIDE
    }
}

fn channel_in_use(cp: &[u8], index: usize) -> bool {
    let bank = index / CHANNELS_PER_BANK;
    let bit = index % CHANNELS_PER_BANK;
    cp[bank_header_offset(bank) + bit / 8] & (1 << (bit % 8)) != 0
}

fn parse_channel(b: &[u8], number: u16) -> Channel {
    let flag2 = b[49];
    let flag4 = b[51];
    Channel {
        number,
        name: read_name(&b[0..16]),
        rx_hz: bcd_to_u32(le32(b, 16)).unwrap_or(0).saturating_mul(10),
        tx_hz: bcd_to_u32(le32(b, 20)).unwrap_or(0).saturating_mul(10),
        mode: if b[24] == 0 { Mode::Fm } else { Mode::Dmr },
        power: if b[25] > 10 { 0 } else { b[25] },
        wide: flag4 & 0x02 != 0,
        rx_only: flag4 & 0x04 != 0,
        rx_tone: tone_to_string(le16(b, 32)),
        tx_tone: tone_to_string(le16(b, 34)),
        color_code: b[42].min(15),
        timeslot: if flag2 & 0x40 != 0 { 2 } else { 1 },
        contact: le16(b, 46),
        rx_group: b[43],
        tot: b[27] as u16 * 15,
        squelch: if b[55] > 21 { 0 } else { b[55] },
        skip_all: flag4 & 0x10 != 0,
        skip_zone: flag4 & 0x20 != 0,
    }
}

/// Vorlage fuer neue Kanaele (Werte wie im Original-CPS).
fn channel_template() -> [u8; CHANNEL_SIZE] {
    let mut b = [0u8; CHANNEL_SIZE];
    b[0..16].fill(0xFF);
    b[30] = 80; // RSSI-Schwelle
    b[32..36].fill(0xFF); // keine Toene
    b[42] = 1;
    b[44] = 1;
    b
}

fn write_channel(b: &mut [u8], c: &Channel) {
    write_name(&mut b[0..16], &c.name);
    b[16..20].copy_from_slice(&u32_to_bcd(c.rx_hz / 10).to_le_bytes());
    b[20..24].copy_from_slice(&u32_to_bcd(c.tx_hz / 10).to_le_bytes());
    b[24] = u8::from(c.mode == Mode::Dmr);
    b[25] = c.power.min(10);
    b[27] = (c.tot / 15).min(33) as u8;
    b[32..34].copy_from_slice(&tone_from_string(&c.rx_tone).to_le_bytes());
    b[34..36].copy_from_slice(&tone_from_string(&c.tx_tone).to_le_bytes());
    b[42] = c.color_code.min(15);
    b[44] = c.color_code.min(15);
    b[43] = c.rx_group.min(RX_GROUPS_MAX as u8);
    b[46..48].copy_from_slice(&c.contact.to_le_bytes());
    if c.timeslot == 2 {
        b[49] |= 0x40;
    } else {
        b[49] &= !0x40;
    }
    let mut f4 = b[51] & !(0x02 | 0x04 | 0x10 | 0x20);
    if c.wide {
        f4 |= 0x02;
    }
    if c.rx_only {
        f4 |= 0x04;
    }
    if c.skip_all {
        f4 |= 0x10;
    }
    if c.skip_zone {
        f4 |= 0x20;
    }
    b[51] = f4;
    b[55] = c.squelch.min(21);
}

// ---------------------------------------------------------------- Lesen

impl Codeplug {
    /// Liest den Inhalt aus einem 128-KiB-Codeplug (`.g77`).
    pub fn parse(cp: &[u8]) -> Option<Codeplug> {
        if cp.len() != CODEPLUG_SIZE {
            return None;
        }
        let (callsign, dmr_id) = crate::codeplug::identity(cp)?;

        let mut channels = Vec::new();
        for i in 0..CHANNELS_MAX {
            if channel_in_use(cp, i) {
                let o = channel_offset(i);
                channels.push(parse_channel(&cp[o..o + CHANNEL_SIZE], i as u16 + 1));
            }
        }

        // 80 Kanaele je Zone (OpenGD77) oder 16 (Original): Byte 0x806F ist beim alten Format 0xFF
        let zone_size = if cp[0x806F] <= 0x04 {
            ZONE_SIZE
        } else {
            ZONE_SIZE_LEGACY
        };
        let zone_max = (0xB000 - ADDR_ZONE_LIST) / zone_size;
        let mut zones = Vec::new();
        for i in 0..zone_max.min(ZONE_INUSE_SIZE * 8) {
            if cp[ADDR_ZONE_INUSE + i / 8] & (1 << (i % 8)) == 0 {
                continue;
            }
            let o = ADDR_ZONE_LIST + i * zone_size;
            let z = &cp[o..o + zone_size];
            let channels = (0..(zone_size - 16) / 2)
                .map(|k| le16(z, 16 + 2 * k))
                .take_while(|&n| n != 0)
                .filter(|&n| n as usize <= CHANNELS_MAX)
                .collect();
            zones.push(Zone {
                name: read_name(&z[0..16]),
                channels,
            });
        }

        let mut contacts = Vec::new();
        for i in 0..CONTACTS_MAX {
            let o = ADDR_CONTACTS + i * CONTACT_SIZE;
            let b = &cp[o..o + CONTACT_SIZE];
            if b[0] == 0xFF {
                continue;
            }
            let reserve1 = b[23];
            contacts.push(Contact {
                number: i as u16 + 1,
                name: read_name(&b[0..16]),
                id: bcd_to_u32(u32::from_be_bytes([b[16], b[17], b[18], b[19]])).unwrap_or(0),
                call_type: match b[20] {
                    1 => CallType::Private,
                    2 => CallType::All,
                    _ => CallType::Group,
                },
                timeslot: if reserve1 & 0x01 == 0 {
                    ((reserve1 >> 1) & 1) + 1
                } else {
                    0
                },
            });
        }

        let mut rx_groups = Vec::new();
        for i in 0..RX_GROUPS_MAX {
            if cp[ADDR_RX_GROUP_LEN + i] == 0 || cp[ADDR_RX_GROUP_LEN + i] == 0xFF {
                continue;
            }
            let o = ADDR_RX_GROUP + i * RX_GROUP_SIZE;
            let b = &cp[o..o + RX_GROUP_SIZE];
            rx_groups.push(RxGroup {
                number: i as u8 + 1,
                name: read_name(&b[0..16]),
                contacts: (0..RX_GROUP_CONTACTS)
                    .map(|k| le16(b, 16 + 2 * k))
                    .take_while(|&n| n != 0)
                    .filter(|&n| n as usize <= CONTACTS_MAX)
                    .collect(),
            });
        }

        Some(Codeplug {
            callsign,
            dmr_id,
            channels,
            zones,
            contacts,
            rx_groups,
        })
    }

    /// Prueft den Inhalt und liefert alle Fehler als Text (leer = in Ordnung).
    pub fn validate(&self) -> Vec<String> {
        let mut errors = Vec::new();
        let mut seen = std::collections::HashSet::new();
        for c in &self.channels {
            if c.number == 0 || c.number as usize > CHANNELS_MAX || !seen.insert(c.number) {
                errors.push(format!(
                    "Kanalnummer {} ist ungueltig oder doppelt",
                    c.number
                ));
            }
            // 8 BCD-Stellen in 10-Hz-Schritten: hoechstens 999,9999 MHz.
            if c.rx_hz == 0 || c.rx_hz > FREQ_MAX_HZ {
                errors.push(format!(
                    "Kanal {}: Empfangsfrequenz fehlt oder ist zu gross",
                    c.name
                ));
            }
            if !c.rx_only && (c.tx_hz == 0 || c.tx_hz > FREQ_MAX_HZ) {
                errors.push(format!(
                    "Kanal {}: Sendefrequenz fehlt oder ist zu gross",
                    c.name
                ));
            }
            if c.contact != 0 && !self.contacts.iter().any(|k| k.number == c.contact) {
                errors.push(format!(
                    "Kanal {}: Kontakt {} gibt es nicht",
                    c.name, c.contact
                ));
            }
            if c.rx_group != 0 && !self.rx_groups.iter().any(|g| g.number == c.rx_group) {
                errors.push(format!(
                    "Kanal {}: RX-Gruppe {} gibt es nicht",
                    c.name, c.rx_group
                ));
            }
        }
        if self.zones.len() > ZONES_MAX {
            errors.push(format!("Hoechstens {ZONES_MAX} Zonen moeglich"));
        }
        for z in &self.zones {
            if z.channels.len() > ZONE_CHANNELS {
                errors.push(format!(
                    "Zone {}: hoechstens {ZONE_CHANNELS} Kanaele",
                    z.name
                ));
            }
            for &n in &z.channels {
                if !self.channels.iter().any(|c| c.number == n) {
                    errors.push(format!("Zone {}: Kanal {n} gibt es nicht", z.name));
                }
            }
        }
        let mut seen = std::collections::HashSet::new();
        for c in &self.contacts {
            if c.number == 0 || c.number as usize > CONTACTS_MAX || !seen.insert(c.number) {
                errors.push(format!(
                    "Kontaktnummer {} ist ungueltig oder doppelt",
                    c.number
                ));
            }
            if c.id > 16_777_215 {
                errors.push(format!("Kontakt {}: ID {} ist zu gross", c.name, c.id));
            }
        }
        let mut seen = std::collections::HashSet::new();
        for g in &self.rx_groups {
            if g.number == 0 || g.number as usize > RX_GROUPS_MAX || !seen.insert(g.number) {
                errors.push(format!("RX-Gruppe {} ist ungueltig oder doppelt", g.number));
            }
            if g.contacts.len() > RX_GROUP_CONTACTS {
                errors.push(format!(
                    "RX-Gruppe {}: hoechstens {RX_GROUP_CONTACTS} Kontakte",
                    g.name
                ));
            }
            for &n in &g.contacts {
                if !self.contacts.iter().any(|k| k.number == n) {
                    errors.push(format!("RX-Gruppe {}: Kontakt {n} gibt es nicht", g.name));
                }
            }
        }
        if self.dmr_id > 16_777_215 {
            errors.push("DMR-ID ist zu gross".into());
        }
        errors
    }

    /// Schreibt den Inhalt in einen vorhandenen Codeplug. Kanaele werden dabei immer nach den
    /// Freifunk-Regeln begrenzt ([`freifunk::enforce`]); im Freifunk-Modus zusaetzlich alle
    /// anderen Kanaele auf "nur Empfang" gesetzt.
    pub fn apply(&self, cp: &mut [u8], freifunk_mode: bool) -> Result<(), String> {
        if cp.len() != CODEPLUG_SIZE {
            return Err("Codeplug hat die falsche Groesse".into());
        }
        let errors = self.validate();
        if !errors.is_empty() {
            return Err(errors.join("\n"));
        }

        // Rufzeichen und DMR-ID
        write_name(&mut cp[ADDR_SETTINGS..ADDR_SETTINGS + 8], &self.callsign);
        cp[ADDR_SETTINGS + 8..ADDR_SETTINGS + 12]
            .copy_from_slice(&u32_to_bcd(self.dmr_id).to_be_bytes());

        // Freifunk-Modus fuer die N8-Firmware markieren (sperrt dort auch den VFO)
        let m = freifunk::MARKER_ADDR;
        if freifunk_mode {
            cp[m..m + 2].copy_from_slice(&freifunk::MARKER);
        } else {
            cp[m..m + 2].fill(0xFF);
        }

        // Kanaele: Belegungsbits loeschen, dann neu setzen
        for bank in 0..CHANNELS_MAX / CHANNELS_PER_BANK {
            let h = bank_header_offset(bank);
            cp[h..h + 16].fill(0);
        }
        for ch in &self.channels {
            let ch = freifunk::enforce(ch, freifunk_mode);
            let i = ch.number as usize - 1;
            let o = channel_offset(i);
            if !channel_in_use_template(&cp[o..o + CHANNEL_SIZE]) {
                cp[o..o + CHANNEL_SIZE].copy_from_slice(&channel_template());
            }
            write_channel(&mut cp[o..o + CHANNEL_SIZE], &ch);
            let bank = i / CHANNELS_PER_BANK;
            let bit = i % CHANNELS_PER_BANK;
            cp[bank_header_offset(bank) + bit / 8] |= 1 << (bit % 8);
        }

        // Zonen immer im 80-Kanal-Format, lueckenlos
        cp[ADDR_ZONE_INUSE..ADDR_ZONE_INUSE + ZONE_INUSE_SIZE].fill(0);
        cp[ADDR_ZONE_LIST..0xB000].fill(0xFF);
        for (i, z) in self.zones.iter().enumerate() {
            let o = ADDR_ZONE_LIST + i * ZONE_SIZE;
            write_name(&mut cp[o..o + 16], &z.name);
            for k in 0..ZONE_CHANNELS {
                let n = z.channels.get(k).copied().unwrap_or(0);
                cp[o + 16 + 2 * k..o + 18 + 2 * k].copy_from_slice(&n.to_le_bytes());
            }
            cp[ADDR_ZONE_INUSE + i / 8] |= 1 << (i % 8);
        }
        if self.zones.is_empty() {
            // Kennung fuer das 80-Kanal-Format (siehe codeplugInitChannelsPerZone); bei
            // vorhandenen Zonen ist das Byte Teil der ersten Zone und automatisch <= 0x04.
            cp[0x806F] = 0x00;
        }

        // Kontakte
        cp[ADDR_CONTACTS..ADDR_CONTACTS + CONTACTS_MAX * CONTACT_SIZE].fill(0xFF);
        for c in &self.contacts {
            let o = ADDR_CONTACTS + (c.number as usize - 1) * CONTACT_SIZE;
            let b = &mut cp[o..o + CONTACT_SIZE];
            write_name(&mut b[0..16], &c.name);
            b[16..20].copy_from_slice(&u32_to_bcd(c.id).to_be_bytes());
            b[20] = match c.call_type {
                CallType::Group => 0,
                CallType::Private => 1,
                CallType::All => 2,
            };
            b[21] = 0;
            b[22] = 0;
            b[23] = match c.timeslot {
                1 => 0x00,
                2 => 0x02,
                _ => 0x01,
            } | 0xFC;
        }

        // RX-Gruppen
        cp[ADDR_RX_GROUP_LEN..ADDR_RX_GROUP_LEN + RX_GROUPS_MAX].fill(0);
        cp[ADDR_RX_GROUP..ADDR_RX_GROUP + RX_GROUPS_MAX * RX_GROUP_SIZE].fill(0xFF);
        for g in &self.rx_groups {
            let i = g.number as usize - 1;
            let o = ADDR_RX_GROUP + i * RX_GROUP_SIZE;
            write_name(&mut cp[o..o + 16], &g.name);
            for k in 0..RX_GROUP_CONTACTS {
                let n = g.contacts.get(k).copied().unwrap_or(0);
                cp[o + 16 + 2 * k..o + 18 + 2 * k].copy_from_slice(&n.to_le_bytes());
            }
            cp[ADDR_RX_GROUP_LEN + i] = g.contacts.len() as u8 + 1;
        }
        Ok(())
    }
}

/// Ist im Codeplug der Freifunk-Modus gesetzt?
pub fn freifunk_mode(cp: &[u8]) -> bool {
    let m = freifunk::MARKER_ADDR;
    cp.get(m..m + 2) == Some(&freifunk::MARKER[..])
}

/// Ein Kanalplatz gilt als vorbelegt, wenn er nicht nur aus 0xFF oder 0x00 besteht.
fn channel_in_use_template(b: &[u8]) -> bool {
    !(b.iter().all(|&x| x == 0xFF) || b.iter().all(|&x| x == 0))
}

/// Leerer Codeplug als Vorlage, wenn kein Geraet gelesen wurde.
pub fn blank() -> Vec<u8> {
    let mut cp = vec![0xFFu8; CODEPLUG_SIZE];
    for bank in 0..CHANNELS_MAX / CHANNELS_PER_BANK {
        let h = bank_header_offset(bank);
        cp[h..h + 16].fill(0);
    }
    cp[ADDR_ZONE_INUSE..ADDR_ZONE_INUSE + ZONE_INUSE_SIZE].fill(0);
    cp[ADDR_RX_GROUP_LEN..ADDR_RX_GROUP_LEN + RX_GROUPS_MAX].fill(0);
    cp
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample() -> Codeplug {
        Codeplug {
            callsign: "DL1ABC".into(),
            dmr_id: 2_621_234,
            channels: vec![
                Channel {
                    number: 1,
                    name: "DB0XYZ".into(),
                    rx_hz: 439_412_500,
                    tx_hz: 431_812_500,
                    mode: Mode::Dmr,
                    power: 9,
                    color_code: 1,
                    timeslot: 2,
                    contact: 1,
                    rx_group: 1,
                    tot: 180,
                    ..Default::default()
                },
                Channel {
                    number: 200,
                    name: "S20".into(),
                    rx_hz: 145_500_000,
                    tx_hz: 145_500_000,
                    wide: false,
                    rx_tone: "88.5".into(),
                    tx_tone: "D023I".into(),
                    timeslot: 1,
                    skip_all: true,
                    ..Default::default()
                },
            ],
            zones: vec![
                Zone {
                    name: "Relais".into(),
                    channels: vec![1],
                },
                Zone {
                    name: "Simplex".into(),
                    channels: vec![200, 1],
                },
            ],
            contacts: vec![Contact {
                number: 1,
                name: "Deutschland".into(),
                id: 262,
                call_type: CallType::Group,
                timeslot: 0,
            }],
            rx_groups: vec![RxGroup {
                number: 1,
                name: "DL".into(),
                contacts: vec![1],
            }],
        }
    }

    #[test]
    fn roundtrip() {
        let mut cp = blank();
        let src = sample();
        src.apply(&mut cp, false).unwrap();
        let back = Codeplug::parse(&cp).unwrap();
        assert_eq!(back, src);
        // Kanal 200 liegt im Flash, Bank 1
        assert_eq!(channel_offset(199), 0xB1C0 + 71 * CHANNEL_SIZE);
    }

    #[test]
    fn tones() {
        for t in ["", "67.0", "88.5", "250.3", "D023N", "D754I"] {
            assert_eq!(tone_to_string(tone_from_string(t)), t);
        }
        assert_eq!(tone_from_string("88.5"), 0x0885);
        assert_eq!(tone_from_string("D999N"), 0xFFFF);
    }

    #[test]
    fn freifunk_mode_locks_other_channels() {
        let mut cp = blank();
        let mut src = sample();
        src.channels.push(Channel {
            number: 3,
            name: "PMR 1".into(),
            rx_hz: 446_006_250,
            tx_hz: 446_006_250,
            power: 9,
            timeslot: 1,
            ..Default::default()
        });
        src.apply(&mut cp, true).unwrap();
        assert!(freifunk_mode(&cp));
        let back = Codeplug::parse(&cp).unwrap();
        assert!(
            back.channels
                .iter()
                .find(|c| c.number == 1)
                .unwrap()
                .rx_only
        );
        let pmr = back.channels.iter().find(|c| c.number == 3).unwrap();
        assert!(!pmr.rx_only);
        assert_eq!(pmr.power, 3);
    }
}
