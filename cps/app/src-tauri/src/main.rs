//! N8 OpenGD77 CPS – Tauri-Oberflaeche.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use n8gd77_core::{
    bootloader::Bootloader, codec, cps, dfu, dmrid, freifunk, model::Radio, plug::Codeplug, tyt,
};
use n8gd77_store::{Band, IdStats, Preset, Repeater, RepeaterQuery, Store, Talkgroup};
use serde::Serialize;
use std::{
    collections::BTreeMap,
    fs,
    path::PathBuf,
    sync::{Arc, Mutex},
};
use tauri::{AppHandle, Emitter, Manager, State};

type Db = Arc<Mutex<Store>>;
type CmdResult<T> = Result<T, String>;

#[derive(Clone, Serialize)]
struct ProgressEvent {
    fraction: f32,
    message: String,
}

#[derive(Serialize)]
struct DeviceInfo {
    cps_ports: Vec<String>,
    bootloader: Option<String>,
    /// STM32-Geraet im DFU-Bootloader (0483:df11), mit Modellkennung, falls lesbar.
    dfu: Option<String>,
}

#[derive(Serialize)]
struct StmRadioInfo {
    id: tyt::StmRadio,
    name: &'static str,
    artifact: &'static str,
}

#[derive(Serialize)]
struct RadioInfo {
    id: Radio,
    name: &'static str,
    artifact: &'static str,
}

/// Codeplug fuer die Oberflaeche, mit Hinweisen der Freifunk-Regeln je Kanalnummer.
#[derive(Serialize)]
struct CodeplugView {
    codeplug: Codeplug,
    freifunk: bool,
    has_device_image: bool,
    notes: BTreeMap<u16, Vec<String>>,
    power_levels: Vec<&'static str>,
}

fn err(e: impl std::fmt::Display) -> String {
    e.to_string()
}

fn progress(app: &AppHandle) -> impl FnMut(f32, &str) + '_ {
    move |fraction, message| {
        let _ = app.emit(
            "progress",
            ProgressEvent {
                fraction,
                message: message.to_string(),
            },
        );
    }
}

async fn blocking<T: Send + 'static>(
    f: impl FnOnce() -> CmdResult<T> + Send + 'static,
) -> CmdResult<T> {
    tauri::async_runtime::spawn_blocking(f).await.map_err(err)?
}

fn open_cps(port: Option<String>) -> CmdResult<cps::Cps> {
    match port {
        Some(p) => cps::Cps::open(&p),
        None => cps::Cps::open_first(),
    }
    .map_err(err)
}

fn view(store: &Store) -> CmdResult<CodeplugView> {
    let codeplug = store.load_codeplug().map_err(err)?;
    let freifunk = store.freifunk_mode().map_err(err)?;
    let notes = codeplug
        .channels
        .iter()
        .filter_map(|c| {
            let n = freifunk::notes(c, freifunk);
            (!n.is_empty()).then_some((c.number, n))
        })
        .collect();
    Ok(CodeplugView {
        codeplug,
        freifunk,
        has_device_image: store.has_base_image().map_err(err)?,
        notes,
        power_levels: n8gd77_core::plug::POWER_LEVELS.to_vec(),
    })
}

// ---------------------------------------------------------------- Geraete und Firmware

#[tauri::command]
fn radios() -> Vec<RadioInfo> {
    Radio::ALL
        .into_iter()
        .map(|r| RadioInfo {
            id: r,
            name: r.name(),
            artifact: r.artifact(),
        })
        .collect()
}

#[tauri::command]
async fn scan_devices() -> CmdResult<DeviceInfo> {
    blocking(|| {
        let cps_ports = cps::find_ports().map_err(err)?;
        let bootloader = match Bootloader::open() {
            Ok(bl) => Some(match bl.probe() {
                Ok(Some(r)) => r.name().to_string(),
                Ok(None) => "Unbekanntes Modell".to_string(),
                Err(e) => format!("Antwortet nicht: {e}"),
            }),
            Err(_) => None,
        };
        let dfu = match dfu::open() {
            Ok(mut d) => Some(d.identify().unwrap_or_else(|_| "STM32-DFU".into())),
            Err(n8gd77_core::Error::NotFound(_)) => None,
            Err(e) => Some(format!("STM32-DFU, kein Zugriff: {e}")),
        };
        Ok(DeviceInfo {
            cps_ports,
            bootloader,
            dfu,
        })
    })
    .await
}

