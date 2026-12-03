//! Mitgelieferte Listen: Bandplan (Deutschland / IARU Region 1, nur die Bereiche, die die
//! Geraete abdecken) und fertige Frequenzlisten fuer einen schnellen Codeplug.
//!
//! Angaben nach bestem Wissen (Stand 2026); verbindlich sind Bandplan des DARC/IARU und die
//! Allgemeinzuteilungen der Bundesnetzagentur.

/// (Name, von Hz, bis Hz, Senden, Hinweis). Senden: "afu" = nur mit Amateurfunk-Zulassung,
/// "pmr446" / "freenet" = lizenzfrei nach Freifunk-Regeln, "nein" = nur Empfang.
pub const BANDS: &[(&str, u32, u32, &str, &str)] = &[
    (
        "2 m: CW, EME",
        144_000_000,
        144_150_000,
        "afu",
        "Telegrafie",
    ),
    (
        "2 m: SSB",
        144_150_000,
        144_400_000,
        "afu",
        "SSB-Anruf 144,300 MHz",
    ),
    (
        "2 m: Baken",
        144_400_000,
        144_490_000,
        "afu",
        "nicht senden",
    ),
    (
        "2 m: Alle Betriebsarten",
        144_500_000,
        144_794_000,
        "afu",
        "auch Digital",
    ),
    (
        "2 m: APRS",
        144_793_750,
        144_806_250,
        "afu",
        "APRS 144,800 MHz",
    ),
    (
        "2 m: Relais-Eingaben (FM)",
        145_000_000,
        145_193_750,
        "afu",
        "Ablage -600 kHz",
    ),
    (
        "2 m: FM-Simplex",
        145_206_250,
        145_593_750,
        "afu",
        "Anruf 145,500 MHz; Digital-Simplex 145,2875 bis 145,3375 MHz",
    ),
    (
        "2 m: Relais-Ausgaben (FM)",
        145_593_750,
        145_793_750,
        "afu",
        "Ablage -600 kHz",
    ),
    (
        "2 m: Satelliten",
        145_800_000,
        146_000_000,
        "afu",
        "ISS-Downlink 145,800 MHz",
    ),
    (
        "Freenet",
        149_018_750,
        149_118_750,
        "freenet",
        "6 Kanaele, nur FM, max. 0,5 W ERP",
    ),
    (
        "70 cm: Relais-Eingaben (Digital)",
        430_000_000,
        431_975_000,
        "afu",
        "Ablage +7,6 MHz zum Ausgang",
    ),
    ("70 cm: CW, EME", 432_000_000, 432_100_000, "afu", ""),
    (
        "70 cm: SSB",
        432_100_000,
        432_400_000,
        "afu",
        "SSB-Anruf 432,200 MHz",
    ),
    (
        "70 cm: Baken",
        432_400_000,
        432_490_000,
        "afu",
        "nicht senden",
    ),
    (
        "70 cm: Alle Betriebsarten",
        432_500_000,
        433_000_000,
        "afu",
        "",
    ),
    (
        "70 cm: FM- und Digital-Simplex",
        433_393_750,
        433_606_250,
        "afu",
        "Anruf FM 433,500 MHz, DMR 433,450 MHz",
    ),
    (
        "LPD433",
        433_050_000,
        434_790_000,
        "nein",
        "lizenzfrei nur mit 10 mW – das schafft das Geraet nicht, daher nur Empfang",
    ),
    (
        "70 cm: Relais-Eingaben (FM)",
        434_593_750,
        434_981_250,
        "afu",
        "Ablage -7,6 MHz",
    ),
    (
        "70 cm: Satelliten",
        435_000_000,
        438_000_000,
        "afu",
        "ISS 437,800 MHz",
    ),
    (
        "70 cm: Relais-Ausgaben (FM, Digital)",
        438_650_000,
        439_475_000,
        "afu",
        "Ablage -7,6 MHz",
    ),
    (
        "PMR446",
        446_000_000,
        446_200_000,
        "pmr446",
        "16 Kanaele, FM und DMR, max. 0,5 W ERP",
    ),
];

/// Eine fertige Frequenz fuer den Codeplug.
pub struct Preset {
    pub list: &'static str,
    pub name: String,
    pub rx_hz: u32,
    pub tx_hz: u32,
    pub dmr: bool,
    pub tone: &'static str,
    pub rx_only: bool,
    pub note: &'static str,
}

fn p(
    list: &'static str,
    name: impl Into<String>,
    rx: u32,
    tx: u32,
    dmr: bool,
    note: &'static str,
) -> Preset {
    Preset {
        list,
        name: name.into(),
        rx_hz: rx,
        tx_hz: tx,
        dmr,
        tone: "",
        rx_only: false,
        note,
    }
}

