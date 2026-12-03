//! Austausch mit anderen Programmen: Kanallisten als CSV und Codeplugs im qdmr-YAML-Format.
//!
//! * **CSV** (Semikolon, deutsche Spaltennamen, UTF-8): Kanaele exportieren und importieren, z. B. zum
//!   Bearbeiten in einer Tabellenkalkulation. Beim Import werden auch Komma oder Tab als Trenner
//!   und englische Spaltennamen erkannt.
//! * **qdmr-YAML** (<https://dm3mat.de/software/qdmr>): damit laesst sich der Codeplug mit qdmr auf
//!   Geraete mit Hersteller-Firmware schreiben, etwa das **Retevis RT3S / TYT MD-UV380**. Auch hier
//!   gelten die Freifunk-Regeln: Weil die kleinste Leistung dieser Geraete ueber 500 mW liegen kann,
//!   werden PMR446- und Freenet-Kanaele dort nur zum Empfang exportiert.

use crate::freifunk;
use crate::plug::{CallType, Channel, Codeplug, Mode, POWER_LEVELS};

/// Spalten der CSV-Datei.
pub const CSV_HEADER: [&str; 17] = [
    "Nr",
    "Name",
    "RX MHz",
    "TX MHz",
    "Art",
    "Leistung",
    "Breit",
    "Nur RX",
    "RX-Ton",
    "TX-Ton",
    "CC",
    "TS",
    "Kontakt",
    "RX-Gruppe",
    "TOT",
    "Rauschsperre",
    "Suchlauf aus",
];

fn mhz(hz: u32) -> String {
    let s = format!("{:.5}", hz as f64 / 1e6);
    s.trim_end_matches('0').trim_end_matches('.').to_string()
}

fn csv_field(s: &str) -> String {
    if s.contains([';', '"', '\n', ',']) {
        format!("\"{}\"", s.replace('"', "\"\""))
    } else {
        s.to_string()
    }
}

fn yes(b: bool) -> &'static str {
    if b {
        "ja"
    } else {
        "nein"
    }
}

/// Kanaele als CSV (Semikolon). Kontakte und RX-Gruppen stehen mit Namen drin.
pub fn channels_to_csv(cp: &Codeplug) -> String {
    let mut out = CSV_HEADER.join(";");
    out.push('\n');
    for c in &cp.channels {
        let contact = cp
            .contacts
            .iter()
            .find(|k| k.number == c.contact)
            .map(|k| k.name.as_str())
            .unwrap_or("");
        let group = cp
            .rx_groups
            .iter()
            .find(|g| g.number == c.rx_group)
            .map(|g| g.name.as_str())
            .unwrap_or("");
        let power = if c.power == 0 {
            "Grundeinstellung"
        } else {
            POWER_LEVELS[(c.power as usize - 1).min(POWER_LEVELS.len() - 1)]
        };
        let row = [
            c.number.to_string(),
            c.name.clone(),
            mhz(c.rx_hz),
            mhz(c.tx_hz),
            match c.mode {
                Mode::Fm => "FM".into(),
                Mode::Dmr => "DMR".into(),
            },
            power.into(),
            yes(c.wide).into(),
            yes(c.rx_only).into(),
            c.rx_tone.clone(),
            c.tx_tone.clone(),
            c.color_code.to_string(),
            c.timeslot.to_string(),
            contact.into(),
            group.into(),
            c.tot.to_string(),
            c.squelch.to_string(),
            yes(c.skip_all).into(),
        ];
        out.push_str(
            &row.iter()
                .map(|f| csv_field(f))
                .collect::<Vec<_>>()
                .join(";"),
        );
        out.push('\n');
    }
    out
}

/// Eine CSV-Zeile zerlegen (Anfuehrungszeichen, verdoppelte Anfuehrungszeichen).
pub fn split_csv_line(line: &str, sep: char) -> Vec<String> {
    let mut out = Vec::new();
    let mut cur = String::new();
    let mut quoted = false;
    let mut chars = line.chars().peekable();
    while let Some(ch) = chars.next() {
        match ch {
            '"' if quoted && chars.peek() == Some(&'"') => {
                cur.push('"');
                chars.next();
            }
            '"' => quoted = !quoted,
            c if c == sep && !quoted => out.push(std::mem::take(&mut cur)),
            c => cur.push(c),
        }
    }
    out.push(cur);
    out.into_iter().map(|s| s.trim().to_string()).collect()
}

