//! Listen aus dem Netz laden: DMR-IDs (FreeRadioID, RadioID), Relais und Talkgroups.

use crate::{Error, Result, Store};

/// DMR-IDs von FreeRadioID.net (enthaelt auch die RadioID-Amateurfunk-IDs).
pub const FREERADIOID_IDS: &str = "https://freeradioid.net/api/subscriber_ids.csv";
/// Amateurfunk-DMR-IDs von RadioID.net.
pub const RADIOID_IDS: &str = "https://database.radioid.net/static/user.csv";
/// Relais und Hotspots von RadioID.net.
pub const RADIOID_REPEATERS: &str = "https://radioid.net/static/rptrs.json";
/// FreeRadioID-Relais und -Talkgroups (N8schicht-Liste).
pub const FREERADIOID_REPEATERS: &str =
    "https://raw.githubusercontent.com/dhartmann1979/n8schicht/main/repeaters.json";
pub const FREERADIOID_TALKGROUPS: &str =
    "https://raw.githubusercontent.com/dhartmann1979/n8schicht/main/talkgroup_ids.json";

const USER_AGENT: &str = concat!("N8-OpenGD77-CPS/", env!("CARGO_PKG_VERSION"));
const LIMIT: u64 = 256 * 1024 * 1024;

/// FM- und DMR-Relais in Deutschland (API-Schluessel auf Anfrage beim Betreiber).
pub const REPEATERMAP: &str = "https://repeatermap.de/api/v1/repeaters.php";

/// Text von einer Adresse laden.
pub fn fetch(url: &str) -> Result<String> {
    fetch_with(url, &[])
}

/// Text laden, mit zusaetzlichen Kopfzeilen (z. B. API-Schluessel).
pub fn fetch_with(url: &str, headers: &[(&str, &str)]) -> Result<String> {
    let mut req = ureq::get(url).header("User-Agent", USER_AGENT);
    for (k, v) in headers {
        req = req.header(*k, *v);
    }
    let mut resp = req
        .config()
        .timeout_connect(Some(std::time::Duration::from_secs(20)))
        .timeout_global(Some(std::time::Duration::from_secs(300)))
        .build()
        .call()
        .map_err(|e| Error::Other(format!("{url}: {e}")))?;
    resp.body_mut()
        .with_config()
        .limit(LIMIT)
        .read_to_string()
        .map_err(|e| Error::Other(format!("{url}: {e}")))
}

/// Ergebnis einer Aktualisierung: (Name der Liste, Anzahl oder Fehlertext).
pub type Report = Vec<(String, std::result::Result<usize, String>)>;

/// Alle Listen aktualisieren. Fehler einer Quelle halten die anderen nicht auf.
pub fn update_all(store: &Store, mut progress: impl FnMut(&str)) -> Report {
    let mut report = Report::new();
    let mut step = |name: &str, f: &dyn Fn() -> Result<usize>| {
        progress(name);
        report.push((name.to_string(), f().map_err(|e| e.to_string())));
    };
    step("DMR-IDs RadioID", &|| {
        let ids = n8gd77_core::dmrid::parse_csv(&fetch(RADIOID_IDS)?);
        store.import_dmr_ids("RadioID", &ids)
    });
    step("DMR-IDs FreeRadioID", &|| {
        let ids = n8gd77_core::dmrid::parse_csv(&fetch(FREERADIOID_IDS)?);
        store.import_dmr_ids("FreeRadioID", &ids)
    });
    step("Relais RadioID", &|| {
        store.import_repeaters("RadioID", &fetch(RADIOID_REPEATERS)?)
    });
    step("Relais FreeRadioID", &|| {
        store.import_repeaters("FreeRadioID", &fetch(FREERADIOID_REPEATERS)?)
    });
    // repeatermap.de (FM- und DMR-Relais in DL) braucht einen eigenen API-Schluessel des Nutzers
    if let Ok(Some(token)) = store.setting("repeatermap_token") {
        if !token.trim().is_empty() {
            step("Relais repeatermap.de (FM + DMR)", &|| {
                store
                    .import_repeatermap(&fetch_with(REPEATERMAP, &[("X-API-Token", token.trim())])?)
            });
        }
    }
    step("Talkgroups FreeRadioID", &|| {
        store.import_talkgroups("FreeRadioID", &fetch(FREERADIOID_TALKGROUPS)?)
    });
    report
}
