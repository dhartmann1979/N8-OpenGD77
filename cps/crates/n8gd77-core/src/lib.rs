//! Kernbibliothek des N8-CPS fuer OpenGD77-Funkgeraete (MK22-Familie).
//!
//! - [`model`]: unterstuetzte Geraete und ihre Bootloader-Kennungen
//! - [`sgl`]: Ver-/Entschluesselung des SGL-Containers des Hersteller-Bootloaders
//! - [`codec`]: Einsetzen des AMBE-Codecs aus der offiziellen Firmware (lokal beim Nutzer)
//! - [`codeplug`]: Speicherlayout des Codeplugs (EEPROM + SPI-Flash)
//! - [`plug`]: Kanaele, Zonen, Kontakte und RX-Gruppen lesen und schreiben
//! - [`freifunk`]: Sende-Regeln fuer PMR446 und Freenet
//! - [`dmrid`]: DMR-ID-Datenbank fuer das Geraet
//! - [`tyt`] / [`dfu`]: Firmware fuer STM32-Geraete (DM-1701, MD-UV380 …) ueber USB-DFU
//! - [`bootloader`] / [`cps`]: Geraetezugriff (Feature `hardware`)

pub mod codec;
pub mod codeplug;
pub mod dfu;
pub mod dmrid;
pub mod exchange;
pub mod freifunk;
pub mod model;
pub mod plug;
pub mod sgl;
pub mod tyt;

#[cfg(feature = "hardware")]
pub mod bootloader;
#[cfg(feature = "hardware")]
pub mod cps;

/// Gemeinsamer Fehlertyp.
#[derive(Debug, thiserror::Error)]
pub enum Error {
    #[error("Datei ist kein SGL-Container (Kennung 'SGL!' fehlt)")]
    NotSgl,
    #[error("SGL-Container ist beschaedigt: {0}")]
    BadSgl(&'static str),
    #[error("Firmware-Image hat unerwartete Groesse: {0:#x} Bytes")]
    BadImageSize(usize),
    #[error("Offizielle Firmware passt nicht: {0}")]
    WrongOfficialFirmware(&'static str),
    #[error(
        "Codec-Bereiche im Image sind nicht leer – Image wurde bereits gepatcht oder ist fremd"
    )]
    CodecAlreadyPresent,
    #[error("Geraet antwortet nicht wie erwartet: {0}")]
    Protocol(String),
    #[error("Kein Geraet gefunden: {0}")]
    NotFound(String),
    #[error("Ein-/Ausgabefehler: {0}")]
    Io(#[from] std::io::Error),
    #[cfg(feature = "hardware")]
    #[error("USB-HID-Fehler: {0}")]
    Hid(#[from] hidapi::HidError),
    #[cfg(feature = "hardware")]
    #[error("Serieller Fehler: {0}")]
    Serial(#[from] serialport::Error),
}

pub type Result<T> = std::result::Result<T, Error>;

/// Fortschrittsmeldung fuer langlaufende Vorgaenge (0.0 ..= 1.0).
pub trait Progress {
    fn update(&mut self, fraction: f32, message: &str);
}

impl<F: FnMut(f32, &str)> Progress for F {
    fn update(&mut self, fraction: f32, message: &str) {
        self(fraction, message)
    }
}
