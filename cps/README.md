# N8 OpenGD77 CPS

Plattformübergreifender CPS und Firmware-Flasher für OpenGD77 im N8-Design.
Windows, macOS und Linux, jeweils x64 und arm64.

## Aufbau

| Ordner | Inhalt |
|---|---|
| `crates/n8gd77-core` | Kernbibliothek: SGL-Container, Codec-Einbau, Bootloader-Flash (USB-HID für MK22, USB-DFU für STM32), serielle CPS-Schnittstelle, Codeplug-Layout |
| `crates/n8gd77-cli` | Kommandozeile `n8gd77` |
| `app/` | Tauri-Oberfläche (Rust + HTML/CSS im N8-Glasdesign) |
| `packaging/` | udev-Regel für Linux |

## Funktionen

- Codeplug lesen, als `.g77` (128 KiB) speichern und zurückschreiben
- N8-Firmware flashen; der AMBE-Codec wird dabei lokal aus der offiziellen GD-77-Firmware 3.1.1 eingesetzt
- STM32-Geräte (DM-1701, MD-UV380/390, MD-9600, MD-380/390) per USB-DFU flashen: `.wrapped.bin` oder rohes Image
- Kanal-, Zonen-, Kontakt- und RX-Gruppen-Editor; Filter, Sortierung, Mehrfachauswahl
- Frequenz-, Band- und Relaislisten (FM und DMR), eigene Listen, Umkreissuche
- CSV-Import/-Export und qdmr-Export für Geräte mit Herstellerfirmware (z. B. Retevis RT3S)

## Kommandozeile

```sh
n8gd77 list
n8gd77 read -o mein.g77
n8gd77 write mein.g77
n8gd77 flash N8-OpenGD77-GD77-nocodec.bin -r GD77 --official GD-77_V3.1.1.sgl
n8gd77 flash-stm N8-OpenRTX-DM-1701.wrapped.bin -r DM1701
```

## Bauen

```sh
cargo test --workspace
cd app && npm ci && npx tauri build
```

Linux braucht `libudev-dev libwebkit2gtk-4.1-dev libgtk-3-dev librsvg2-dev libxdo-dev`.

## Hinweise

- Das Flash- und Codeplug-Protokoll ist aus der quelloffenen Firmware bzw. dem OpenGD77-FirmwareLoader übernommen,
  aber noch **nicht an echter Hardware getestet**.
- Windows: Der Bootloader nutzt den Standard-HID-Treiber, ein Zadig-Treiber ist nicht nötig.
  Für die serielle Schnittstelle der OpenGD77-Firmware genügt der Windows-CDC-Treiber.
- Linux: `packaging/99-n8-opengd77.rules` nach `/etc/udev/rules.d/` kopieren (das .deb macht das automatisch).
