// SPDX-License-Identifier: GPL-3.0-or-later
//! Flashen der STM32-Geraete ueber den TYT-Bootloader (USB-DFU `0483:df11`).
//!
//! Ablauf nach radio_tool (v0l, GPL-3.0), der ihn an einem DM-1701 nachgemessen hat:
//! 1. Herstellerbefehl "Firmware-Update" (`91 31`)
//! 2. jeden beruehrten Sektor loeschen (`41` + Adresse), nie den Bootloader
//! 3. je Sektor einmal die Adresse setzen (`21` + Adresse), dann 1-KiB-Bloecke mit
//!    aufsteigender Blocknummer ab 2 – der Bootloader legt Block n an `Adresse + (n-2)*1024`.
//!
//! Wichtig: Wird wie bei dfu-util vor jedem Block die Adresse gesetzt und immer Block 2 gesendet,
//! meldet der DM-1701 Erfolg und startet danach nicht.

use crate::{tyt, Error, Progress, Result};
use std::time::Duration;

pub const VID: u16 = 0x0483;
pub const PID: u16 = 0xDF11;
const BLOCK: usize = 1024;
const SETTLE_ATTEMPTS: usize = 10;

const REQ_DNLOAD: u8 = 0x01;
const REQ_UPLOAD: u8 = 0x02;
const REQ_GETSTATUS: u8 = 0x03;
const REQ_CLRSTATUS: u8 = 0x04;
const REQ_GETSTATE: u8 = 0x05;
const REQ_ABORT: u8 = 0x06;

const ST_IDLE: u8 = 0x02;
const ST_DNBUSY: u8 = 0x04;
const ST_DNIDLE: u8 = 0x05;
const ST_UPIDLE: u8 = 0x09;
const ST_ERROR: u8 = 0x0a;

/// USB-Steuertransfers der DFU-Klasse (Schnittstelle 0). Als Trait, damit der Ablauf ohne
/// Funkgeraet getestet werden kann.
pub trait Control {
    fn out(&mut self, request: u8, value: u16, data: &[u8]) -> Result<()>;
    fn input(&mut self, request: u8, value: u16, len: u16) -> Result<Vec<u8>>;
}

pub struct Dfu<C: Control> {
    c: C,
}

struct Status {
    status: u8,
    poll_ms: u32,
    state: u8,
}

impl<C: Control> Dfu<C> {
    pub fn new(c: C) -> Self {
        Self { c }
    }

    fn state(&mut self) -> Result<u8> {
        self.c
            .input(REQ_GETSTATE, 0, 1)?
            .first()
            .copied()
            .ok_or_else(|| Error::Protocol("DFU: kein Zustand".into()))
    }

    fn status(&mut self) -> Result<Status> {
        let r = self.c.input(REQ_GETSTATUS, 0, 6)?;
        if r.len() < 6 {
            return Err(Error::Protocol("DFU: Status zu kurz".into()));
        }
        Ok(Status {
            status: r[0],
            poll_ms: u32::from(r[1]) | u32::from(r[2]) << 8 | u32::from(r[3]) << 16,
            state: r[4],
        })
    }

    /// Bringt den Bootloader in einen Zustand, in dem ein Transfer beginnen darf.
    fn settle(&mut self, ready: &[u8]) -> Result<()> {
        for _ in 0..SETTLE_ATTEMPTS {
            let s = self.state()?;
            if ready.contains(&s) {
                return Ok(());
            }
            if s == ST_ERROR {
                self.c.out(REQ_CLRSTATUS, 0, &[])?;
            } else {
                self.c.out(REQ_ABORT, 0, &[])?;
            }
        }
        Err(Error::Protocol(
            "DFU: Bootloader wird nicht bereit – Geraet aus- und wieder in den Bootloader-Modus schalten"
                .into(),
        ))
    }

    /// Ein Download inkl. Warten, bis der Bootloader ihn ausgefuehrt hat.
    pub fn download(&mut self, data: &[u8], block: u16) -> Result<()> {
        self.settle(&[ST_IDLE, ST_DNIDLE])?;
        self.c.out(REQ_DNLOAD, block, data)?;
        let s = self.status()?;
        if s.status != 0 || s.state != ST_DNBUSY {
            return Err(Error::Protocol(format!(
                "DFU: Befehl abgelehnt (Status {:#04x}, Zustand {})",
                s.status, s.state
            )));
        }
        if s.poll_ms > 0 {
            std::thread::sleep(Duration::from_millis(u64::from(s.poll_ms.min(10_000))));
        }
        let s = self.status()?;
        if s.status != 0 || s.state != ST_DNIDLE {
            return Err(Error::Protocol(format!(
                "DFU: Befehl nicht abgeschlossen (Status {:#04x}, Zustand {})",
                s.status, s.state
            )));
        }
        Ok(())
    }

