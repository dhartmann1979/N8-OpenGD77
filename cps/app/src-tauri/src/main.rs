//! N8 OpenGD77 CPS – Tauri-Oberflaeche.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use n8gd77_core::{bootloader::Bootloader, codec, codeplug, cps, model::Radio};
use serde::Serialize;
use std::{fs, path::PathBuf};
use tauri::{AppHandle, Emitter};

#[derive(Clone, Serialize)]
struct ProgressEvent {
    fraction: f32,
    message: String,
}

#[derive(Serialize)]
struct DeviceInfo {
    cps_ports: Vec<String>,
    bootloader: Option<String>,
}

#[derive(Serialize)]
struct RadioInfo {
    id: Radio,
    name: &'static str,
    artifact: &'static str,
}

#[derive(Serialize)]
struct CodeplugInfo {
    callsign: String,
    dmr_id: u32,
    size: usize,
}

type CmdResult<T> = Result<T, String>;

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
        Ok(DeviceInfo {
            cps_ports,
            bootloader,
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
        let img = if codec::has_codec(&img) {
            img
        } else {
            let official = official.ok_or("Bitte die offizielle GD-77-Firmware 3.1.1 (.sgl) auswaehlen – daraus wird der Codec lokal eingesetzt.")?;
            let plain = codec::decrypt_official_firmware(&fs::read(official).map_err(err)?).map_err(err)?;
            codec::patch_codec(&img, &plain).map_err(err)?
        };
        let bl = Bootloader::open().map_err(err)?;
        bl.flash(radio, &img, &mut progress(&app)).map_err(err)?;
        Ok(format!("{} erfolgreich geflasht", radio.name()))
    })
    .await
}

#[tauri::command]
async fn read_codeplug(
    app: AppHandle,
    port: Option<String>,
    out: PathBuf,
) -> CmdResult<CodeplugInfo> {
    blocking(move || {
        let mut c = match port {
            Some(p) => cps::Cps::open(&p),
            None => cps::Cps::open_first(),
        }
        .map_err(err)?;
        let cp = c.read_codeplug(&mut progress(&app)).map_err(err)?;
        fs::write(&out, &cp).map_err(err)?;
        Ok(info(&cp))
    })
    .await
}

#[tauri::command]
async fn write_codeplug(app: AppHandle, port: Option<String>, file: PathBuf) -> CmdResult<String> {
    blocking(move || {
        let cp = fs::read(&file).map_err(err)?;
        let mut c = match port {
            Some(p) => cps::Cps::open(&p),
            None => cps::Cps::open_first(),
        }
        .map_err(err)?;
        c.write_codeplug(&cp, &mut progress(&app)).map_err(err)?;
        Ok("Codeplug geschrieben, Geraet startet neu".into())
    })
    .await
}

#[tauri::command]
fn inspect_codeplug(file: PathBuf) -> CmdResult<CodeplugInfo> {
    let cp = fs::read(file).map_err(err)?;
    if cp.len() != codeplug::CODEPLUG_SIZE {
        return Err(format!(
            "Keine Codeplug-Datei (erwartet 128 KiB, gefunden {} Bytes)",
            cp.len()
        ));
    }
    Ok(info(&cp))
}

fn info(cp: &[u8]) -> CodeplugInfo {
    let (callsign, dmr_id) = codeplug::identity(cp).unwrap_or_default();
    CodeplugInfo {
        callsign,
        dmr_id,
        size: cp.len(),
    }
}

fn main() {
    tauri::Builder::default()
        .plugin(tauri_plugin_dialog::init())
        .invoke_handler(tauri::generate_handler![
            radios,
            scan_devices,
            flash_firmware,
            read_codeplug,
            write_codeplug,
            inspect_codeplug
        ])
        .run(tauri::generate_context!())
        .expect("N8 OpenGD77 CPS konnte nicht gestartet werden");
}