#[tauri::command]
async fn flash_firmware(
    app: AppHandle,
    radio: Radio,
    image: PathBuf,
    official: Option<PathBuf>,
) -> CmdResult<String> {
    blocking(move || {
        let img = fs::read(&image).map_err(err)?;
        let img = if !codec::needs_codec(&img) {
            img
        } else {
            let official = official.ok_or("Bitte die offizielle GD-77-Firmware (.sgl) auswaehlen – 3.1.1, fuer NEXT-Images 4.3.6. Daraus wird der Codec lokal eingesetzt.")?;
            let plain = codec::decrypt_official_firmware(&fs::read(official).map_err(err)?)
                .map_err(err)?;
            codec::patch_codec(&img, &plain).map_err(err)?
        };
        let bl = Bootloader::open().map_err(err)?;
        bl.flash(radio, &img, &mut progress(&app)).map_err(err)?;
        Ok(format!("{} erfolgreich geflasht", radio.name()))
    })
    .await
}

#[tauri::command]
fn stm_radios() -> Vec<StmRadioInfo> {
    tyt::StmRadio::ALL
        .into_iter()
        .map(|r| StmRadioInfo {
            id: r,
            name: r.name(),
            artifact: r.artifact(),
        })
        .collect()
}

#[tauri::command]
async fn flash_stm32(app: AppHandle, radio: tyt::StmRadio, image: PathBuf) -> CmdResult<String> {
    blocking(move || {
        let fw = tyt::prepare(&fs::read(&image).map_err(err)?, radio).map_err(err)?;
        let mut d = dfu::open().map_err(err)?;
        d.flash(&fw, &mut progress(&app)).map_err(err)?;
        Ok(format!(
            "{} erfolgreich geflasht – Geraet aus- und wieder einschalten",
            radio.name()
        ))
    })
    .await
}

// ---------------------------------------------------------------- Codeplug

#[tauri::command]
fn get_codeplug(db: State<Db>) -> CmdResult<CodeplugView> {
    let store = db.lock().map_err(err)?;
    view(&store)
}

#[tauri::command]
fn save_codeplug(db: State<Db>, codeplug: Codeplug) -> CmdResult<CodeplugView> {
    let store = db.lock().map_err(err)?;
    store.save_codeplug(&codeplug).map_err(err)?;
    view(&store)
}

#[tauri::command]
fn set_freifunk(db: State<Db>, on: bool) -> CmdResult<CodeplugView> {
    let store = db.lock().map_err(err)?;
    store.set_freifunk_mode(on).map_err(err)?;
    view(&store)
}

/// Liest den Codeplug vom Geraet, legt eine Sicherung ab und uebernimmt ihn in die Datenbank.
#[tauri::command]
async fn read_device(app: AppHandle, db: State<'_, Db>, port: Option<String>) -> CmdResult<String> {
    let db = db.inner().clone();
    blocking(move || {
        let mut c = open_cps(port)?;
        let image = c.read_codeplug(&mut progress(&app)).map_err(err)?;
        let dir = app.path().app_data_dir().map_err(err)?.join("sicherungen");
        fs::create_dir_all(&dir).map_err(err)?;
        let stamp = std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map(|d| d.as_secs())
            .unwrap_or(0);
        let backup = dir.join(format!("codeplug-{stamp}.g77"));
        fs::write(&backup, &image).map_err(err)?;
        db.lock().map_err(err)?.import_image(&image).map_err(err)?;
        Ok(format!("Codeplug gelesen. Sicherung: {}", backup.display()))
    })
    .await
}

/// Schreibt den Codeplug aus der Datenbank aufs Geraet (immer mit den Freifunk-Regeln).
#[tauri::command]
async fn write_device(
    app: AppHandle,
    db: State<'_, Db>,
    port: Option<String>,
) -> CmdResult<String> {
    let db = db.inner().clone();
    blocking(move || {
        let image = db.lock().map_err(err)?.export_image().map_err(err)?;
        let mut c = open_cps(port)?;
        c.write_codeplug(&image, &mut progress(&app)).map_err(err)?;
        Ok("Codeplug geschrieben, Geraet startet neu".into())
    })
    .await
}

#[tauri::command]
fn import_file(db: State<Db>, file: PathBuf) -> CmdResult<CodeplugView> {
    let image = fs::read(file).map_err(err)?;
    let store = db.lock().map_err(err)?;
    store.import_image(&image).map_err(err)?;
    view(&store)
}

#[tauri::command]
fn export_file(db: State<Db>, file: PathBuf) -> CmdResult<String> {
    let image = db.lock().map_err(err)?.export_image().map_err(err)?;
    fs::write(&file, image).map_err(err)?;
    Ok(format!("Gespeichert: {}", file.display()))
}

// ---------------------------------------------------------------- Listen

#[tauri::command]
fn bands(db: State<Db>) -> CmdResult<Vec<Band>> {
    db.lock().map_err(err)?.bands().map_err(err)
}

#[tauri::command]
fn presets(db: State<Db>) -> CmdResult<Vec<Preset>> {
    db.lock().map_err(err)?.presets().map_err(err)
}