pub fn presets() -> Vec<Preset> {
    let mut v = Vec::new();
    for n in 0..16u32 {
        let f = 446_006_250 + n * 12_500;
        v.push(p(
            "PMR446 FM",
            format!("PMR {}", n + 1),
            f,
            f,
            false,
            "lizenzfrei, 0,5 W",
        ));
    }
    for n in 0..16u32 {
        let f = 446_006_250 + n * 12_500;
        v.push(p(
            "PMR446 DMR (FreeRadioID)",
            format!("dPMR {}", n + 1),
            f,
            f,
            true,
            "lizenzfrei, 0,5 W, FreeRadioID-ID verwenden",
        ));
    }
    for (i, f) in n8gd77_core::freifunk::FREENET_HZ.iter().enumerate() {
        v.push(p(
            "Freenet",
            format!("Freenet {}", i + 1),
            *f,
            *f,
            false,
            "lizenzfrei, nur FM, 0,5 W",
        ));
    }
    for s in 8..=23u32 {
        let f = 145_000_000 + s * 25_000;
        let note = if s == 20 { "Anruffrequenz" } else { "" };
        v.push(p("2 m FM-Simplex", format!("2m S{s}"), f, f, false, note));
    }
    for (i, f) in (433_400_000..=433_600_000).step_by(25_000).enumerate() {
        let note = if f == 433_500_000 {
            "Anruffrequenz"
        } else {
            ""
        };
        v.push(p(
            "70 cm FM-Simplex",
            format!("70cm U{}", 272 + i * 2),
            f,
            f,
            false,
            note,
        ));
    }
    for (name, f, note) in [
        ("DMR 433.450", 433_450_000, "DMR-Anruf"),
        ("DMR 433.475", 433_475_000, ""),
        ("DMR 433.6125", 433_612_500, ""),
        ("DMR 433.625", 433_625_000, ""),
        ("DMR 433.6375", 433_637_500, ""),
        ("DMR 145.2875", 145_287_500, ""),
        ("DMR 145.3125", 145_312_500, ""),
        ("DMR 145.3375", 145_337_500, ""),
    ] {
        v.push(p("DMR-Simplex", name, f, f, true, note));
    }
    let mut aprs = p(
        "Satellit und APRS",
        "APRS",
        144_800_000,
        144_800_000,
        false,
        "nur Empfang, Daten",
    );
    aprs.rx_only = true;
    v.push(aprs);
    let mut iss = p(
        "Satellit und APRS",
        "ISS Sprache",
        145_800_000,
        145_800_000,
        false,
        "ISS-Downlink",
    );
    iss.rx_only = true;
    v.push(iss);
    let mut issr = p(
        "Satellit und APRS",
        "ISS Relais",
        437_800_000,
        145_990_000,
        false,
        "Uplink mit 67,0 Hz",
    );
    issr.tone = "67.0";
    v.push(issr);
    // FM-Satelliten: RX = Downlink, TX = Uplink (Doppler nicht beruecksichtigt)
    for (name, down, up, tone, note) in [
        (
            "SO-50",
            436_795_000,
            145_850_000,
            "67.0",
            "Uplink 67,0 Hz; Doppler beachten",
        ),
        (
            "AO-91",
            145_960_000,
            435_250_000,
            "67.0",
            "Uplink 67,0 Hz; nur bei Sonnenlicht",
        ),
        (
            "PO-101",
            145_900_000,
            437_500_000,
            "141.3",
            "Uplink 141,3 Hz; nach Plan aktiv",
        ),
        (
            "ISS APRS",
            145_825_000,
            145_825_000,
            "",
            "Daten, nur Empfang",
        ),
    ] {
        let mut s = p("Satellit und APRS", name, down, up, false, note);
        s.tone = tone;
        s.rx_only = name == "ISS APRS";
        v.push(s);
    }
    // Relais-Raster DL: Ausgabe (RX) und Eingabe (TX) mit Standardablage; Ton bitte je Relais setzen
    for k in 0..16u32 {
        let out = 145_600_000 + k * 12_500;
        v.push(p(
            "2 m Relais-Raster (FM)",
            format!("R2m {}", fmt_mhz(out)),
            out,
            out - 600_000,
            false,
            "Ablage -600 kHz; Ton des Relais eintragen",
        ));
    }
    for k in 0..=74u32 {
        let out = 438_650_000 + k * 12_500;
        v.push(p(
            "70 cm Relais-Raster (FM)",
            format!("R70 {}", fmt_mhz(out)),
            out,
            out - 7_600_000,
            false,
            "Ablage -7,6 MHz; Ton des Relais eintragen",
        ));
        v.push(p(
            "70 cm Relais-Raster (DMR)",
            format!("D70 {}", fmt_mhz(out)),
            out,
            out - 7_600_000,
            true,
            "Ablage -7,6 MHz; CC und Zeitschlitz des Relais eintragen",
        ));
    }
    v
}

fn fmt_mhz(hz: u32) -> String {
    let s = format!("{:.4}", hz as f64 / 1e6);
    s.trim_end_matches('0').trim_end_matches('.').to_string()
}

/// Mitgelieferte FreeRadioID-Talkgroups (Schnappschuss der N8schicht-Liste).
pub const TALKGROUPS_FREERADIOID: &str = include_str!("../data/talkgroups-freeradioid.json");