/// Trenner raten: der haeufigste von `;`, Tab und `,` in der Kopfzeile.
pub fn guess_separator(header: &str) -> char {
    [';', '\t', ',']
        .into_iter()
        .max_by_key(|&c| header.matches(c).count())
        .unwrap_or(';')
}

/// Frequenz in MHz (Komma oder Punkt) oder Hz in Hz umwandeln.
pub fn parse_freq(s: &str) -> Option<u32> {
    let t = s.trim().replace(',', ".");
    let t = t.trim_end_matches(|c: char| c.is_alphabetic() || c == ' ');
    let v: f64 = t.parse().ok()?;
    let hz = if v > 10_000.0 { v } else { v * 1e6 };
    (hz > 0.0 && hz < 1e10).then(|| hz.round() as u32)
}

fn truthy(s: &str) -> bool {
    matches!(
        s.trim().to_ascii_lowercase().as_str(),
        "ja" | "yes" | "y" | "j" | "1" | "true" | "x" | "on"
    )
}

/// Spalte zu einem der bekannten Namen finden (Gross-/Kleinschreibung egal).
pub fn column(header: &[String], names: &[&str]) -> Option<usize> {
    header.iter().position(|h| {
        let h = h.to_ascii_lowercase();
        names.iter().any(|n| h == *n)
    })
}

/// Kanaele aus CSV lesen. Unbekannte Spalten werden ignoriert, fehlerhafte Zeilen uebersprungen.
/// Liefert die Kanaele (ohne Nummernpruefung) und Hinweise zu uebersprungenen Zeilen.
pub fn channels_from_csv(text: &str, cp: &Codeplug) -> (Vec<Channel>, Vec<String>) {
    let text = text.trim_start_matches('\u{feff}');
    let mut lines = text.lines().filter(|l| !l.trim().is_empty());
    let Some(head) = lines.next() else {
        return (Vec::new(), vec!["Datei ist leer".into()]);
    };
    let sep = guess_separator(head);
    let h = split_csv_line(head, sep);
    let col = |names: &[&str]| column(&h, names);
    let c_nr = col(&["nr", "nr.", "number", "no", "location", "kanal"]);
    let c_name = col(&["name", "kanalname", "channel name"]);
    let c_rx = col(&[
        "rx mhz",
        "rx",
        "rx frequency",
        "frequency",
        "frequenz",
        "empfang",
        "ausgabe",
        "output",
    ]);
    let c_tx = col(&[
        "tx mhz",
        "tx",
        "tx frequency",
        "sendefrequenz",
        "senden",
        "eingabe",
        "input",
    ]);
    let c_off = col(&["offset", "ablage", "shift"]);
    let c_mode = col(&["art", "mode", "betriebsart", "typ", "type"]);
    let c_pow = col(&["leistung", "power"]);
    let c_wide = col(&["breit", "wide", "bandwidth", "bandbreite"]);
    let c_rxo = col(&["nur rx", "rx only", "rxonly", "nur empfang"]);
    let c_rxt = col(&["rx-ton", "rx tone", "ctcss rx", "rxtone", "rtonefreq"]);
    let c_txt = col(&[
        "tx-ton",
        "tx tone",
        "ctcss",
        "ctcss tx",
        "txtone",
        "tone",
        "ton",
        "ctonefreq",
    ]);
    let c_cc = col(&["cc", "color code", "colour code", "colorcode"]);
    let c_ts = col(&["ts", "timeslot", "zeitschlitz", "slot"]);
    let c_ct = col(&["kontakt", "contact", "tx contact"]);
    let c_rg = col(&["rx-gruppe", "rx group", "grouplist", "group list"]);
    let c_tot = col(&["tot"]);
    let c_sq = col(&["rauschsperre", "squelch"]);
    let c_skip = col(&["suchlauf aus", "skip", "scan skip"]);

    let mut out = Vec::new();
    let mut notes = Vec::new();
    let Some(c_rx) = c_rx else {
        return (
            Vec::new(),
            vec!["Spalte fuer die Empfangsfrequenz (RX MHz) fehlt".into()],
        );
    };
    for (i, line) in lines.enumerate() {
        let f = split_csv_line(line, sep);
        let get = |c: Option<usize>| c.and_then(|c| f.get(c)).map(|s| s.as_str()).unwrap_or("");
        let Some(rx) = parse_freq(get(Some(c_rx))) else {
            notes.push(format!(
                "Zeile {}: Frequenz fehlt oder ist ungueltig",
                i + 2
            ));
            continue;
        };
        let tx = match (parse_freq(get(c_tx)), c_off.map(|_| get(c_off))) {
            (Some(tx), _) => tx,
            (None, Some(off)) if !off.is_empty() => {
                let o = off.replace(',', ".").parse::<f64>().unwrap_or(0.0);
                let o = if o.abs() < 1000.0 { o * 1e6 } else { o };
                (rx as f64 + o).round().max(0.0) as u32
            }
            _ => rx,
        };
        let mode_s = get(c_mode).to_ascii_lowercase();
        let mode = if mode_s.contains("dmr") || mode_s.contains("dig") {
            Mode::Dmr
        } else {
            Mode::Fm
        };
        let pow_s = get(c_pow);
        let power = POWER_LEVELS
            .iter()
            .position(|p| p.eq_ignore_ascii_case(pow_s))
            .map(|p| p as u8 + 1)
            .or_else(|| pow_s.parse::<u8>().ok().filter(|p| *p <= 10))
            .unwrap_or(0);
        let name_raw = get(c_name);
        let name = if name_raw.is_empty() {
            mhz(rx)
        } else {
            name_raw.chars().take(16).collect()
        };
        let contact = {
            let s = get(c_ct);
            cp.contacts
                .iter()
                .find(|k| k.name.eq_ignore_ascii_case(s) || k.id.to_string() == s)
                .map(|k| k.number)
                .unwrap_or(0)
        };
        let rx_group = {
            let s = get(c_rg);
            cp.rx_groups
                .iter()
                .find(|g| !s.is_empty() && g.name.eq_ignore_ascii_case(s))
                .map(|g| g.number)
                .unwrap_or(0)
        };
        let wide_s = get(c_wide).to_ascii_lowercase();
        out.push(Channel {
            number: get(c_nr).parse().unwrap_or(0),
            name,
            rx_hz: rx,
            tx_hz: tx,
            mode,
            power,
            wide: truthy(&wide_s) || wide_s.starts_with("25") || wide_s == "wide",
            rx_only: truthy(get(c_rxo)),
            rx_tone: normalize_tone(get(c_rxt)),
            tx_tone: normalize_tone(get(c_txt)),
            color_code: get(c_cc).parse::<u8>().unwrap_or(1).min(15),
            timeslot: get(c_ts)
                .trim_start_matches(['T', 'S', 't', 's'])
                .parse::<u8>()
                .unwrap_or(1)
                .clamp(1, 2),
            contact,
            rx_group,
            tot: get(c_tot).parse::<u16>().unwrap_or(0).min(495),
            squelch: get(c_sq).parse::<u8>().unwrap_or(0).min(21),
            skip_all: truthy(get(c_skip)),
            skip_zone: false,
        });
    }
    (out, notes)
}