#[tauri::command]
fn talkgroups(db: State<Db>, query: String, limit: Option<usize>) -> CmdResult<Vec<Talkgroup>> {
    db.lock()
        .map_err(err)?
        .talkgroups(&query, limit.unwrap_or(300).min(5000))
        .map_err(err)
}

#[tauri::command]
fn repeaters(db: State<Db>, query: String) -> CmdResult<Vec<Repeater>> {
    db.lock().map_err(err)?.repeaters(&query, 300).map_err(err)
}

/// Relais mit Filter (FM/DMR) und Umkreissuche um den eigenen Locator.
#[tauri::command]
fn find_repeaters(
    db: State<Db>,
    mut query: RepeaterQuery,
    locator: String,
) -> CmdResult<Vec<Repeater>> {
    let store = db.lock().map_err(err)?;
    if query.near.is_none() && !locator.trim().is_empty() {
        query.near = Some(
            n8gd77_store::locator_to_latlon(&locator).ok_or("Locator ungueltig, z. B. JO62QM")?,
        );
    }
    store.find_repeaters(&query, 2000).map_err(err)
}

#[tauri::command]
fn repeater_sources(db: State<Db>) -> CmdResult<Vec<(String, usize)>> {
    db.lock().map_err(err)?.repeater_sources().map_err(err)
}

#[tauri::command]
fn delete_repeater_source(db: State<Db>, source: String) -> CmdResult<String> {
    let n = db
        .lock()
        .map_err(err)?
        .delete_repeater_source(&source)
        .map_err(err)?;
    Ok(format!("{n} Relais aus „{source}“ entfernt"))
}

#[tauri::command]
fn import_repeaters_csv(db: State<Db>, file: PathBuf, source: String) -> CmdResult<String> {
    let text = fs::read_to_string(&file).map_err(err)?;
    let source = if source.trim().is_empty() {
        "Eigene Liste".to_string()
    } else {
        source.trim().to_string()
    };
    let (n, notes) = db
        .lock()
        .map_err(err)?
        .import_repeaters_csv(&source, &text)
        .map_err(err)?;
    Ok(format!(
        "{n} Relais als „{source}“ importiert{}",
        if notes.is_empty() {
            String::new()
        } else {
            format!(", {} Zeilen uebersprungen", notes.len())
        }
    ))
}

/// Erlaubte Einstellungen der Oberflaeche.
const UI_SETTINGS: [&str; 5] = [
    "locator",
    "repeatermap_token",
    "use_radioid",
    "id_sources",
    "expert",
];

#[tauri::command]
fn get_settings(db: State<Db>) -> CmdResult<BTreeMap<String, String>> {
    let store = db.lock().map_err(err)?;
    let mut m = BTreeMap::new();
    for k in UI_SETTINGS {
        m.insert(
            k.to_string(),
            store.setting(k).map_err(err)?.unwrap_or_default(),
        );
    }
    Ok(m)
}

#[tauri::command]
fn set_setting(db: State<Db>, key: String, value: String) -> CmdResult<()> {
    if !UI_SETTINGS.contains(&key.as_str()) {
        return Err(format!("Unbekannte Einstellung {key}"));
    }
    db.lock()
        .map_err(err)?
        .set_setting(&key, value.trim())
        .map_err(err)
}

#[tauri::command]
fn save_user_list(db: State<Db>, list: String, items: Vec<Preset>) -> CmdResult<Vec<Preset>> {
    let store = db.lock().map_err(err)?;
    store.save_user_list(&list, &items).map_err(err)?;
    store.presets().map_err(err)
}

#[tauri::command]
fn delete_user_list(db: State<Db>, list: String) -> CmdResult<Vec<Preset>> {
    let store = db.lock().map_err(err)?;
    store.delete_user_list(&list).map_err(err)?;
    store.presets().map_err(err)
}

#[derive(Serialize)]
struct CsvChannels {
    channels: Vec<n8gd77_core::plug::Channel>,
    notes: Vec<String>,
}

/// Kanaele aus einer CSV-Datei lesen (die Oberflaeche nummeriert und fuegt sie ein).
#[tauri::command]
fn read_channels_csv(db: State<Db>, file: PathBuf) -> CmdResult<CsvChannels> {
    let text = fs::read_to_string(&file).map_err(err)?;
    let cp = db.lock().map_err(err)?.load_codeplug().map_err(err)?;
    let (channels, notes) = n8gd77_core::exchange::channels_from_csv(&text, &cp);
    if channels.is_empty() {
        return Err(format!(
            "Keine Kanaele erkannt. {}",
            notes.first().cloned().unwrap_or_default()
        ));
    }
    Ok(CsvChannels { channels, notes })
}