    fn command(&mut self, cmd: u8, address: u32) -> Result<()> {
        let mut b = vec![cmd];
        b.extend_from_slice(&address.to_le_bytes());
        self.download(&b, 0)
    }

    /// Liest die Modellkennung aus dem Bootloader (Register 1), z. B. "DM-1701".
    pub fn identify(&mut self) -> Result<String> {
        self.download(&[0xa2, 0x01], 0)?;
        self.settle(&[ST_IDLE, ST_UPIDLE])?;
        let r = self.c.input(REQ_UPLOAD, 0, BLOCK as u16)?;
        let end = r.iter().position(|&b| b == 0).unwrap_or(r.len()).min(32);
        Ok(String::from_utf8_lossy(&r[..end])
            .chars()
            .filter(|c| !c.is_control())
            .collect::<String>()
            .trim()
            .to_string())
    }

    /// Schreibt die vorbereitete Firmware.
    pub fn flash(&mut self, fw: &tyt::Prepared, progress: &mut dyn Progress) -> Result<()> {
        // Alles vorab pruefen, bevor irgendetwas geloescht wird.
        let mut plan = Vec::new();
        for r in &fw.regions {
            if r.address < tyt::FLASH_START
                || u64::from(r.address) + r.data.len() as u64 > u64::from(tyt::FLASH_END)
            {
                return Err(Error::Protocol(
                    "Bereich ausserhalb des Firmware-Flashs".into(),
                ));
            }
            plan.extend(tyt::sectors_for(r.address, r.data.len()));
        }
        plan.sort_unstable();
        plan.dedup();

        progress.update(0.0, "Bootloader vorbereiten");
        self.download(&[0x91, 0x31], 0)?;

        for (i, &(sector, _)) in plan.iter().enumerate() {
            progress.update(
                0.02 + 0.18 * i as f32 / plan.len() as f32,
                &format!("Loesche Sektor {sector:#010x}"),
            );
            self.command(0x41, sector)?;
        }

        let total = fw.len().max(1);
        let mut done = 0usize;
        for r in &fw.regions {
            let end = r.address as u64 + r.data.len() as u64;
            for &(sector, size) in &plan {
                let s = u64::from(sector).max(u64::from(r.address));
                let e = (u64::from(sector) + u64::from(size)).min(end);
                if s >= e {
                    continue;
                }
                let bytes = &r.data
                    [(s - u64::from(r.address)) as usize..(e - u64::from(r.address)) as usize];
                self.command(0x21, s as u32)?;
                for (n, chunk) in bytes.chunks(BLOCK).enumerate() {
                    let block = u16::try_from(n + 2)
                        .map_err(|_| Error::Protocol("zu viele Bloecke je Sektor".into()))?;
                    self.download(chunk, block)?;
                    done += chunk.len();
                    progress.update(
                        0.2 + 0.8 * done as f32 / total as f32,
                        &format!("Schreibe {} / {} KiB", done / 1024, total / 1024),
                    );
                }
            }
        }
        progress.update(1.0, "Fertig – Geraet aus- und wieder einschalten");
        Ok(())
    }
}

#[cfg(feature = "hardware")]
mod usb {
    use super::*;
    use nusb::transfer::{ControlIn, ControlOut, ControlType, Recipient};
    use nusb::MaybeFuture;

    const TIMEOUT: Duration = Duration::from_secs(5);

    pub struct NusbControl {
        iface: nusb::Interface,
    }

    fn usb_err(e: impl std::fmt::Display) -> Error {
        Error::Protocol(format!("USB: {e}"))
    }

    impl NusbControl {
        /// Oeffnet das erste Geraet mit 0483:df11.
        pub fn open() -> Result<Self> {
            let info = nusb::list_devices()
                .wait()
                .map_err(usb_err)?
                .find(|d| d.vendor_id() == VID && d.product_id() == PID)
                .ok_or_else(|| {
                    Error::NotFound("Kein STM32-Geraet im Bootloader-Modus (USB 0483:df11)".into())
                })?;
            let dev = info.open().wait().map_err(|e| {
                Error::Protocol(format!(
                    "USB-Geraet 0483:df11 laesst sich nicht oeffnen ({e}). Linux: udev-Regel des CPS \
                     installiert und Geraet neu angesteckt? Windows: WinUSB-Treiber (Zadig) noetig."
                ))
            })?;
            let iface = dev.detach_and_claim_interface(0).wait().map_err(usb_err)?;
            Ok(Self { iface })
        }
    }

    impl Control for NusbControl {
        fn out(&mut self, request: u8, value: u16, data: &[u8]) -> Result<()> {
            self.iface
                .control_out(
                    ControlOut {
                        control_type: ControlType::Class,
                        recipient: Recipient::Interface,
                        request,
                        value,
                        index: 0,
                        data,
                    },
                    TIMEOUT,
                )
                .wait()
                .map_err(usb_err)
        }

