//! Serielle CPS-Schnittstelle der OpenGD77-Firmware (USB-CDC).
//!
//! Protokoll laut `firmware/opengd77/source/usb/usb_com.c`:
//! - `R <bereich> <addr:u32 BE> <len:u16 BE>` -> `R <len:u16 BE> <daten>` (max. 32 Bytes)
//! - `W 1 <sektor:u24 BE>` waehlt einen 4-KiB-Flash-Sektor (wird ins RAM gelesen)
//! - `W 2 <addr:u32 BE> <len:u16 BE> <daten>` schreibt in den Sektorpuffer
//! - `W 3` loescht den Sektor und schreibt den Puffer zurueck
//! - `W 4 <addr:u32 BE> <len:u16 BE> <daten>` schreibt direkt ins EEPROM
//! - `C <befehl> ...` Bildschirm-/Steuerbefehle; `-` bedeutet Fehler.

use crate::{
    codeplug::{self, Area, Region},
    Error, Progress, Result,
};
use serialport::{SerialPort, SerialPortType};
use std::time::Duration;

pub const VID: u16 = 0x1FC9;
pub const PID: u16 = 0x0094;
const CHUNK: usize = 32;
const SECTOR: usize = 4096;

#[derive(Clone, Copy)]
#[repr(u8)]
pub enum Access {
    Flash = 1,
    Eeprom = 2,
    McuRom = 5,
    Display = 6,
}

/// Findet die seriellen Schnittstellen von Geraeten mit OpenGD77-Firmware.
pub fn find_ports() -> Result<Vec<String>> {
    Ok(serialport::available_ports()?
        .into_iter()
        .filter(
            |p| matches!(&p.port_type, SerialPortType::UsbPort(u) if u.vid == VID && u.pid == PID),
        )
        .map(|p| p.port_name)
        .collect())
}

pub struct Cps {
    port: Box<dyn SerialPort>,
}

impl Cps {
    pub fn open(port_name: &str) -> Result<Self> {
        let port = serialport::new(port_name, 115_200)
            .timeout(Duration::from_millis(2000))
            .open()?;
        Ok(Self { port })
    }

    /// Oeffnet das erste gefundene Geraet.
    pub fn open_first() -> Result<Self> {
        let name = find_ports()?
            .into_iter()
            .next()
            .ok_or_else(|| Error::NotFound("Kein OpenGD77-Geraet am USB (1fc9:0094)".into()))?;
        Self::open(&name)
    }

    fn exchange(&mut self, cmd: &[u8], resp_len: usize) -> Result<Vec<u8>> {
        self.port.write_all(cmd)?;
        self.port.flush()?;
        let mut first = [0u8; 1];
        self.port.read_exact(&mut first)?;
        if first[0] == b'-' {
            return Err(Error::Protocol(format!(
                "Geraet meldet Fehler bei Befehl '{}'",
                cmd[0] as char
            )));
        }
        let mut rest = vec![0u8; resp_len.saturating_sub(1)];
        self.port.read_exact(&mut rest)?;
        let mut out = vec![first[0]];
        out.extend(rest);
        Ok(out)
    }

    pub fn read(&mut self, access: Access, addr: u32, len: usize) -> Result<Vec<u8>> {
        let len = len.min(CHUNK);
        let mut cmd = vec![b'R', access as u8];
        cmd.extend_from_slice(&addr.to_be_bytes());
        cmd.extend_from_slice(&(len as u16).to_be_bytes());
        let resp = self.exchange(&cmd, 3 + len)?;
        let got = u16::from_be_bytes([resp[1], resp[2]]) as usize;
        if resp[0] != b'R' || got != len {
            return Err(Error::Protocol(format!(
                "Lesen {addr:#x}: unerwartete Antwort"
            )));
        }
        Ok(resp[3..].to_vec())
    }

    fn write_cmd(&mut self, cmd: &[u8]) -> Result<()> {
        let resp = self.exchange(cmd, 2)?;
        if resp[0] != b'W' || resp[1] != cmd[1] {
            return Err(Error::Protocol(format!(
                "Schreiben (W{}) fehlgeschlagen",
                cmd[1]
            )));
        }
        Ok(())
    }

    fn write_eeprom(&mut self, addr: u32, data: &[u8]) -> Result<()> {
        for (i, chunk) in data.chunks(CHUNK).enumerate() {
            let mut cmd = vec![b'W', 4];
            cmd.extend_from_slice(&(addr + (i * CHUNK) as u32).to_be_bytes());
            cmd.extend_from_slice(&(chunk.len() as u16).to_be_bytes());
            cmd.extend_from_slice(chunk);
            self.write_cmd(&cmd)?;
        }
        Ok(())
    }