#[tauri::command]
fn export_channels_csv(db: State<Db>, file: PathBuf) -> CmdResult<String> {
    let cp = db.lock().map_err(err)?.load_codeplug().map_err(err)?;
    fs::write(&file, n8gd77_core::exchange::channels_to_csv(&cp)).map_err(err)?;
    Ok(format!(
        "{} Kanaele gespeichert: {}",
        cp.channels.len(),
        file.display()
    ))
}

/// Codeplug fuer qdmr (z. B. RT3S/MD-UV380 mit Hersteller-Firmware), mit Freifunk-Regeln.
#[tauri::command]
fn export_qdmr(db: State<Db>, file: PathBuf) -> CmdResult<String> {
    let store = db.lock().map_err(err)?;
    let cp = store.load_codeplug().map_err(err)?;
    let ff = store.freifunk_mode().map_err(err)?;
    fs::write(&file, n8gd77_core::exchange::to_qdmr_yaml(&cp, ff)).map_err(err)?;
    Ok(format!("qdmr-Codeplug gespeichert: {}", file.display()))
}

#[tauri::command]
fn id_stats(db: State<Db>) -> CmdResult<IdStats> {
    db.lock().map_err(err)?.id_stats().map_err(err)
}

#[tauri::command]
fn find_ids(db: State<Db>, query: String) -> CmdResult<Vec<dmrid::DmrId>> {
    db.lock().map_err(err)?.find_ids(&query, 50).map_err(err)
}

/// Laedt DMR-IDs, Relais und Talkgroups neu aus dem Netz.
#[tauri::command]
async fn update_lists(app: AppHandle, db: State<'_, Db>) -> CmdResult<Vec<(String, String)>> {
    let db = db.inner().clone();
    blocking(move || {
        let store = db.lock().map_err(err)?;
        let steps = 7.0;
        let mut i = 0.0;
        let report = n8gd77_store::net::update_all(&store, |name| {
            let _ = app.emit(
                "progress",
                ProgressEvent {
                    fraction: i / steps,
                    message: format!("{name} wird geladen"),
                },
            );
            i += 1.0;
        });
        Ok(report
            .into_iter()
            .map(|(name, r)| {
                let text = match r {
                    Ok(n) => format!("{n} Eintraege"),
                    Err(e) => format!("Fehler: {e}"),
                };
                (name, text)
            })
            .collect())
    })
    .await
}

/// Schreibt die DMR-IDs aus der Datenbank ins Geraet.
#[tauri::command]
async fn write_dmr_ids(
    app: AppHandle,
    db: State<'_, Db>,
    port: Option<String>,
    text_len: usize,
    prefer: Vec<String>,
    sources: Option<Vec<String>>,
) -> CmdResult<String> {
    let db = db.inner().clone();
    blocking(move || {
        let ids = db
            .lock()
            .map_err(err)?
            .dmr_ids_from(&sources.unwrap_or_default())
            .map_err(err)?;
        if ids.is_empty() {
            return Err(
                "Noch keine DMR-IDs geladen – bitte zuerst die Listen aktualisieren".into(),
            );
        }
        let prefer: Vec<&str> = prefer
            .iter()
            .map(|s| s.trim())
            .filter(|s| !s.is_empty())
            .collect();
        let (image, n) = dmrid::build(&ids, text_len, &prefer);
        let mut c = open_cps(port)?;
        c.write_dmr_ids(&image, &mut progress(&app)).map_err(err)?;
        Ok(format!(
            "{n} von {} DMR-IDs geschrieben, Geraet startet neu",
            ids.len()
        ))
    })
    .await
}

fn main() {
    tauri::Builder::default()
        .plugin(tauri_plugin_dialog::init())
        .setup(|app| {
            let dir = app.path().app_data_dir()?;
            fs::create_dir_all(&dir)?;
            let store = Store::open(&dir.join("n8-opengd77.sqlite"))?;
            app.manage::<Db>(Arc::new(Mutex::new(store)));
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![
            radios,
            scan_devices,
            flash_firmware,
            stm_radios,
            flash_stm32,
            get_codeplug,
            save_codeplug,
            set_freifunk,
            read_device,
            write_device,
            import_file,
            export_file,
            bands,
            presets,
            talkgroups,
            repeaters,
            find_repeaters,
            repeater_sources,
            delete_repeater_source,
            import_repeaters_csv,
            get_settings,
            set_setting,
            save_user_list,
            delete_user_list,
            read_channels_csv,
            export_channels_csv,
            export_qdmr,
            id_stats,
            find_ids,
            update_lists,
            write_dmr_ids
        ])
        .run(tauri::generate_context!())
        .expect("N8 OpenGD77 CPS konnte nicht gestartet werden");
}
