//! Erzeugt Vergleichsdaten fuer den Dart-Kern (cps-dart/packages/n8gd77/test/golden).
//! Aufruf: `cargo test -p n8gd77-core --test golden -- --ignored`

use n8gd77_core::{dmrid, exchange, model::Radio, plug::*, sgl, tyt};
use std::{fs, path::PathBuf};

fn out() -> PathBuf {
    let p = PathBuf::from(env!("CARGO_MANIFEST_DIR"))
        .join("../../../cps-dart/packages/n8gd77/test/golden");
    fs::create_dir_all(&p).unwrap();
    p
}

fn sample() -> Codeplug {
    let mut channels = vec![];
    for (i, (n, name, rx, tx, mode, power, tone)) in [
        (
            1u16,
            "DB0ABC Berlin",
            439_412_500u32,
            431_812_500u32,
            Mode::Dmr,
            9u8,
            "",
        ),
        (2, "2m S20", 145_500_000, 145_500_000, Mode::Fm, 9, "88.5"),
        (3, "PMR 8", 446_093_750, 446_093_750, Mode::Fm, 9, "D023I"),
        (4, "Freenet DMR", 149_025_000, 149_025_000, Mode::Dmr, 2, ""),
        (
            130,
            "Flash Bank 1",
            433_500_000,
            433_500_000,
            Mode::Fm,
            0,
            "67.0",
        ),
        (1024, "Letzter", 438_650_000, 431_050_000, Mode::Fm, 5, ""),
    ]
    .into_iter()
    .enumerate()
    {
        channels.push(Channel {
            number: n,
            name: name.into(),
            rx_hz: rx,
            tx_hz: tx,
            mode,
            power,
            tx_tone: tone.into(),
            rx_tone: if i == 1 {
                "D754N".into()
            } else {
                String::new()
            },
            color_code: (i % 16) as u8,
            timeslot: if i % 2 == 0 { 2 } else { 1 },
            contact: if mode == Mode::Dmr { 1 } else { 0 },
            rx_group: if mode == Mode::Dmr { 1 } else { 0 },
            tot: 15 * i as u16,
            squelch: i as u8,
            wide: i == 1,
            skip_all: i == 2,
            skip_zone: i == 3,
            rx_only: i == 5,
        });
    }
    Codeplug {
        callsign: "DL1ABC".into(),
        dmr_id: 2621234,
        channels,
        zones: vec![
            Zone {
                name: "Relais".into(),
                channels: vec![1, 130],
            },
            Zone {
                name: "Freifunk".into(),
                channels: vec![3, 4],
            },
        ],
        contacts: vec![
            Contact {
                number: 1,
                name: "Deutschland".into(),
                id: 262,
                call_type: CallType::Group,
                timeslot: 0,
            },
            Contact {
                number: 7,
                name: "DL1ABC".into(),
                id: 2621234,
                call_type: CallType::Private,
                timeslot: 2,
            },
        ],
        rx_groups: vec![RxGroup {
            number: 1,
            name: "DL".into(),
            contacts: vec![1],
        }],
    }
}

#[test]
#[ignore]
fn write_golden() {
    let o = out();
    let cp = sample();
    fs::write(
        o.join("codeplug.json"),
        serde_json::to_string_pretty(&cp).unwrap(),
    )
    .unwrap();
    for ff in [false, true] {
        let mut img = blank();
        cp.apply(&mut img, ff).unwrap();
        fs::write(o.join(format!("codeplug_ff{}.g77", ff as u8)), &img).unwrap();
    }
    let image: Vec<u8> = (0..0x1234u32).map(|i| (i * 13 + 7) as u8).collect();
    fs::write(o.join("image.bin"), &image).unwrap();
    for r in Radio::ALL {
        fs::write(
            o.join(format!("sgl_{:?}.sgl", r)),
            sgl::build_sgl_file(r, &image),
        )
        .unwrap();
    }
    let mut plain: Vec<u8> = (0..0x5432u32).map(|i| (i % 251) as u8).collect();
    plain[0..4].copy_from_slice(&0x2002_0000u32.to_le_bytes());
    plain[4..8].copy_from_slice(&0x0800_C1C1u32.to_le_bytes());
    fs::write(o.join("stm_plain.bin"), &plain).unwrap();
    for r in tyt::StmRadio::ALL {
        fs::write(o.join(format!("tyt_{:?}.bin", r)), tyt::wrap(r, &plain)).unwrap();
    }
    let ids = dmrid::parse_csv(
        "RADIO_ID,CALLSIGN,FIRST_NAME\n2621234,dl1abc,Daniel Hans\n1234567,\"N0CALL\",\"Joe, Jr\"\n2653379,EGGE01,Daniel\n",
    );
    fs::write(o.join("dmrid16.bin"), dmrid::build(&ids, 16, &[]).0).unwrap();
    fs::write(o.join("dmrid8.bin"), dmrid::build(&ids, 8, &["262"]).0).unwrap();
    fs::write(o.join("channels.csv"), exchange::channels_to_csv(&cp)).unwrap();
    fs::write(o.join("qdmr.yaml"), exchange::to_qdmr_yaml(&cp, false)).unwrap();
    fs::write(o.join("qdmr_ff.yaml"), exchange::to_qdmr_yaml(&cp, true)).unwrap();
}