        fn input(&mut self, request: u8, value: u16, len: u16) -> Result<Vec<u8>> {
            self.iface
                .control_in(
                    ControlIn {
                        control_type: ControlType::Class,
                        recipient: Recipient::Interface,
                        request,
                        value,
                        index: 0,
                        length: len,
                    },
                    TIMEOUT,
                )
                .wait()
                .map_err(usb_err)
        }
    }

    /// Oeffnet den STM32-Bootloader.
    pub fn open() -> Result<Dfu<NusbControl>> {
        Ok(Dfu::new(NusbControl::open()?))
    }
}

#[cfg(feature = "hardware")]
pub use usb::{open, NusbControl};

#[cfg(test)]
mod tests {
    use super::*;

    /// Nachgebildeter Bootloader: fuehrt Befehle aus und merkt sich, was im Flash landet.
    #[derive(Default)]
    struct Fake {
        state: u8,
        pointer: u32,
        erased: Vec<u32>,
        flash: std::collections::BTreeMap<u32, u8>,
        commands: Vec<Vec<u8>>,
        pending: Option<(u16, Vec<u8>)>,
    }

    impl Control for Fake {
        fn out(&mut self, request: u8, value: u16, data: &[u8]) -> Result<()> {
            match request {
                REQ_DNLOAD => {
                    self.pending = Some((value, data.to_vec()));
                    self.state = ST_DNBUSY;
                }
                REQ_ABORT | REQ_CLRSTATUS => self.state = ST_IDLE,
                _ => {}
            }
            Ok(())
        }

        fn input(&mut self, request: u8, _value: u16, len: u16) -> Result<Vec<u8>> {
            match request {
                REQ_GETSTATE => Ok(vec![if self.state == 0 { ST_IDLE } else { self.state }]),
                REQ_GETSTATUS => {
                    if let Some((block, data)) = self.pending.take() {
                        if block == 0 {
                            let addr = data
                                .get(1..5)
                                .map(|a| u32::from_le_bytes(a.try_into().unwrap()));
                            match (data[0], addr) {
                                (0x41, Some(a)) => self.erased.push(a),
                                (0x21, Some(a)) => self.pointer = a,
                                _ => {}
                            }
                            self.commands.push(data);
                        } else {
                            let base = self.pointer + (u32::from(block) - 2) * BLOCK as u32;
                            assert!(self
                                .erased
                                .iter()
                                .any(|&s| tyt::sectors_for(base, 1)[0].0 == s));
                            for (i, b) in data.iter().enumerate() {
                                assert!(
                                    self.flash.insert(base + i as u32, *b).is_none(),
                                    "doppelt geschrieben"
                                );
                            }
                        }
                        return Ok(vec![0, 0, 0, 0, ST_DNBUSY, 0]);
                    }
                    self.state = ST_DNIDLE;
                    Ok(vec![0, 0, 0, 0, ST_DNIDLE, 0])
                }
                REQ_UPLOAD => {
                    let mut v = b"DM-1701\0".to_vec();
                    v.resize(len as usize, 0xff);
                    Ok(v)
                }
                _ => Ok(vec![]),
            }
        }
    }

    #[test]
    fn flash_writes_every_byte_once_and_spares_the_bootloader() {
        let mut img: Vec<u8> = (0..0x2_3456).map(|i| (i % 253) as u8).collect();
        img[0..4].copy_from_slice(&0x2002_0000u32.to_le_bytes());
        img[4..8].copy_from_slice(&0x0800_C1C1u32.to_le_bytes());
        let fw = tyt::prepare(&img, tyt::StmRadio::Dm1701).unwrap();
        let mut dfu = Dfu::new(Fake::default());
        let mut last = 0.0;
        dfu.flash(&fw, &mut |f: f32, _: &str| last = f).unwrap();
        assert_eq!(last, 1.0);
        let fake = dfu.c;
        assert_eq!(fake.commands[0], vec![0x91, 0x31]);
        assert_eq!(fake.erased, vec![0x0800_C000, 0x0801_0000, 0x0802_0000]);
        assert!(fake.erased.iter().all(|&a| a >= tyt::FLASH_START));
        assert_eq!(fake.flash.len(), img.len());
        let data = &fw.regions[0].data;
        assert!(fake
            .flash
            .iter()
            .all(|(&a, &b)| data[(a - tyt::FLASH_START) as usize] == b));
    }

    #[test]
    fn identify_reads_the_model() {
        let mut dfu = Dfu::new(Fake::default());
        assert_eq!(dfu.identify().unwrap(), "DM-1701");
    }
}