/// Ton in die Schreibweise des Codeplugs bringen: "88.5", "D023N", "D023I" oder leer.
pub fn normalize_tone(s: &str) -> String {
    let t = s.trim().to_ascii_uppercase().replace(',', ".");
    let t = t.trim_end_matches("HZ").trim().to_string();
    if t.is_empty() || t == "OFF" || t == "AUS" || t == "-" || t == "0" {
        return String::new();
    }
    if let Some(rest) = t.strip_prefix('D') {
        let rest = rest.trim_start_matches("CS").trim();
        let (digits, inv) = match rest.strip_suffix('I') {
            Some(d) => (d, 'I'),
            None => (rest.strip_suffix('N').unwrap_or(rest), 'N'),
        };
        if !digits.is_empty()
            && digits.len() <= 3
            && digits.chars().all(|c| ('0'..='7').contains(&c))
        {
            return format!("D{digits:0>3}{inv}");
        }
        return String::new();
    }
    match t.parse::<f32>() {
        Ok(f) if (60.0..=260.0).contains(&f) => format!("{f:.1}"),
        _ => String::new(),
    }
}

// ---------------------------------------------------------------- qdmr-YAML

fn yaml_str(s: &str) -> String {
    format!("\"{}\"", s.replace('\\', "\\\\").replace('"', "\\\""))
}

fn yaml_tone(t: &str) -> String {
    if t.is_empty() {
        return "~".into();
    }
    if let Some(rest) = t.strip_prefix('D') {
        let inv = rest.ends_with('I');
        let digits = rest.trim_end_matches(['I', 'N']);
        return format!("{{dcs: {}{}}}", if inv { 'i' } else { 'n' }, digits);
    }
    format!("{{ctcss: {t} Hz}}")
}