    /// Schreibt in den SPI-Flash, sektorweise mit Lesen-Aendern-Schreiben im Geraet.
    fn write_flash(
        &mut self,
        addr: u32,
        data: &[u8],
        mut on_bytes: impl FnMut(usize) -> Result<()>,
    ) -> Result<()> {
        let end = addr as usize + data.len();
        let mut pos = addr as usize;
        while pos < end {
            let sector = pos / SECTOR;
            let sector_end = ((sector + 1) * SECTOR).min(end);
            let mut sel = vec![b'W', 1];
            sel.extend_from_slice(&(sector as u32).to_be_bytes()[1..]);
            self.write_cmd(&sel)?;
            while pos < sector_end {
                let n = CHUNK.min(sector_end - pos);
                let off = pos - addr as usize;
                let mut cmd = vec![b'W', 2];
                cmd.extend_from_slice(&(pos as u32).to_be_bytes());
                cmd.extend_from_slice(&(n as u16).to_be_bytes());
                cmd.extend_from_slice(&data[off..off + n]);
                self.write_cmd(&cmd)?;
                pos += n;
                on_bytes(n)?;
            }
            self.write_cmd(&[b'W', 3])?;
        }
        Ok(())
    }

    /// Schreibt die DMR-ID-Datenbank ([`crate::dmrid::build`]) in den Flash und startet neu.
    pub fn write_dmr_ids(&mut self, image: &[u8], progress: &mut dyn Progress) -> Result<()> {
        if image.len() > crate::dmrid::MAX_BYTES || image.get(0..3) != Some(b"ID-") {
            return Err(Error::Protocol(
                "DMR-ID-Datenbank ist ungueltig oder zu gross".into(),
            ));
        }
        let total = image.len();
        let mut done = 0usize;
        self.write_flash(crate::dmrid::FLASH_ADDR, image, |n| {
            done += n;
            progress.update(done as f32 / total as f32, "DMR-IDs werden geschrieben");
            Ok(())
        })?;
        self.save_and_reboot()?;
        Ok(())
    }

    /// Zeigt den CPS-Bildschirm auf dem Geraet an bzw. beendet ihn.
    pub fn show_screen(&mut self, on: bool) -> Result<()> {
        let cmd: &[u8] = if on { &[b'C', 0] } else { &[b'C', 5] };
        self.port.write_all(cmd)?;
        let mut b = [0u8; 1];
        self.port.read_exact(&mut b)?;
        Ok(())
    }

    /// Speichert Einstellungen und startet das Geraet neu (nach dem Schreiben des Codeplugs).
    pub fn save_and_reboot(&mut self) -> Result<()> {
        self.port.write_all(&[b'C', 6, 0])?;
        let mut b = [0u8; 1];
        let _ = self.port.read_exact(&mut b);
        Ok(())
    }

    /// Liest den kompletten Codeplug (128 KiB, Bereiche ausserhalb von [`codeplug::REGIONS`] = 0xFF).
    pub fn read_codeplug(&mut self, progress: &mut dyn Progress) -> Result<Vec<u8>> {
        let mut cp = vec![0xFFu8; codeplug::CODEPLUG_SIZE];
        let total = codeplug::total_bytes();
        let mut done = 0usize;
        for region in codeplug::REGIONS {
            let access = match region.area {
                Area::Eeprom => Access::Eeprom,
                Area::Flash => Access::Flash,
            };
            let mut off = region.file_start;
            while off < region.file_end {
                let n = CHUNK.min(region.file_end - off);
                let data = self.read(access, region.device_addr(off), n)?;
                cp[off..off + n].copy_from_slice(&data);
                off += n;
                done += n;
                progress.update(done as f32 / total as f32, "Codeplug wird gelesen");
            }
        }
        Ok(cp)
    }

    /// Schreibt den kompletten Codeplug.
    pub fn write_codeplug(&mut self, cp: &[u8], progress: &mut dyn Progress) -> Result<()> {
        if cp.len() != codeplug::CODEPLUG_SIZE {
            return Err(Error::Protocol(format!(
                "Codeplug hat {} statt {} Bytes",
                cp.len(),
                codeplug::CODEPLUG_SIZE
            )));
        }
        let total = codeplug::total_bytes();
        let mut done = 0usize;
        for region in codeplug::REGIONS {
            let Region {
                file_start,
                file_end,
                area,
            } = region;
            let data = &cp[file_start..file_end];
            match area {
                Area::Eeprom => {
                    for (i, chunk) in data.chunks(256).enumerate() {
                        let off = file_start + i * 256;
                        self.write_eeprom(region.device_addr(off), chunk)?;
                        done += chunk.len();
                        progress.update(done as f32 / total as f32, "EEPROM wird geschrieben");
                    }
                }
                Area::Flash => {
                    self.write_flash(region.device_addr(file_start), data, |n| {
                        done += n;
                        progress.update(done as f32 / total as f32, "Flash wird geschrieben");
                        Ok(())
                    })?;
                }
            }
        }
        self.save_and_reboot()?;
        Ok(())
    }
}
