//! SQLite-Datenbank des N8-CPS.
//!
//! Eine Datei enthaelt den bearbeiteten Codeplug (Kanaele, Zonen, Kontakte, RX-Gruppen), die
//! Vorlage des zuletzt gelesenen Geraets, Bandplan, Frequenzlisten, Talkgroups, Relais und DMR-IDs.

use rusqlite::{params, Connection, OptionalExtension};
use serde::{Deserialize, Serialize};

use n8gd77_core::dmrid::DmrId;
use n8gd77_core::plug::{CallType, Channel, Codeplug, Contact, Mode, RxGroup, Zone};

#[cfg(feature = "net")]
pub mod net;
pub mod seed;

#[derive(Debug, thiserror::Error)]
pub enum Error {
    #[error("Datenbank: {0}")]
    Sql(#[from] rusqlite::Error),
    #[error("Daten: {0}")]
    Json(#[from] serde_json::Error),
    #[error("{0}")]
    Other(String),
}

pub type Result<T> = std::result::Result<T, Error>;

const SCHEMA_VERSION: i64 = 2;

/// Vorsilbe eigener Frequenzlisten in der Listenauswahl.
pub const USER_LIST_PREFIX: &str = "Eigene: ";

const SCHEMA: &str = r#"
CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS base_image (id INTEGER PRIMARY KEY CHECK (id = 1), data BLOB NOT NULL);
CREATE TABLE IF NOT EXISTS channels (
    number INTEGER PRIMARY KEY, name TEXT NOT NULL, rx_hz INTEGER NOT NULL, tx_hz INTEGER NOT NULL,
    mode TEXT NOT NULL, power INTEGER NOT NULL, wide INTEGER NOT NULL, rx_only INTEGER NOT NULL,
    rx_tone TEXT NOT NULL, tx_tone TEXT NOT NULL, color_code INTEGER NOT NULL, timeslot INTEGER NOT NULL,
    contact INTEGER NOT NULL, rx_group INTEGER NOT NULL, tot INTEGER NOT NULL, squelch INTEGER NOT NULL,
    skip_all INTEGER NOT NULL, skip_zone INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS zones (pos INTEGER PRIMARY KEY, name TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS zone_channels (zone INTEGER NOT NULL, slot INTEGER NOT NULL, channel INTEGER NOT NULL,
    PRIMARY KEY (zone, slot));
CREATE TABLE IF NOT EXISTS contacts (number INTEGER PRIMARY KEY, name TEXT NOT NULL, dmr_id INTEGER NOT NULL,
    call_type TEXT NOT NULL, timeslot INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS rx_groups (number INTEGER PRIMARY KEY, name TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS rx_group_contacts (grp INTEGER NOT NULL, slot INTEGER NOT NULL, contact INTEGER NOT NULL,
    PRIMARY KEY (grp, slot));
CREATE TABLE IF NOT EXISTS bands (id INTEGER PRIMARY KEY, name TEXT NOT NULL, from_hz INTEGER NOT NULL,
    to_hz INTEGER NOT NULL, tx TEXT NOT NULL, note TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS presets (id INTEGER PRIMARY KEY, list TEXT NOT NULL, name TEXT NOT NULL,
    rx_hz INTEGER NOT NULL, tx_hz INTEGER NOT NULL, dmr INTEGER NOT NULL, tone TEXT NOT NULL,
    rx_only INTEGER NOT NULL, note TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS talkgroups (id INTEGER NOT NULL, network TEXT NOT NULL, name TEXT NOT NULL,
    PRIMARY KEY (network, id));
CREATE TABLE IF NOT EXISTS repeaters (id INTEGER PRIMARY KEY, source TEXT NOT NULL, callsign TEXT NOT NULL,
    rx_hz INTEGER NOT NULL, tx_hz INTEGER NOT NULL, color_code INTEGER NOT NULL, city TEXT NOT NULL,
    country TEXT NOT NULL, network TEXT NOT NULL, mode TEXT NOT NULL DEFAULT 'dmr', tone TEXT NOT NULL DEFAULT '',
    lat REAL, lon REAL);
CREATE TABLE IF NOT EXISTS user_presets (id INTEGER PRIMARY KEY AUTOINCREMENT, list TEXT NOT NULL, name TEXT NOT NULL,
    rx_hz INTEGER NOT NULL, tx_hz INTEGER NOT NULL, dmr INTEGER NOT NULL, tone TEXT NOT NULL,
    rx_only INTEGER NOT NULL, note TEXT NOT NULL);
CREATE INDEX IF NOT EXISTS repeaters_country ON repeaters (country);
CREATE TABLE IF NOT EXISTS dmr_ids (id INTEGER PRIMARY KEY, callsign TEXT NOT NULL, name TEXT NOT NULL,
    source TEXT NOT NULL);
CREATE INDEX IF NOT EXISTS dmr_ids_callsign ON dmr_ids (callsign);
"#;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Band {
    pub name: String,
    pub from_hz: u32,
    pub to_hz: u32,
    /// "afu", "pmr446", "freenet" oder "nein"
    pub tx: String,
    pub note: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Preset {
    pub id: i64,
    pub list: String,
    pub name: String,
    pub rx_hz: u32,
    pub tx_hz: u32,
    pub dmr: bool,
    pub tone: String,
    pub rx_only: bool,
    pub note: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Talkgroup {
    pub id: u32,
    pub network: String,
    pub name: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Repeater {
    pub source: String,
    pub callsign: String,
    /// Empfangsfrequenz des Geraets (= Ausgabe des Relais)
    pub rx_hz: u32,
    /// Sendefrequenz des Geraets (= Eingabe des Relais)
    pub tx_hz: u32,
    pub color_code: u8,
    pub city: String,
    pub country: String,
    pub network: String,
    /// "fm" oder "dmr"
    #[serde(default = "default_mode")]
    pub mode: String,
    /// CTCSS/DCS fuer FM-Relais ("" = keiner)
    #[serde(default)]
    pub tone: String,
    #[serde(default)]
    pub lat: Option<f64>,
    #[serde(default)]
    pub lon: Option<f64>,
    /// Entfernung zum eigenen Standort in km (nur bei Umkreissuche)
    #[serde(default)]
    pub distance_km: Option<f64>,
}

fn default_mode() -> String {
    "dmr".into()
}

/// Suchfilter fuer Relais.
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct RepeaterQuery {
    /// Rufzeichen, Ort, Land oder Netz
    #[serde(default)]
    pub text: String,
    /// "", "fm" oder "dmr"
    #[serde(default)]
    pub mode: String,
    /// Eigener Standort (Breite, Laenge) und Umkreis in km; 0 = ohne Begrenzung
    #[serde(default)]
    pub near: Option<(f64, f64)>,
    #[serde(default)]
    pub radius_km: f64,
}

/// Entfernung zweier Punkte auf der Erde in km (Haversine).
pub fn distance_km(a: (f64, f64), b: (f64, f64)) -> f64 {
    let (la1, lo1, la2, lo2) = (
        a.0.to_radians(),
        a.1.to_radians(),
        b.0.to_radians(),
        b.1.to_radians(),
    );
    let h = ((la2 - la1) / 2.0).sin().powi(2)
        + la1.cos() * la2.cos() * ((lo2 - lo1) / 2.0).sin().powi(2);
    2.0 * 6371.0 * h.sqrt().asin()
}

/// Maidenhead-Locator (4 oder 6 Stellen, z. B. "JO62QM") in Breite/Laenge der Feldmitte.
pub fn locator_to_latlon(loc: &str) -> Option<(f64, f64)> {
    let l: Vec<char> = loc.trim().to_ascii_uppercase().chars().collect();
    if l.len() < 4 || !l.len().is_multiple_of(2) || l.len() > 8 {
        return None;
    }
    let a = |c: char, base: char, n: u32| -> Option<f64> {
        let v = (c as u32).checked_sub(base as u32)?;
        (v < n).then_some(v as f64)
    };
    let mut lon = a(l[0], 'A', 18)? * 20.0 - 180.0 + a(l[2], '0', 10)? * 2.0;
    let mut lat = a(l[1], 'A', 18)? * 10.0 - 90.0 + a(l[3], '0', 10)?;
    let (mut w, mut h) = (2.0, 1.0);
    if l.len() >= 6 {
        w /= 24.0;
        h /= 24.0;
        lon += a(l[4], 'A', 24)? * w;
        lat += a(l[5], 'A', 24)? * h;
    }
    if l.len() == 8 {
        w /= 10.0;
        h /= 10.0;
        lon += a(l[6], '0', 10)? * w;
        lat += a(l[7], '0', 10)? * h;
    }
    Some((lat + h / 2.0, lon + w / 2.0))
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct IdStats {
    pub total: usize,
    pub freeradioid: usize,
    pub radioid: usize,
    #[serde(default)]
    pub n8schicht: usize,
}

pub struct Store {
    conn: Connection,
}

fn mode_str(m: Mode) -> &'static str {
    match m {
        Mode::Fm => "fm",
        Mode::Dmr => "dmr",
    }
}

fn call_type_str(c: CallType) -> &'static str {
    match c {
        CallType::Group => "group",
        CallType::Private => "private",
        CallType::All => "all",
    }
}

impl Store {
    /// Oeffnet (oder erstellt) die Datenbank und legt fehlende Tabellen und Grunddaten an.
    pub fn open(path: &std::path::Path) -> Result<Store> {
        Self::init(Connection::open(path)?)
    }

    pub fn open_in_memory() -> Result<Store> {
        Self::init(Connection::open_in_memory()?)
    }

    fn init(conn: Connection) -> Result<Store> {
        conn.pragma_update(None, "journal_mode", "WAL").ok();
        conn.pragma_update(None, "foreign_keys", "ON")?;
        conn.execute_batch(SCHEMA)?;
        // Aeltere Datenbanken: neue Spalten der Relaisliste nachruesten
        let cols: Vec<String> = conn
            .prepare("PRAGMA table_info(repeaters)")?
            .query_map([], |r| r.get::<_, String>(1))?
            .collect::<std::result::Result<_, _>>()?;
        for (col, def) in [
            ("mode", "TEXT NOT NULL DEFAULT 'dmr'"),
            ("tone", "TEXT NOT NULL DEFAULT ''"),
            ("lat", "REAL"),
            ("lon", "REAL"),
        ] {
            if !cols.iter().any(|c| c == col) {
                conn.execute_batch(&format!("ALTER TABLE repeaters ADD COLUMN {col} {def}"))?;
            }
        }
        let store = Store { conn };
        let version: i64 = store
            .setting("schema")?
            .and_then(|v| v.parse().ok())
            .unwrap_or(0);
        if version < SCHEMA_VERSION {
            store.set_setting("schema", &SCHEMA_VERSION.to_string())?;
        }
        store.seed()?;
        Ok(store)
    }

    /// Bandplan, Frequenzlisten und Talkgroups bei jedem Start auf den mitgelieferten Stand bringen.
    fn seed(&self) -> Result<()> {
        let tx = self.conn.unchecked_transaction()?;
        tx.execute("DELETE FROM bands", [])?;
        for (i, (name, from, to, txs, note)) in seed::BANDS.iter().enumerate() {
            tx.execute(
                "INSERT INTO bands (id, name, from_hz, to_hz, tx, note) VALUES (?1, ?2, ?3, ?4, ?5, ?6)",
                params![i as i64, name, from, to, txs, note],
            )?;
        }
        tx.execute("DELETE FROM presets", [])?;
        for (i, p) in seed::presets().iter().enumerate() {
            tx.execute(
                "INSERT INTO presets (id, list, name, rx_hz, tx_hz, dmr, tone, rx_only, note)
                 VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9)",
                params![
                    i as i64, p.list, p.name, p.rx_hz, p.tx_hz, p.dmr, p.tone, p.rx_only, p.note
                ],
            )?;
        }
        let have: i64 = tx.query_row(
            "SELECT COUNT(*) FROM talkgroups WHERE network = 'FreeRadioID'",
            [],
            |r| r.get(0),
        )?;
        if have == 0 {
            insert_talkgroups(&tx, "FreeRadioID", seed::TALKGROUPS_FREERADIOID)?;
        }
        tx.commit()?;
        Ok(())
    }

    // ------------------------------------------------------------ Einstellungen

    pub fn setting(&self, key: &str) -> Result<Option<String>> {
        Ok(self
            .conn
            .query_row("SELECT value FROM settings WHERE key = ?1", [key], |r| {
                r.get(0)
            })
            .optional()?)
    }

    pub fn set_setting(&self, key: &str, value: &str) -> Result<()> {
        self.conn.execute(
            "INSERT INTO settings (key, value) VALUES (?1, ?2)
             ON CONFLICT(key) DO UPDATE SET value = excluded.value",
            params![key, value],
        )?;
        Ok(())
    }

    /// Freifunk-Modus: im Codeplug nur auf PMR446/Freenet senden.
    pub fn freifunk_mode(&self) -> Result<bool> {
        Ok(self.setting("freifunk")?.as_deref() == Some("1"))
    }

    pub fn set_freifunk_mode(&self, on: bool) -> Result<()> {
        self.set_setting("freifunk", if on { "1" } else { "0" })
    }

    // ------------------------------------------------------------ Codeplug

    /// Vorlage (zuletzt gelesener oder importierter Codeplug); sonst ein leerer Codeplug.
    pub fn base_image(&self) -> Result<Vec<u8>> {
        let data: Option<Vec<u8>> = self
            .conn
            .query_row("SELECT data FROM base_image WHERE id = 1", [], |r| r.get(0))
            .optional()?;
        Ok(match data {
            Some(d) if d.len() == n8gd77_core::codeplug::CODEPLUG_SIZE => d,
            _ => n8gd77_core::plug::blank(),
        })
    }

    pub fn has_base_image(&self) -> Result<bool> {
        let n: i64 = self
            .conn
            .query_row("SELECT COUNT(*) FROM base_image", [], |r| r.get(0))?;
        Ok(n > 0)
    }

    /// Uebernimmt einen gelesenen oder importierten `.g77`-Codeplug: Vorlage und Inhalt.
    pub fn import_image(&self, image: &[u8]) -> Result<Codeplug> {
        let cp = Codeplug::parse(image)
            .ok_or_else(|| Error::Other("Keine gueltige Codeplug-Datei (128 KiB)".into()))?;
        self.conn.execute(
            "INSERT INTO base_image (id, data) VALUES (1, ?1) ON CONFLICT(id) DO UPDATE SET data = excluded.data",
            [image],
        )?;
        self.save_codeplug(&cp)?;
        self.set_freifunk_mode(n8gd77_core::plug::freifunk_mode(image))?;
        Ok(cp)
    }

    /// Baut den `.g77`-Codeplug aus Vorlage und Datenbankinhalt (mit Freifunk-Regeln).
    pub fn export_image(&self) -> Result<Vec<u8>> {
        let mut image = self.base_image()?;
        let cp = self.load_codeplug()?;
        cp.apply(&mut image, self.freifunk_mode()?)
            .map_err(Error::Other)?;
        Ok(image)
    }

    pub fn save_codeplug(&self, cp: &Codeplug) -> Result<()> {
        let errors = cp.validate();
        if !errors.is_empty() {
            return Err(Error::Other(errors.join("\n")));
        }
        let tx = self.conn.unchecked_transaction()?;
        tx.execute(
            "INSERT INTO settings (key, value) VALUES ('callsign', ?1) ON CONFLICT(key) DO UPDATE SET value = excluded.value",
            [&cp.callsign],
        )?;
        tx.execute(
            "INSERT INTO settings (key, value) VALUES ('dmr_id', ?1) ON CONFLICT(key) DO UPDATE SET value = excluded.value",
            [cp.dmr_id.to_string()],
        )?;
        tx.execute_batch(
            "DELETE FROM channels; DELETE FROM zone_channels; DELETE FROM zones; DELETE FROM contacts;
             DELETE FROM rx_group_contacts; DELETE FROM rx_groups;",
        )?;
        for c in &cp.channels {
            tx.execute(
                "INSERT INTO channels (number, name, rx_hz, tx_hz, mode, power, wide, rx_only, rx_tone, tx_tone,
                 color_code, timeslot, contact, rx_group, tot, squelch, skip_all, skip_zone)
                 VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13, ?14, ?15, ?16, ?17, ?18)",
                params![
                    c.number,
                    c.name,
                    c.rx_hz,
                    c.tx_hz,
                    mode_str(c.mode),
                    c.power,
                    c.wide,
                    c.rx_only,
                    c.rx_tone,
                    c.tx_tone,
                    c.color_code,
                    c.timeslot,
                    c.contact,
                    c.rx_group,
                    c.tot,
                    c.squelch,
                    c.skip_all,
                    c.skip_zone
                ],
            )?;
        }
        for (pos, z) in cp.zones.iter().enumerate() {
            tx.execute(
                "INSERT INTO zones (pos, name) VALUES (?1, ?2)",
                params![pos as i64, z.name],
            )?;
            for (slot, ch) in z.channels.iter().enumerate() {
                tx.execute(
                    "INSERT INTO zone_channels (zone, slot, channel) VALUES (?1, ?2, ?3)",
                    params![pos as i64, slot as i64, ch],
                )?;
            }
        }
        for c in &cp.contacts {
            tx.execute(
                "INSERT INTO contacts (number, name, dmr_id, call_type, timeslot) VALUES (?1, ?2, ?3, ?4, ?5)",
                params![c.number, c.name, c.id, call_type_str(c.call_type), c.timeslot],
            )?;
        }
        for g in &cp.rx_groups {
            tx.execute(
                "INSERT INTO rx_groups (number, name) VALUES (?1, ?2)",
                params![g.number, g.name],
            )?;
            for (slot, c) in g.contacts.iter().enumerate() {
                tx.execute(
                    "INSERT INTO rx_group_contacts (grp, slot, contact) VALUES (?1, ?2, ?3)",
                    params![g.number, slot as i64, c],
                )?;
            }
        }
        tx.commit()?;
        Ok(())
    }

    pub fn load_codeplug(&self) -> Result<Codeplug> {
        let callsign = self.setting("callsign")?.unwrap_or_default();
        let dmr_id = self
            .setting("dmr_id")?
            .and_then(|v| v.parse().ok())
            .unwrap_or(0);

        let mut st = self.conn.prepare(
            "SELECT number, name, rx_hz, tx_hz, mode, power, wide, rx_only, rx_tone, tx_tone, color_code,
             timeslot, contact, rx_group, tot, squelch, skip_all, skip_zone FROM channels ORDER BY number",
        )?;
        let channels = st
            .query_map([], |r| {
                Ok(Channel {
                    number: r.get(0)?,
                    name: r.get(1)?,
                    rx_hz: r.get(2)?,
                    tx_hz: r.get(3)?,
                    mode: if r.get::<_, String>(4)? == "dmr" {
                        Mode::Dmr
                    } else {
                        Mode::Fm
                    },
                    power: r.get(5)?,
                    wide: r.get(6)?,
                    rx_only: r.get(7)?,
                    rx_tone: r.get(8)?,
                    tx_tone: r.get(9)?,
                    color_code: r.get(10)?,
                    timeslot: r.get(11)?,
                    contact: r.get(12)?,
                    rx_group: r.get(13)?,
                    tot: r.get(14)?,
                    squelch: r.get(15)?,
                    skip_all: r.get(16)?,
                    skip_zone: r.get(17)?,
                })
            })?
            .collect::<std::result::Result<Vec<_>, _>>()?;

        let mut zones = Vec::new();
        let mut st = self
            .conn
            .prepare("SELECT pos, name FROM zones ORDER BY pos")?;
        let rows: Vec<(i64, String)> = st
            .query_map([], |r| Ok((r.get(0)?, r.get(1)?)))?
            .collect::<std::result::Result<_, _>>()?;
        let mut zc = self
            .conn
            .prepare("SELECT channel FROM zone_channels WHERE zone = ?1 ORDER BY slot")?;
        for (pos, name) in rows {
            let channels = zc
                .query_map([pos], |r| r.get(0))?
                .collect::<std::result::Result<_, _>>()?;
            zones.push(Zone { name, channels });
        }

        let mut st = self.conn.prepare(
            "SELECT number, name, dmr_id, call_type, timeslot FROM contacts ORDER BY number",
        )?;
        let contacts = st
            .query_map([], |r| {
                Ok(Contact {
                    number: r.get(0)?,
                    name: r.get(1)?,
                    id: r.get(2)?,
                    call_type: match r.get::<_, String>(3)?.as_str() {
                        "private" => CallType::Private,
                        "all" => CallType::All,
                        _ => CallType::Group,
                    },
                    timeslot: r.get(4)?,
                })
            })?
            .collect::<std::result::Result<Vec<_>, _>>()?;

        let mut rx_groups = Vec::new();
        let mut st = self
            .conn
            .prepare("SELECT number, name FROM rx_groups ORDER BY number")?;
        let rows: Vec<(u8, String)> = st
            .query_map([], |r| Ok((r.get(0)?, r.get(1)?)))?
            .collect::<std::result::Result<_, _>>()?;
        let mut gc = self
            .conn
            .prepare("SELECT contact FROM rx_group_contacts WHERE grp = ?1 ORDER BY slot")?;
        for (number, name) in rows {
            let contacts = gc
                .query_map([number], |r| r.get(0))?
                .collect::<std::result::Result<_, _>>()?;
            rx_groups.push(RxGroup {
                number,
                name,
                contacts,
            });
        }

        Ok(Codeplug {
            callsign,
            dmr_id,
            channels,
            zones,
            contacts,
            rx_groups,
        })
    }

    // ------------------------------------------------------------ Listen

    pub fn bands(&self) -> Result<Vec<Band>> {
        let mut st = self
            .conn
            .prepare("SELECT name, from_hz, to_hz, tx, note FROM bands ORDER BY from_hz, id")?;
        let v = st
            .query_map([], |r| {
                Ok(Band {
                    name: r.get(0)?,
                    from_hz: r.get(1)?,
                    to_hz: r.get(2)?,
                    tx: r.get(3)?,
                    note: r.get(4)?,
                })
            })?
            .collect::<std::result::Result<_, _>>()?;
        Ok(v)
    }

    /// Mitgelieferte Frequenzlisten, danach die eigenen (Listenname mit [`USER_LIST_PREFIX`]).
    pub fn presets(&self) -> Result<Vec<Preset>> {
        let mut st = self.conn.prepare(
            "SELECT * FROM (
               SELECT id, list, name, rx_hz, tx_hz, dmr, tone, rx_only, note FROM presets
               UNION ALL
               SELECT -id, ?1 || list, name, rx_hz, tx_hz, dmr, tone, rx_only, note FROM user_presets)
             ORDER BY id < 0, CASE WHEN id < 0 THEN list ELSE '' END, abs(id)",
        )?;
        let v = st
            .query_map([USER_LIST_PREFIX], |r| {
                Ok(Preset {
                    id: r.get(0)?,
                    list: r.get(1)?,
                    name: r.get(2)?,
                    rx_hz: r.get(3)?,
                    tx_hz: r.get(4)?,
                    dmr: r.get(5)?,
                    tone: r.get(6)?,
                    rx_only: r.get(7)?,
                    note: r.get(8)?,
                })
            })?
            .collect::<std::result::Result<_, _>>()?;
        Ok(v)
    }

    /// Talkgroups suchen (Nummer oder Name); leere Suche liefert die ersten `limit` Eintraege.
    pub fn talkgroups(&self, query: &str, limit: usize) -> Result<Vec<Talkgroup>> {
        let like = format!("%{}%", query.trim());
        let mut st = self.conn.prepare(
            "SELECT id, network, name FROM talkgroups
             WHERE CAST(id AS TEXT) LIKE ?1 OR name LIKE ?1 ORDER BY network, id LIMIT ?2",
        )?;
        let v = st
            .query_map(params![like, limit as i64], |r| {
                Ok(Talkgroup {
                    id: r.get(0)?,
                    network: r.get(1)?,
                    name: r.get(2)?,
                })
            })?
            .collect::<std::result::Result<_, _>>()?;
        Ok(v)
    }

    /// Talkgroups eines Netzes ersetzen (JSON wie die N8schicht-Liste oder `[{id, name}]`).
    pub fn import_talkgroups(&self, network: &str, json: &str) -> Result<usize> {
        let tx = self.conn.unchecked_transaction()?;
        tx.execute("DELETE FROM talkgroups WHERE network = ?1", [network])?;
        let n = insert_talkgroups(&tx, network, json)?;
        tx.commit()?;
        Ok(n)
    }

    /// Eigene Frequenzliste anlegen oder ersetzen.
    pub fn save_user_list(&self, list: &str, items: &[Preset]) -> Result<usize> {
        let list = list.trim().trim_start_matches(USER_LIST_PREFIX).trim();
        if list.is_empty() {
            return Err(Error::Other(
                "Bitte einen Namen fuer die Liste angeben".into(),
            ));
        }
        let tx = self.conn.unchecked_transaction()?;
        tx.execute("DELETE FROM user_presets WHERE list = ?1", [list])?;
        for p in items {
            tx.execute(
                "INSERT INTO user_presets (list, name, rx_hz, tx_hz, dmr, tone, rx_only, note)
                 VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8)",
                params![list, p.name, p.rx_hz, p.tx_hz, p.dmr, p.tone, p.rx_only, p.note],
            )?;
        }
        tx.commit()?;
        Ok(items.len())
    }

    /// Eigene Frequenzliste loeschen.
    pub fn delete_user_list(&self, list: &str) -> Result<usize> {
        let list = list.trim().trim_start_matches(USER_LIST_PREFIX).trim();
        Ok(self
            .conn
            .execute("DELETE FROM user_presets WHERE list = ?1", [list])?)
    }

    /// Relais einer Quelle ersetzen (Format `{"rptrs": [...]}` von RadioID bzw. FreeRadioID).
    pub fn import_repeaters(&self, source: &str, json: &str) -> Result<usize> {
        self.replace_repeaters(source, &parse_repeaters(source, json)?)
    }

    /// Relais von repeatermap.de ersetzen (Format `{"repeaters": [...]}`, FM und DMR).
    pub fn import_repeatermap(&self, json: &str) -> Result<usize> {
        self.replace_repeaters("repeatermap.de", &parse_repeatermap(json)?)
    }

    /// Eigene Relaisliste aus CSV ersetzen. Liefert Anzahl und Hinweise zu uebersprungenen Zeilen.
    pub fn import_repeaters_csv(&self, source: &str, csv: &str) -> Result<(usize, Vec<String>)> {
        let (list, notes) = parse_repeaters_csv(source, csv);
        if list.is_empty() {
            return Err(Error::Other(format!(
                "Keine Relais erkannt. {}",
                notes.first().cloned().unwrap_or_default()
            )));
        }
        Ok((self.replace_repeaters(source, &list)?, notes))
    }

    /// Quellen der Relaisliste mit Anzahl.
    pub fn repeater_sources(&self) -> Result<Vec<(String, usize)>> {
        let mut st = self
            .conn
            .prepare("SELECT source, COUNT(*) FROM repeaters GROUP BY source ORDER BY source")?;
        let v = st
            .query_map([], |r| Ok((r.get(0)?, r.get::<_, i64>(1)? as usize)))?
            .collect::<std::result::Result<_, _>>()?;
        Ok(v)
    }

    pub fn delete_repeater_source(&self, source: &str) -> Result<usize> {
        Ok(self
            .conn
            .execute("DELETE FROM repeaters WHERE source = ?1", [source])?)
    }

    fn replace_repeaters(&self, source: &str, list: &[Repeater]) -> Result<usize> {
        let tx = self.conn.unchecked_transaction()?;
        tx.execute("DELETE FROM repeaters WHERE source = ?1", [source])?;
        for r in list {
            tx.execute(
                "INSERT INTO repeaters (source, callsign, rx_hz, tx_hz, color_code, city, country, network, mode, tone, lat, lon)
                 VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12)",
                params![source, r.callsign, r.rx_hz, r.tx_hz, r.color_code, r.city, r.country, r.network,
                    r.mode, r.tone, r.lat, r.lon],
            )?;
        }
        tx.commit()?;
        Ok(list.len())
    }

    /// Relais suchen (Rufzeichen, Ort, Land, Netz); nur Frequenzen, die die Geraete koennen.
    pub fn repeaters(&self, query: &str, limit: usize) -> Result<Vec<Repeater>> {
        self.find_repeaters(
            &RepeaterQuery {
                text: query.into(),
                ..Default::default()
            },
            limit,
        )
    }

    /// Relais mit Filter nach Art (FM/DMR) und Umkreis um den eigenen Standort (sortiert nach Entfernung).
    pub fn find_repeaters(&self, q: &RepeaterQuery, limit: usize) -> Result<Vec<Repeater>> {
        let like = format!("%{}%", q.text.trim());
        let fetch = if q.near.is_some() { 50_000 } else { limit };
        let mut st = self.conn.prepare(
            "SELECT source, callsign, rx_hz, tx_hz, color_code, city, country, network, mode, tone, lat, lon
             FROM repeaters
             WHERE (callsign LIKE ?1 OR city LIKE ?1 OR country LIKE ?1 OR network LIKE ?1)
               AND (?2 = '' OR mode = ?2)
               AND ((rx_hz BETWEEN 136000000 AND 174000000) OR (rx_hz BETWEEN 400000000 AND 480000000))
             ORDER BY country, city, callsign LIMIT ?3",
        )?;
        let mut v: Vec<Repeater> = st
            .query_map(params![like, q.mode.trim(), fetch as i64], |r| {
                Ok(Repeater {
                    source: r.get(0)?,
                    callsign: r.get(1)?,
                    rx_hz: r.get(2)?,
                    tx_hz: r.get(3)?,
                    color_code: r.get(4)?,
                    city: r.get(5)?,
                    country: r.get(6)?,
                    network: r.get(7)?,
                    mode: r.get(8)?,
                    tone: r.get(9)?,
                    lat: r.get(10)?,
                    lon: r.get(11)?,
                    distance_km: None,
                })
            })?
            .collect::<std::result::Result<_, _>>()?;
        if let Some(me) = q.near {
            for r in &mut v {
                if let (Some(la), Some(lo)) = (r.lat, r.lon) {
                    r.distance_km = Some(distance_km(me, (la, lo)));
                }
            }
            if q.radius_km > 0.0 {
                v.retain(|r| r.distance_km.is_some_and(|d| d <= q.radius_km));
            }
            v.sort_by(|a, b| {
                a.distance_km
                    .unwrap_or(f64::MAX)
                    .total_cmp(&b.distance_km.unwrap_or(f64::MAX))
            });
            v.truncate(limit);
        }
        Ok(v)
    }

    pub fn repeater_count(&self) -> Result<usize> {
        let n: i64 = self
            .conn
            .query_row("SELECT COUNT(*) FROM repeaters", [], |r| r.get(0))?;
        Ok(n as usize)
    }

    /// DMR-IDs einer Quelle ersetzen. IDs, die in beiden Listen stehen, behalten den Eintrag der
    /// zuletzt importierten Quelle.
    pub fn import_dmr_ids(&self, source: &str, ids: &[DmrId]) -> Result<usize> {
        let tx = self.conn.unchecked_transaction()?;
        tx.execute("DELETE FROM dmr_ids WHERE source = ?1", [source])?;
        {
            let mut st = tx.prepare(
                "INSERT INTO dmr_ids (id, callsign, name, source) VALUES (?1, ?2, ?3, ?4)
                 ON CONFLICT(id) DO UPDATE SET callsign = excluded.callsign, name = excluded.name, source = excluded.source",
            )?;
            for e in ids {
                st.execute(params![e.id, e.callsign, e.name, source])?;
            }
        }
        tx.commit()?;
        Ok(ids.len())
    }

    pub fn id_stats(&self) -> Result<IdStats> {
        let count = |src: Option<&str>| -> Result<usize> {
            let n: i64 = match src {
                Some(s) => self.conn.query_row(
                    "SELECT COUNT(*) FROM dmr_ids WHERE source = ?1",
                    [s],
                    |r| r.get(0),
                )?,
                None => self
                    .conn
                    .query_row("SELECT COUNT(*) FROM dmr_ids", [], |r| r.get(0))?,
            };
            Ok(n as usize)
        };
        Ok(IdStats {
            total: count(None)?,
            freeradioid: count(Some("FreeRadioID"))?,
            radioid: count(Some("RadioID"))?,
            n8schicht: count(Some("N8schicht"))?,
        })
    }

    /// Eine DMR-ID oder ein Rufzeichen nachschlagen.
    pub fn find_ids(&self, query: &str, limit: usize) -> Result<Vec<DmrId>> {
        let q = query.trim().to_uppercase();
        let mut st = self.conn.prepare(
            "SELECT id, callsign, name FROM dmr_ids WHERE CAST(id AS TEXT) = ?1 OR callsign LIKE ?2
             ORDER BY id LIMIT ?3",
        )?;
        let v = st
            .query_map(params![q, format!("{q}%"), limit as i64], |r| {
                Ok(DmrId {
                    id: r.get(0)?,
                    callsign: r.get(1)?,
                    name: r.get(2)?,
                })
            })?
            .collect::<std::result::Result<_, _>>()?;
        Ok(v)
    }

    /// DMR-IDs bestimmter Quellen (leer = alle).
    pub fn dmr_ids_from(&self, sources: &[String]) -> Result<Vec<DmrId>> {
        if sources.is_empty() {
            return self.all_dmr_ids();
        }
        let mut v = self.all_dmr_ids_with_source()?;
        v.retain(|(_, s)| sources.iter().any(|x| x == s));
        Ok(v.into_iter().map(|(d, _)| d).collect())
    }

    fn all_dmr_ids_with_source(&self) -> Result<Vec<(DmrId, String)>> {
        let mut st = self
            .conn
            .prepare("SELECT id, callsign, name, source FROM dmr_ids ORDER BY id")?;
        let v = st
            .query_map([], |r| {
                Ok((
                    DmrId {
                        id: r.get(0)?,
                        callsign: r.get(1)?,
                        name: r.get(2)?,
                    },
                    r.get(3)?,
                ))
            })?
            .collect::<std::result::Result<_, _>>()?;
        Ok(v)
    }

    pub fn all_dmr_ids(&self) -> Result<Vec<DmrId>> {
        let mut st = self
            .conn
            .prepare("SELECT id, callsign, name FROM dmr_ids ORDER BY id")?;
        let v = st
            .query_map([], |r| {
                Ok(DmrId {
                    id: r.get(0)?,
                    callsign: r.get(1)?,
                    name: r.get(2)?,
                })
            })?
            .collect::<std::result::Result<_, _>>()?;
        Ok(v)
    }
}

fn insert_talkgroups(tx: &rusqlite::Transaction, network: &str, json: &str) -> Result<usize> {
    #[derive(Deserialize)]
    struct Simple {
        id: serde_json::Value,
        #[serde(alias = "callsign")]
        name: String,
    }
    #[derive(Deserialize)]
    struct Wrapped {
        results: Vec<Simple>,
    }
    let list: Vec<Simple> = match serde_json::from_str::<Wrapped>(json) {
        Ok(w) => w.results,
        Err(_) => serde_json::from_str(json)?,
    };
    let mut n = 0;
    for t in list {
        let id = match &t.id {
            serde_json::Value::Number(v) => v.as_u64(),
            serde_json::Value::String(s) => s.trim().parse().ok(),
            _ => None,
        };
        let name = t.name.trim();
        if let Some(id) = id.filter(|&i| i > 0 && i <= 16_777_215) {
            if name.is_empty() || name == "N/A" {
                continue;
            }
            tx.execute(
                "INSERT OR REPLACE INTO talkgroups (id, network, name) VALUES (?1, ?2, ?3)",
                params![id as i64, network, name],
            )?;
            n += 1;
        }
    }
    Ok(n)
}

fn parse_mhz(s: &str) -> Option<i64> {
    let v: f64 = s.trim().parse().ok()?;
    Some((v * 1_000_000.0).round() as i64)
}

/// Relaisliste im RadioID-Format lesen.
pub fn parse_repeaters(source: &str, json: &str) -> Result<Vec<Repeater>> {
    #[derive(Deserialize)]
    struct Raw {
        #[serde(default)]
        callsign: String,
        #[serde(default)]
        frequency: serde_json::Value,
        #[serde(default)]
        offset: serde_json::Value,
        #[serde(default)]
        color_code: serde_json::Value,
        #[serde(default)]
        city: String,
        #[serde(default)]
        country: String,
        #[serde(default)]
        ipsc_network: String,
    }
    #[derive(Deserialize)]
    struct List {
        rptrs: Vec<Raw>,
    }
    let as_text = |v: &serde_json::Value| match v {
        serde_json::Value::String(s) => s.clone(),
        serde_json::Value::Number(n) => n.to_string(),
        _ => String::new(),
    };
    let list: List = serde_json::from_str(json)?;
    let mut out = Vec::new();
    for r in list.rptrs {
        let Some(rx) = parse_mhz(&as_text(&r.frequency)) else {
            continue;
        };
        let off = parse_mhz(&as_text(&r.offset)).unwrap_or(0);
        let tx = rx + off;
        if rx <= 0 || tx <= 0 || rx > u32::MAX as i64 || tx > u32::MAX as i64 {
            continue;
        }
        out.push(Repeater {
            source: source.to_string(),
            callsign: r.callsign.trim().to_string(),
            rx_hz: rx as u32,
            tx_hz: tx as u32,
            color_code: as_text(&r.color_code).parse::<u8>().unwrap_or(1).min(15),
            city: r.city.trim().to_string(),
            country: r.country.trim().to_string(),
            network: r.ipsc_network.trim().to_string(),
            mode: "dmr".into(),
            tone: String::new(),
            lat: None,
            lon: None,
            distance_km: None,
        });
    }
    Ok(out)
}

/// Relaisliste von repeatermap.de lesen (`{"repeaters": [{call, mode, rx, tx, lat, lon, qth}]}`).
/// Nur FM und DMR, denn mehr koennen die Geraete nicht.
pub fn parse_repeatermap(json: &str) -> Result<Vec<Repeater>> {
    let v: serde_json::Value = serde_json::from_str(json)?;
    let list = v
        .get("repeaters")
        .and_then(|l| l.as_array())
        .ok_or_else(|| Error::Other("repeatermap.de: unerwartete Antwort".into()))?;
    let num = |x: Option<&serde_json::Value>| -> Option<f64> {
        match x? {
            serde_json::Value::Number(n) => n.as_f64(),
            serde_json::Value::String(s) => s.trim().replace(',', ".").parse().ok(),
            _ => None,
        }
    };
    let text =
        |x: Option<&serde_json::Value>| x.and_then(|s| s.as_str()).unwrap_or("").trim().to_string();
    let mut out = Vec::new();
    for r in list {
        let mode = text(r.get("mode")).to_ascii_lowercase();
        if mode != "fm" && mode != "dmr" {
            continue;
        }
        let (Some(rx), Some(tx)) = (num(r.get("rx")), num(r.get("tx"))) else {
            continue;
        };
        let (rx, tx) = ((rx * 1e6).round() as i64, (tx * 1e6).round() as i64);
        if rx <= 0 || tx <= 0 || rx > u32::MAX as i64 || tx > u32::MAX as i64 {
            continue;
        }
        // Empfangen wird auf der Relais-Ausgabe; in DL liegt die Ausgabe ueber der Eingabe
        let (rx, tx) = if rx < tx && matches!(tx - rx, 600_000 | 7_600_000) {
            (tx, rx)
        } else {
            (rx, tx)
        };
        let tone = n8gd77_core::exchange::normalize_tone(&text(r.get("ctcss")).replace("Hz", ""));
        out.push(Repeater {
            source: "repeatermap.de".into(),
            callsign: text(r.get("call")).to_ascii_uppercase(),
            rx_hz: rx as u32,
            tx_hz: tx as u32,
            color_code: num(r.get("cc")).map(|c| c as u8).unwrap_or(1).min(15),
            city: text(r.get("qth")),
            country: "Germany".into(),
            network: text(r.get("network")),
            mode,
            tone,
            lat: num(r.get("lat")).filter(|v| *v != 0.0),
            lon: num(r.get("lon")).filter(|v| *v != 0.0),
            distance_km: None,
        });
    }
    Ok(out)
}

/// Eigene Relaisliste aus CSV lesen (Spalten werden am Namen erkannt, deutsch oder englisch).
pub fn parse_repeaters_csv(source: &str, csv: &str) -> (Vec<Repeater>, Vec<String>) {
    use n8gd77_core::exchange::{
        column, guess_separator, normalize_tone, parse_freq, split_csv_line,
    };
    let csv = csv.trim_start_matches('\u{feff}');
    let mut lines = csv.lines().filter(|l| !l.trim().is_empty());
    let Some(head) = lines.next() else {
        return (Vec::new(), vec!["Datei ist leer".into()]);
    };
    let sep = guess_separator(head);
    let h = split_csv_line(head, sep);
    let col = |n: &[&str]| column(&h, n);
    let c_call = col(&["rufzeichen", "callsign", "call", "name"]);
    let c_rx = col(&[
        "ausgabe",
        "output",
        "rx",
        "rx mhz",
        "frequency",
        "frequenz",
        "downlink",
    ]);
    let c_tx = col(&["eingabe", "input", "tx", "tx mhz", "uplink"]);
    let c_off = col(&["ablage", "offset", "shift"]);
    let c_tone = col(&["ctcss", "ton", "tone", "subton", "pl"]);
    let c_mode = col(&["art", "mode", "betriebsart", "typ", "type"]);
    let c_city = col(&["ort", "qth", "city", "standort", "location"]);
    let c_country = col(&["land", "country"]);
    let c_cc = col(&["cc", "color code", "colorcode"]);
    let c_lat = col(&["lat", "latitude", "breite"]);
    let c_lon = col(&["lon", "lng", "longitude", "laenge", "länge"]);
    let c_loc = col(&["locator", "loc", "qth-locator"]);
    let c_net = col(&["netz", "network", "netzwerk"]);
    let Some(c_rx) = c_rx else {
        return (
            Vec::new(),
            vec!["Spalte fuer die Ausgabe-/Empfangsfrequenz fehlt".into()],
        );
    };
    let mut out = Vec::new();
    let mut notes = Vec::new();
    for (i, line) in lines.enumerate() {
        let f = split_csv_line(line, sep);
        let get = |c: Option<usize>| c.and_then(|c| f.get(c)).map(|s| s.as_str()).unwrap_or("");
        let Some(rx) = parse_freq(get(Some(c_rx))) else {
            notes.push(format!("Zeile {}: Frequenz fehlt", i + 2));
            continue;
        };
        let tx = parse_freq(get(c_tx)).unwrap_or_else(|| {
            let o = get(c_off).replace(',', ".").parse::<f64>().unwrap_or(0.0);
            let o = if o.abs() < 1000.0 { o * 1e6 } else { o };
            (rx as f64 + o).round().max(0.0) as u32
        });
        let mode_s = get(c_mode).to_ascii_lowercase();
        let digital_other = [
            "c4fm", "ysf", "fusion", "d-star", "dstar", "tetra", "p25", "nxdn", "m17", "dpmr",
        ];
        let mode = if mode_s.contains("dmr") && !mode_s.contains("dpmr") {
            "dmr"
        } else if digital_other.iter().any(|d| mode_s.contains(d)) {
            continue;
        } else if mode_s.is_empty() || mode_s.contains("fm") || mode_s.contains("analog") {
            "fm"
        } else {
            // D-Star, C4FM, TETRA … koennen die Geraete nicht
            continue;
        };
        let num = |s: &str| s.trim().replace(',', ".").parse::<f64>().ok();
        let (mut lat, mut lon) = (num(get(c_lat)), num(get(c_lon)));
        if lat.is_none() {
            if let Some((la, lo)) = locator_to_latlon(get(c_loc)) {
                (lat, lon) = (Some(la), Some(lo));
            }
        }
        out.push(Repeater {
            source: source.to_string(),
            callsign: get(c_call).to_ascii_uppercase(),
            rx_hz: rx,
            tx_hz: tx,
            color_code: get(c_cc).parse::<u8>().unwrap_or(1).min(15),
            city: get(c_city).to_string(),
            country: get(c_country).to_string(),
            network: get(c_net).to_string(),
            mode: mode.into(),
            tone: normalize_tone(get(c_tone)),
            lat,
            lon,
            distance_km: None,
        });
    }
    (out, notes)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn seed_and_roundtrip() {
        let s = Store::open_in_memory().unwrap();
        assert!(s.bands().unwrap().iter().any(|b| b.tx == "pmr446"));
        assert!(
            s.presets()
                .unwrap()
                .iter()
                .filter(|p| p.list == "PMR446 FM")
                .count()
                == 16
        );
        assert!(!s.talkgroups("", 10).unwrap().is_empty());

        let cp = Codeplug {
            callsign: "DL1ABC".into(),
            dmr_id: 2_621_234,
            channels: vec![Channel {
                number: 5,
                name: "PMR 1".into(),
                rx_hz: 446_006_250,
                tx_hz: 446_006_250,
                power: 9,
                timeslot: 1,
                ..Default::default()
            }],
            zones: vec![Zone {
                name: "Frei".into(),
                channels: vec![5],
            }],
            contacts: vec![Contact {
                number: 1,
                name: "Lokal".into(),
                id: 9,
                ..Default::default()
            }],
            rx_groups: vec![RxGroup {
                number: 1,
                name: "G".into(),
                contacts: vec![1],
            }],
        };
        s.save_codeplug(&cp).unwrap();
        assert_eq!(s.load_codeplug().unwrap(), cp);

        // Export begrenzt die Leistung auf PMR446, Import liest es zurueck
        s.set_freifunk_mode(true).unwrap();
        let img = s.export_image().unwrap();
        let back = s.import_image(&img).unwrap();
        assert_eq!(back.channels[0].power, 3);
        assert!(s.freifunk_mode().unwrap());
    }

    #[test]
    fn repeaters_and_ids() {
        let s = Store::open_in_memory().unwrap();
        let json = r#"{"rptrs":[{"callsign":"RL1HX","city":"Nieheim","country":"Germany","frequency":"446.19375","color_code":1,"offset":"+0.000","ipsc_network":"Brandmeister"},
            {"callsign":"DB0XX","city":"Berlin","country":"Germany","frequency":"439.4125","color_code":"1","offset":"-7.600","ipsc_network":"BM"}]}"#;
        assert_eq!(s.import_repeaters("FreeRadioID", json).unwrap(), 2);
        let r = s.repeaters("berlin", 10).unwrap();
        assert_eq!(r[0].tx_hz, 431_812_500);

        let ids =
            n8gd77_core::dmrid::parse_csv("RADIO_ID,CALLSIGN,FIRST_NAME\n2621234,DL1ABC,Daniel\n");
        s.import_dmr_ids("RadioID", &ids).unwrap();
        let ids = n8gd77_core::dmrid::parse_csv("1234567,FR0001,Max\n");
        s.import_dmr_ids("FreeRadioID", &ids).unwrap();
        let st = s.id_stats().unwrap();
        assert_eq!((st.total, st.radioid, st.freeradioid), (2, 1, 1));
        assert_eq!(s.find_ids("dl1", 5).unwrap()[0].id, 2_621_234);
    }

    #[test]
    fn analog_repeaters_lists_and_distance() {
        let s = Store::open_in_memory().unwrap();
        let rm = r#"{"repeaters":[
            {"call":"db0abc","mode":"FM","rx":145.075,"tx":145.675,"lat":52.4,"lon":13.06,"qth":"Potsdam"},
            {"call":"DB0DMR","mode":"DMR","rx":438.4,"tx":430.8,"lat":48.1,"lon":11.6,"qth":"Muenchen"},
            {"call":"DB0DS","mode":"D-STAR","rx":439.5,"tx":431.9}]}"#;
        assert_eq!(s.import_repeatermap(rm).unwrap(), 2);
        let csv = "Rufzeichen;Ausgabe;Ablage;CTCSS;Art;Ort;Locator\nDM0XY;438,825;-7,6;77.0;FM;Berlin;JO62QM\nDB0C4;439,0;-7,6;;C4FM;Ort;JO62\n";
        assert_eq!(s.import_repeaters_csv("Eigene Liste", csv).unwrap().0, 1);
        let fm = s
            .find_repeaters(
                &RepeaterQuery {
                    mode: "fm".into(),
                    ..Default::default()
                },
                50,
            )
            .unwrap();
        assert_eq!(fm.len(), 2);
        let pdm = fm.iter().find(|r| r.callsign == "DB0ABC").unwrap();
        assert_eq!((pdm.rx_hz, pdm.tx_hz), (145_675_000, 145_075_000));
        let xy = fm.iter().find(|r| r.callsign == "DM0XY").unwrap();
        assert_eq!((xy.tx_hz, xy.tone.as_str()), (431_225_000, "77.0"));
        // Umkreis 100 km um Berlin: Muenchen faellt heraus, sortiert nach Entfernung
        let near = s
            .find_repeaters(
                &RepeaterQuery {
                    near: Some((52.52, 13.40)),
                    radius_km: 100.0,
                    ..Default::default()
                },
                50,
            )
            .unwrap();
        assert_eq!(near.len(), 2);
        assert_eq!(near[0].callsign, "DM0XY");
        assert!(near[1].distance_km.unwrap() < 40.0);
        assert_eq!(s.repeater_sources().unwrap().len(), 2);

        // Eigene Frequenzliste
        let p = s.presets().unwrap();
        assert!(p.iter().any(|x| x.list == "70 cm Relais-Raster (FM)"
            && x.rx_hz == 438_650_000
            && x.tx_hz == 431_050_000));
        let mine = vec![p[0].clone()];
        s.save_user_list("Urlaub", &mine).unwrap();
        let p = s.presets().unwrap();
        assert_eq!(p.last().unwrap().list, "Eigene: Urlaub");
        s.delete_user_list("Eigene: Urlaub").unwrap();
        assert!(!s
            .presets()
            .unwrap()
            .iter()
            .any(|x| x.list.starts_with(USER_LIST_PREFIX)));
    }

    #[test]
    fn locator() {
        let (la, lo) = locator_to_latlon("JO62QM").unwrap();
        assert!(
            (la - 52.52).abs() < 0.05 && (lo - 13.375).abs() < 0.05,
            "{la} {lo}"
        );
        assert!(locator_to_latlon("ZZ99").is_none());
    }
}
