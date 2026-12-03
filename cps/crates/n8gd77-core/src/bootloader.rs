//! Firmware-Uebertragung an den Hersteller-Bootloader (USB-HID 15a2:0073).
//!
//! Ablauf nach dem quelloffenen OpenGD77-FirmwareLoader (Roger Clark VK3KYY, Daniel F1RMB):
//! Kennungs-Handshake, Loeschen, dann 32-Byte-Bloecke mit Pruefsumme je KiB.

use crate::{model::Radio, sgl, Error, Progress, Result};
use hidapi::{HidApi, HidDevice};

pub const VID: u16 = 0x15A2;
pub const PID: u16 = 0x0073;
const REPORT_LEN: usize = 42;
const TIMEOUT_MS: i32 = 5000;
const OK: &[u8] = &[0x41];

pub struct Bootloader {
    dev: HidDevice,
}

impl Bootloader {
    /// Oeffnet das erste Geraet im Bootloader-Modus (beide Seitentasten beim Einschalten gedrueckt).
    pub fn open() -> Result<Self> {
        let api = HidApi::new()?;
        let dev = api.open(VID, PID).map_err(|_| {
            Error::NotFound("Kein Funkgeraet im Bootloader-Modus (USB 15a2:0073)".into())
        })?;
        Ok(Self { dev })
    }

    fn transfer(&self, cmd: &[u8]) -> Result<Vec<u8>> {
        let mut buf = vec![0u8; REPORT_LEN];
        buf[0] = 1; // Report-ID
        buf[2] = (cmd.len() & 0xFF) as u8;
        buf[3] = (cmd.len() >> 8) as u8;
        buf[4..4 + cmd.len()].copy_from_slice(cmd);
        self.dev.write(&buf)?;
        let mut resp = vec![0u8; REPORT_LEN];
        let n = self.dev.read_timeout(&mut resp, TIMEOUT_MS)?;
        if n < 4 {
            return Err(Error::Protocol("keine Antwort vom Bootloader".into()));
        }
        Ok(resp[4..n].to_vec())
    }

    fn expect(&self, cmd: &[u8], want: &[u8], step: &str) -> Result<()> {
        let got = self.transfer(cmd)?;
        let ok = got.len() >= want.len()
            && got[..want.len()] == *want
            && got[want.len()..].iter().all(|&b| b == 0);
        if ok {
            Ok(())
        } else {
            Err(Error::Protocol(format!(
                "{step}: unerwartete Antwort {:02X?}",
                &got[..got.len().min(8)]
            )))
        }
    }

    /// Fragt die Geraetekennung ab (GD-77S und RD-5R melden beide DV02).
    pub fn probe(&self) -> Result<Option<Radio>> {
        self.expect(b"DOWNLOAD", b"#UPDATE?", "DOWNLOAD")?;
        self.expect(b"A", OK, "ACK")?;
        let resp = self.transfer(&[0xFF; 8])?;
        Ok(Radio::from_tag(&resp))
    }

    /// Ueberträgt ein **fertig gepatchtes** Roh-Image (mit Codec) auf das Geraet.
    pub fn flash(&self, radio: Radio, image: &[u8], progress: &mut dyn Progress) -> Result<()> {
        let ids = radio.ids();
        let payload = sgl::encrypt_payload(radio, image);

        progress.update(0.0, "Handshake mit dem Bootloader");
        self.expect(b"DOWNLOAD", b"#UPDATE?", "DOWNLOAD")?;
        self.expect(b"A", OK, "ACK")?;
        let mut key_cmd = ids.model_tag.to_vec();
        key_cmd.extend_from_slice(&ids.encode_key);
        self.expect(&key_cmd, ids.model_tag, "Schluessel")?;
        self.expect(b"F-PROG\xff\xff", OK, "F-PROG")?;
        self.expect(ids.modem1, OK, "Modell 1")?;
        self.expect(ids.modem2, OK, "Modell 2")?;
        self.expect(b"V1.00.01", OK, "Version")?;
        progress.update(0.02, "Flash wird geloescht");
        self.expect(b"F-ERASE\xff", OK, "F-ERASE")?;
        self.expect(b"A", OK, "ACK nach Loeschen")?;
        self.expect(b"PROGRAM\x0f", OK, "PROGRAM")?;

        const CHUNK: usize = 0x20;
        const BLOCK: usize = 0x400;
        let len = payload.len();
        let mut addr = 0usize;
        let mut block_start = 0usize;
        while addr < len {
            if addr.is_multiple_of(BLOCK) {
                block_start = addr;
            }
            let n = CHUNK.min(len - addr);
            let mut cmd = Vec::with_capacity(6 + n);
            cmd.extend_from_slice(&(addr as u32).to_be_bytes());
            cmd.extend_from_slice(&(n as u16).to_be_bytes());
            cmd.extend_from_slice(&payload[addr..addr + n]);
            self.expect(&cmd, OK, "Datenblock")?;
            addr += n;
            if addr.is_multiple_of(BLOCK) || addr == len {
                let sum: u32 = payload[block_start..addr]
                    .iter()
                    .map(|&b| b as u32)
                    .fold(0u32, u32::wrapping_add);
                let mut cs = b"END\xff".to_vec();
                cs.extend_from_slice(&sum.to_le_bytes());
                self.expect(&cs, OK, "Pruefsumme")?;
                progress.update(
                    0.03 + 0.97 * addr as f32 / len as f32,
                    "Firmware wird uebertragen",
                );
            }
        }
        progress.update(1.0, "Fertig – Geraet startet neu");
        Ok(())
    }
}
