//! `n8gd77` – Kommandozeile des N8-CPS.

use anyhow::{bail, Context, Result};
use clap::{Parser, Subcommand};
use n8gd77_core::{bootloader::Bootloader, codec, codeplug, cps, dfu, model::Radio, sgl, tyt};
use std::{fs, io::Write, path::PathBuf};

#[derive(Parser)]
#[command(
    name = "n8gd77",
    version,
    about = "N8-CPS fuer OpenGD77 – Die N8schicht"
)]
struct Cli {
    #[command(subcommand)]
    cmd: Cmd,
}

#[derive(Subcommand)]
enum Cmd {
    /// Codec aus der offiziellen GD-77-Firmware lokal in ein N8-Image einsetzen (3.1.1, fuer NEXT 4.3.6)
    Patch {
        /// N8-Image ohne Codec (N8-OpenGD77-<Geraet>-nocodec.bin)
        image: PathBuf,
        /// Offizielle Firmware GD-77 V3.1.1 bzw. V4.3.6 fuer NEXT (.sgl) vom Hersteller
        #[arg(long)]
        official: PathBuf,
        /// Ausgabe (Roh-Image mit Codec, nur fuer den eigenen Gebrauch)
        #[arg(short, long)]
        out: PathBuf,
    },
    /// SGL-Datei fuer den Hersteller-Updater erzeugen
    Sgl {
        image: PathBuf,
        #[arg(short, long)]
        radio: Radio,
        #[arg(short, long)]
        out: PathBuf,
    },
    /// Firmware flashen (Geraet im Bootloader-Modus); setzt den Codec automatisch ein
    Flash {
        image: PathBuf,
        #[arg(short, long)]
        radio: Radio,
        /// Offizielle Firmware, falls das Image noch keinen Codec enthaelt
        #[arg(long)]
        official: Option<PathBuf>,
    },
    /// Firmware auf ein STM32-Geraet flashen (DM-1701, MD-UV380/390, MD-9600, MD-380/390; USB-DFU 0483:df11).
    /// Nimmt einen TYT-Container (.wrapped.bin) oder ein rohes Image ab 0x0800C000.
    FlashStm {
        image: PathBuf,
        /// DM1701, MDUV380, MD9600 oder MD380
        #[arg(short, long)]
        radio: tyt::StmRadio,
    },
    /// Codeplug vom Geraet lesen
    Read {
        #[arg(short, long)]
        out: PathBuf,
        #[arg(long)]
        port: Option<String>,
    },
    /// Codeplug aufs Geraet schreiben
    Write {
        codeplug: PathBuf,
        #[arg(long)]
        port: Option<String>,
    },
    /// Angeschlossene Geraete auflisten
    List,
}

fn bar(fraction: f32, msg: &str) {
    let width = 30;
    let filled = (fraction * width as f32) as usize;
    eprint!(
        "\r[{}{}] {:>3}% {msg:<40}",
        "#".repeat(filled),
        "-".repeat(width - filled),
        (fraction * 100.0) as u32
    );
    let _ = std::io::stderr().flush();
    if fraction >= 1.0 {
        eprintln!();
    }
}

fn load_image_with_codec(image: &PathBuf, official: Option<&PathBuf>) -> Result<Vec<u8>> {
    let img = fs::read(image).with_context(|| format!("{} lesen", image.display()))?;
    if !codec::needs_codec(&img) {
        return Ok(img);
    }
    let Some(official) = official else {
        bail!("Das Image enthaelt keinen Codec. Bitte die offizielle GD-77-Firmware mit --official angeben (3.1.1, fuer NEXT-Images 4.3.6).");
    };
    let off = codec::decrypt_official_firmware(&fs::read(official)?)?;
    Ok(codec::patch_codec(&img, &off)?)
}

fn open_cps(port: Option<String>) -> Result<cps::Cps> {
    Ok(match port {
        Some(p) => cps::Cps::open(&p)?,
        None => cps::Cps::open_first()?,
    })
}

fn main() -> Result<()> {
    match Cli::parse().cmd {
        Cmd::Patch {
            image,
            official,
            out,
        } => {
            let img = load_image_with_codec(&image, Some(&official))?;
            fs::write(&out, img)?;
            eprintln!("Codec eingesetzt: {}", out.display());
            eprintln!("Hinweis: Diese Datei enthaelt Hersteller-Code und darf nicht weitergegeben werden.");
        }
        Cmd::Sgl { image, radio, out } => {
            let img = fs::read(&image)?;
            if codec::needs_codec(&img) {
                eprintln!("Warnung: Image ohne Codec – DMR-Sprache wird nicht funktionieren.");
            }
            fs::write(&out, sgl::build_sgl_file(radio, &img))?;
            eprintln!("SGL erzeugt fuer {}: {}", radio.name(), out.display());
        }
        Cmd::Flash {
            image,
            radio,
            official,
        } => {
            let img = load_image_with_codec(&image, official.as_ref())?;
            let bl = Bootloader::open()?;
            eprintln!("Flashe {} ...", radio.name());
            bl.flash(radio, &img, &mut bar)?;
        }
        Cmd::FlashStm { image, radio } => {
            let fw = tyt::prepare(&fs::read(&image)?, radio)?;
            let mut d = dfu::open()?;
            match d.identify() {
                Ok(m) => eprintln!("Bootloader meldet: {m}"),
                Err(e) => eprintln!("Modellkennung nicht lesbar ({e}), flashe trotzdem"),
            }
            eprintln!(
                "Flashe {} ({} KiB, {}) ...",
                radio.name(),
                fw.len() / 1024,
                if fw.container {
                    "TYT-Container"
                } else {
                    "rohes Image"
                }
            );
            d.flash(&fw, &mut bar)?;
            eprintln!("Fertig. Geraet aus- und wieder einschalten.");
        }
        Cmd::Read { out, port } => {
            let mut c = open_cps(port)?;
            let cp = c.read_codeplug(&mut bar)?;
            if let Some((call, id)) = codeplug::identity(&cp) {
                eprintln!("Rufzeichen {call}, DMR-ID {id}");
            }
            fs::write(&out, cp)?;
        }
        Cmd::Write {
            codeplug: path,
            port,
        } => {
            let cp = fs::read(&path)?;
            open_cps(port)?.write_codeplug(&cp, &mut bar)?;
        }
        Cmd::List => {
            let ports = cps::find_ports()?;
            if ports.is_empty() {
                println!("Kein Geraet mit OpenGD77-Firmware gefunden.");
            }
            for p in ports {
                println!("OpenGD77 an {p}");
            }
            match Bootloader::open() {
                Ok(bl) => match bl.probe()? {
                    Some(r) => println!("Bootloader-Modus: {}", r.name()),
                    None => println!("Bootloader-Modus: unbekanntes Modell"),
                },
                Err(_) => println!("Kein Geraet im Bootloader-Modus."),
            }
        }
    }
    Ok(())
}