fn qdmr_power(p: u8) -> &'static str {
    match p {
        0 => "High",
        1..=3 => "Min",
        4..=5 => "Low",
        6..=7 => "Mid",
        8..=9 => "High",
        _ => "Max",
    }
}

/// Exportiert den Codeplug als qdmr-YAML (ab qdmr 0.12). `freifunk_mode` wie beim Schreiben.
pub fn to_qdmr_yaml(cp: &Codeplug, freifunk_mode: bool) -> String {
    use std::fmt::Write;
    let mut y = String::new();
    let _ = writeln!(y, "---\n# Exportiert vom N8 OpenGD77 CPS – Die N8schicht");
    let _ = writeln!(y, "version: 0.12.0");
    let _ = writeln!(
        y,
        "settings:\n  introLine1: {}\n  introLine2: \"N8schicht\"",
        yaml_str(&cp.callsign)
    );
    let _ = writeln!(y, "  defaultID: id1");
    let _ = writeln!(y, "radioIDs:");
    let _ = writeln!(
        y,
        "  - dmr: {{id: id1, name: {}, number: {}}}",
        yaml_str(if cp.callsign.is_empty() {
            "N8"
        } else {
            &cp.callsign
        }),
        cp.dmr_id.max(1)
    );
    let _ = writeln!(
        y,
        "contacts:{}",
        if cp.contacts.is_empty() { " []" } else { "" }
    );
    for k in &cp.contacts {
        let ty = match k.call_type {
            CallType::Group => "GroupCall",
            CallType::Private => "PrivateCall",
            CallType::All => "AllCall",
        };
        let _ = writeln!(
            y,
            "  - dmr: {{id: cont{}, name: {}, ring: false, type: {ty}, number: {}}}",
            k.number,
            yaml_str(&k.name),
            k.id
        );
    }
    let _ = writeln!(
        y,
        "groupLists:{}",
        if cp.rx_groups.is_empty() { " []" } else { "" }
    );
    for g in &cp.rx_groups {
        let members: Vec<String> = g
            .contacts
            .iter()
            .filter(|n| cp.contacts.iter().any(|k| k.number == **n))
            .map(|n| format!("cont{n}"))
            .collect();
        let _ = writeln!(
            y,
            "  - {{id: grp{}, name: {}, contacts: [{}]}}",
            g.number,
            yaml_str(&g.name),
            members.join(", ")
        );
    }
    let _ = writeln!(
        y,
        "channels:{}",
        if cp.channels.is_empty() { " []" } else { "" }
    );
    for c0 in &cp.channels {
        let mut c = freifunk::enforce(c0, freifunk_mode);
        // Hersteller-Firmware kann 0,5 W nicht zusichern: lizenzfreie Kanaele nur empfangen
        if freifunk::band(c.tx_hz).is_some() {
            c.rx_only = true;
        }
        let kind = match c.mode {
            Mode::Fm => "fm",
            Mode::Dmr => "dmr",
        };
        let _ = writeln!(y, "  - {kind}:");
        let _ = writeln!(y, "      id: ch{}", c.number);
        let _ = writeln!(y, "      name: {}", yaml_str(&c.name));
        let _ = writeln!(y, "      rxFrequency: {} MHz", mhz(c.rx_hz));
        let _ = writeln!(y, "      txFrequency: {} MHz", mhz(c.tx_hz));
        let _ = writeln!(y, "      rxOnly: {}", c.rx_only);
        let _ = writeln!(y, "      timeout: {}", c.tot);
        let _ = writeln!(y, "      power: {}", qdmr_power(c.power));
        match c.mode {
            Mode::Fm => {
                let _ = writeln!(y, "      admit: Always");
                let _ = writeln!(y, "      rxTone: {}", yaml_tone(&c.rx_tone));
                let _ = writeln!(y, "      txTone: {}", yaml_tone(&c.tx_tone));
                let _ = writeln!(
                    y,
                    "      bandwidth: {}",
                    if c.wide { "Wide" } else { "Narrow" }
                );
            }
            Mode::Dmr => {
                let _ = writeln!(y, "      admit: Always");
                let _ = writeln!(y, "      colorCode: {}", c.color_code);
                let _ = writeln!(y, "      timeSlot: TS{}", c.timeslot.clamp(1, 2));
                let _ = writeln!(y, "      radioId: id1");
                if c.rx_group != 0 && cp.rx_groups.iter().any(|g| g.number == c.rx_group) {
                    let _ = writeln!(y, "      groupList: grp{}", c.rx_group);
                }
                if c.contact != 0 && cp.contacts.iter().any(|k| k.number == c.contact) {
                    let _ = writeln!(y, "      contact: cont{}", c.contact);
                }
            }
        }
    }
    let _ = writeln!(y, "zones:{}", if cp.zones.is_empty() { " []" } else { "" });
    for (i, z) in cp.zones.iter().enumerate() {
        let members: Vec<String> = z
            .channels
            .iter()
            .filter(|n| cp.channels.iter().any(|c| c.number == **n))
            .map(|n| format!("ch{n}"))
            .collect();
        let _ = writeln!(
            y,
            "  - id: zone{}\n    name: {}\n    A: [{}]\n    B: []",
            i + 1,
            yaml_str(&z.name),
            members.join(", ")
        );
    }
    y
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::plug::{Contact, RxGroup, Zone};

    fn sample() -> Codeplug {
        let base = Channel {
            number: 1,
            name: "DB0XYZ; Ort".into(),
            rx_hz: 438_650_000,
            tx_hz: 431_050_000,
            mode: Mode::Fm,
            power: 9,
            wide: false,
            rx_only: false,
            rx_tone: "".into(),
            tx_tone: "67.0".into(),
            color_code: 1,
            timeslot: 1,
            contact: 0,
            rx_group: 0,
            tot: 180,
            squelch: 0,
            skip_all: false,
            skip_zone: false,
        };
        Codeplug {
            callsign: "DL1ABC".into(),
            dmr_id: 2621234,
            channels: vec![
                base.clone(),
                Channel {
                    number: 2,
                    name: "DMR TG262".into(),
                    rx_hz: 439_412_500,
                    tx_hz: 431_812_500,
                    mode: Mode::Dmr,
                    contact: 1,
                    rx_group: 1,
                    timeslot: 2,
                    tx_tone: "".into(),
                    ..base.clone()
                },
                Channel {
                    number: 3,
                    name: "PMR 1".into(),
                    rx_hz: 446_006_250,
                    tx_hz: 446_006_250,
                    power: 3,
                    tx_tone: "D023N".into(),
                    ..base
                },
            ],
            zones: vec![Zone {
                name: "Test".into(),
                channels: vec![1, 2, 3],
            }],
            contacts: vec![Contact {
                number: 1,
                name: "DL".into(),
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
    fn csv_roundtrip() {
        let cp = sample();
        let csv = channels_to_csv(&cp);
        assert!(csv.contains("\"DB0XYZ; Ort\""));
        let (back, notes) = channels_from_csv(&csv, &cp);
        assert!(notes.is_empty(), "{notes:?}");
        assert_eq!(back, cp.channels);
    }

    #[test]
    fn foreign_csv_with_offset() {
        let cp = Codeplug::default();
        let csv = "Name,Frequency,Offset,Tone,Mode\nDB0AB,145.6750,-0.6,77.0 Hz,FM\nX,abc,,,\n";
        let (ch, notes) = channels_from_csv(csv, &cp);
        assert_eq!(ch.len(), 1);
        assert_eq!(notes.len(), 1);
        assert_eq!(ch[0].tx_hz, 145_075_000);
        assert_eq!(ch[0].tx_tone, "77.0");
    }

    #[test]
    fn tones_are_normalized() {
        assert_eq!(normalize_tone("D23"), "D023N");
        assert_eq!(normalize_tone("d754i"), "D754I");
        assert_eq!(normalize_tone("88,5"), "88.5");
        assert_eq!(normalize_tone("OFF"), "");
        assert_eq!(normalize_tone("D999"), "");
    }

    #[test]
    fn qdmr_export_keeps_freifunk_rules() {
        let y = to_qdmr_yaml(&sample(), false);
        assert!(y.contains("txTone: {ctcss: 67.0 Hz}"));
        assert!(y.contains("timeSlot: TS2"));
        assert!(y.contains("groupList: grp1"));
        assert!(y.contains("contact: cont1"));
        assert!(y.contains("A: [ch1, ch2, ch3]"));
        // PMR446-Kanal wird nur zum Empfang exportiert
        let pmr = y.split("id: ch3").nth(1).unwrap();
        assert!(pmr.contains("rxOnly: true"));
        assert!(pmr.contains("{dcs: n023}"));
        // Freifunk-Modus: Amateurfunk-Kanal ebenfalls nur Empfang
        let ff = to_qdmr_yaml(&sample(), true);
        assert!(ff.split("id: ch1").nth(1).unwrap().contains("rxOnly: true"));
    }
}
