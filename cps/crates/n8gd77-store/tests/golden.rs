//! Erzeugt Seed- und Vergleichsdaten fuer den Dart-Store (cps-dart/packages/n8gd77).
//! Aufruf: `cargo test -p n8gd77-store --test golden -- --ignored`

use n8gd77_store::{seed, Store};
use std::{fs, path::PathBuf};

fn pkg() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../../cps-dart/packages/n8gd77")
}

#[test]
#[ignore]
fn export_seed() {
    let bands: Vec<_> = seed::BANDS
        .iter()
        .map(|(n, f, t, tx, note)| serde_json::json!({"name": n, "from_hz": f, "to_hz": t, "tx": tx, "note": note}))
        .collect();
    let presets: Vec<_> = seed::presets()
        .iter()
        .map(|p| {
            serde_json::json!({"list": p.list, "name": p.name, "rx_hz": p.rx_hz, "tx_hz": p.tx_hz,
            "dmr": p.dmr, "tone": p.tone, "rx_only": p.rx_only, "note": p.note})
        })
        .collect();
    let dir = pkg().join("tool/seed");
    fs::create_dir_all(&dir).unwrap();
    fs::write(
        dir.join("seed.json"),
        serde_json::to_string_pretty(&serde_json::json!({"bands": bands, "presets": presets}))
            .unwrap(),
    )
    .unwrap();
    fs::write(
        dir.join("talkgroups-freeradioid.json"),
        seed::TALKGROUPS_FREERADIOID,
    )
    .unwrap();

    // Vergleich: Parser fuer Relais und Talkgroups
    let s = Store::open_in_memory().unwrap();
    let rm = r#"{"repeaters":[
        {"call":"db0abc","mode":"FM","rx":145.075,"tx":145.675,"lat":52.4,"lon":13.06,"qth":"Potsdam","ctcss":"67.0 Hz"},
        {"call":"DB0DMR","mode":"DMR","rx":"438,4","tx":430.8,"lat":48.1,"lon":11.6,"qth":"Muenchen","cc":3},
        {"call":"DB0DS","mode":"D-STAR","rx":439.5,"tx":431.9}]}"#;
    let csv = "Rufzeichen;Ausgabe;Ablage;CTCSS;Art;Ort;Locator\nDM0XY;438,825;-7,6;77.0;FM;Berlin;JO62QM\nDB0C4;439,0;-7,6;;C4FM;Ort;JO62\nDB0Z;;;;FM;;\n";
    let json = r#"{"rptrs":[{"callsign":"RL1HX","city":"Nieheim","country":"Germany","frequency":"446.19375","color_code":1,"offset":"+0.000","ipsc_network":"Brandmeister"},
        {"callsign":"DB0XX","city":"Berlin","country":"Germany","frequency":439.4125,"color_code":"17","offset":"-7.600","ipsc_network":"BM"}]}"#;
    let g = serde_json::json!({
        "repeatermap": n8gd77_store::parse_repeatermap(rm).unwrap(),
        "csv": n8gd77_store::parse_repeaters_csv("Eigene", csv),
        "radioid": n8gd77_store::parse_repeaters("RadioID", json).unwrap(),
        "locator": n8gd77_store::locator_to_latlon("JO62QM"),
        "talkgroups": s.talkgroups("", 5000).unwrap().len(),
        "presets": s.presets().unwrap().len(),
        "n8schicht": n8gd77_store::net::parse_n8schicht_users(
            r#"{"users":[{"fname":"Daniel","name":"Daniel","callsign":"EGGE01","radio_id":2653379,"id":2653379},
               {"name":"X","callsign":"Y","id":"2651508"},{"callsign":"bad","radio_id":0}]}"#).unwrap()
            .iter().map(|d| (d.id, d.callsign.clone(), d.name.clone())).collect::<Vec<_>>(),
    });
    fs::write(
        pkg().join("test/golden/store.json"),
        serde_json::to_string_pretty(&g).unwrap(),
    )
    .unwrap();
}
