//! Freifunk-Regeln (lizenzfreier Funk).
//!
//! Gesendet werden darf nur auf den zugelassenen Kanaelen und mit hoechstens 0,5 W ERP.
//! Empfangen darf man alles. Die Regeln entsprechen `firmware/opengd77/source/functions/freifunk.c`
//! und lassen sich nicht abschalten.

use serde::Serialize;

use crate::plug::{Channel, Mode};

/// Hoechste erlaubte Leistungsstufe im Kanal (3 = 500 mW).
pub const MAX_POWER: u8 = 3;

/// Marker im Codeplug (Allgemeine Einstellungen, reservierte Bytes), den die N8-Firmware auswertet.
pub const MARKER_ADDR: usize = 0xEE;
pub const MARKER: [u8; 2] = *b"FK";

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "lowercase")]
pub enum Band {
    Pmr446,
    Freenet,
}

impl Band {
    pub fn name(self) -> &'static str {
        match self {
            Band::Pmr446 => "PMR446",
            Band::Freenet => "Freenet",
        }
    }
}

/// PMR446: 16 Kanaele ab 446,00625 MHz im 12,5-kHz-Raster, FM und digital (DMR Tier I).
pub const PMR446_FIRST_HZ: u32 = 446_006_250;
pub const PMR446_STEP_HZ: u32 = 12_500;
pub const PMR446_CHANNELS: u32 = 16;
/// Freenet (Deutschland): 6 Kanaele, nur FM.
pub const FREENET_HZ: [u32; 6] = [
    149_025_000,
    149_037_500,
    149_050_000,
    149_087_500,
    149_100_000,
    149_112_500,
];

/// In welchem Freifunk-Band liegt eine Frequenz (mit halbem Kanalabstand Rand)?
pub fn band(hz: u32) -> Option<Band> {
    if (446_000_000..=446_200_000).contains(&hz) {
        Some(Band::Pmr446)
    } else if (149_018_750..=149_118_750).contains(&hz) {
        Some(Band::Freenet)
    } else {
        None
    }
}

/// Ist die Frequenz genau ein zugelassener Freifunk-Kanal? Liefert Band und Kanalnummer.
pub fn channel(hz: u32) -> Option<(Band, u32)> {
    match band(hz)? {
        Band::Pmr446 => {
            let off = hz.checked_sub(PMR446_FIRST_HZ)?;
            (off % PMR446_STEP_HZ == 0 && off / PMR446_STEP_HZ < PMR446_CHANNELS)
                .then(|| (Band::Pmr446, off / PMR446_STEP_HZ + 1))
        }
        Band::Freenet => FREENET_HZ
            .iter()
            .position(|&f| f == hz)
            .map(|i| (Band::Freenet, i as u32 + 1)),
    }
}

/// Warum auf diesem Kanal nicht gesendet werden darf (None = Senden erlaubt).
pub fn tx_block_reason(ch: &Channel, freifunk_mode: bool) -> Option<String> {
    match band(ch.tx_hz) {
        None if freifunk_mode => Some("Freifunk-Modus: hier ist nur Empfang erlaubt".into()),
        None => None,
        Some(b) => {
            if channel(ch.tx_hz).is_none() {
                Some(format!("{}: keine zugelassene Kanalfrequenz", b.name()))
            } else if ch.wide {
                Some(format!("{}: nur 12,5 kHz erlaubt", b.name()))
            } else if b == Band::Freenet && ch.mode == Mode::Dmr {
                Some("Freenet: nur analoges FM erlaubt".into())
            } else {
                None
            }
        }
    }
}

/// Wendet die Regeln auf einen Kanal an: unzulaessiges Senden wird zu "nur Empfang",
/// die Leistung auf Freifunk-Kanaelen auf 500 mW begrenzt.
pub fn enforce(ch: &Channel, freifunk_mode: bool) -> Channel {
    let mut c = ch.clone();
    if tx_block_reason(&c, freifunk_mode).is_some() {
        c.rx_only = true;
    }
    if band(c.tx_hz).is_some() && (c.power == 0 || c.power > MAX_POWER) {
        // 0 waere die Grundeinstellung des Geraets und kann mehr als 0,5 W sein
        c.power = MAX_POWER;
    }
    c
}

/// Hinweise fuer die Oberflaeche (was beim Schreiben geaendert wird).
pub fn notes(ch: &Channel, freifunk_mode: bool) -> Vec<String> {
    let mut out = Vec::new();
    if !ch.rx_only {
        if let Some(r) = tx_block_reason(ch, freifunk_mode) {
            out.push(format!("{r} – Kanal wird auf „nur Empfang“ gesetzt"));
        }
    }
    if band(ch.tx_hz).is_some() && (ch.power == 0 || ch.power > MAX_POWER) {
        out.push("Leistung wird auf 500 mW begrenzt".into());
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    fn ch(hz: u32, mode: Mode, power: u8) -> Channel {
        Channel {
            rx_hz: hz,
            tx_hz: hz,
            mode,
            power,
            timeslot: 1,
            ..Default::default()
        }
    }

    #[test]
    fn channels() {
        assert_eq!(channel(446_006_250), Some((Band::Pmr446, 1)));
        assert_eq!(channel(446_193_750), Some((Band::Pmr446, 16)));
        assert_eq!(channel(446_010_000), None);
        assert_eq!(channel(149_112_500), Some((Band::Freenet, 6)));
        assert_eq!(channel(149_075_000), None);
        assert_eq!(band(145_500_000), None);
    }

    #[test]
    fn enforce_rules() {
        let c = enforce(&ch(446_006_250, Mode::Dmr, 9), false);
        assert!(!c.rx_only);
        assert_eq!(c.power, 3);
        let c = enforce(&ch(446_006_250, Mode::Fm, 0), false);
        assert_eq!(c.power, 3);
        let c = enforce(&ch(446_006_250, Mode::Fm, 1), false);
        assert_eq!(c.power, 1);
        assert!(enforce(&ch(446_010_000, Mode::Fm, 1), false).rx_only);
        assert!(enforce(&ch(149_025_000, Mode::Dmr, 1), false).rx_only);
        assert!(!enforce(&ch(149_025_000, Mode::Fm, 1), false).rx_only);
        let mut wide = ch(446_006_250, Mode::Fm, 1);
        wide.wide = true;
        assert!(enforce(&wide, false).rx_only);
        // Amateurfunk: ausserhalb des Freifunk-Modus unveraendert, im Modus nur Empfang
        assert!(!enforce(&ch(145_500_000, Mode::Fm, 9), false).rx_only);
        assert_eq!(enforce(&ch(145_500_000, Mode::Fm, 9), false).power, 9);
        assert!(enforce(&ch(145_500_000, Mode::Fm, 9), true).rx_only);
        // Empfang auf PMR, Senden woanders: entscheidend ist die Sendefrequenz
        let mut split = ch(446_006_250, Mode::Fm, 9);
        split.tx_hz = 145_500_000;
        assert!(enforce(&split, true).rx_only);
    }
}
