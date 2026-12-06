# Herkunft und Lizenzen

## OpenN8 DMR Firmware

OpenN8 ist die N8schicht-Fassung von **OpenGD77**. OpenGD77 stammt von Kai Ludwig DG4KLU, weiterentwickelt von
Roger Clark VK3KYY, Daniel Caujolle-Bert F1RMB, Alex DL4LEX, Colin G4EML und vielen weiteren; RD-5R-Port von EW1ADG.

### MK22: GD-77, GD-77S, DM-1801, DM-1801A, RD-5R (`firmware/openn8/mk22/`)

- Quelle: <https://github.com/larsks/OpenGD77>, Commit `032641d574559eb33d8f2b18c4d951afc873649a` (03.08.2023), Ordner
  `firmware/` und `lists/` – der letzte veröffentlichte MK22-Quellcode der OpenGD77-Entwickler.
- Lizenz: BSD-3-Clause mit Zusatzklausel 4 „Use of this source code or binary releases for commercial purposes is strictly
  forbidden“, siehe [LICENCE.txt](firmware/openn8/mk22/LICENCE.txt). NXP-SDK-Dateien (`CMSIS/`, `device/`, `drivers/`,
  `usb/`, `board/`) stehen unter BSD-3-Clause (NXP), FreeRTOS unter MIT.
- N8-Änderungen: Makefile für die freie ARM-Toolchain (newlib), DM-1801A-Ziel, Startbild und Info „OpenN8“,
  Freifunk-Sperre (`functions/freifunk.*`, Haken in `trx.c`, `uiTxScreen.c`, `codeplug.c`), nicht initialisierte
  RAM-Puffer nach `.bss`, eigener Ersatz für `atof`, Typfehler in `satellite.h`, Piepton-Warteschleife.

### STM32: RT3S / MD-UV380/390, DM-1701 / RT84 (`firmware/openn8/stm32/`)

- Quelle: OpenGD77-Quellstand **R20260131** für MDUV380/DM1701, vom OpenGD77-Team im Januar 2026 veröffentlicht.
  Übernommen über den Spiegel `github.com/mangelajo/opengd77-rt3s-experiments` (Stand `5c97d54`: Quellen unverändert,
  dazu Makefile für gcc und portables `codec_cleaner.py`). Container-, Flash- und Loader-Werkzeuge sind entfernt.
- Lizenz: modifizierte BSD-3-Clause mit Verbot kommerzieller Nutzung ([license.txt](firmware/openn8/license.txt)).
- N8-Änderungen: N8-Farbschema (`HX8353E_display.c`), N8-Startbild (`uiSplashScreen.c`), Info „OpenN8“,
  Freifunk-Sperre (`functions/freifunk.*`, `trx.c`, `uiTxScreen.c`, `codeplug.c`).
- TYT MD-9600, MD-380/390 und MD-2017 bauen mit diesem Quellstand nicht (fehlende Treiber) und werden daher nicht unterstützt.

OpenN8 ist ein nicht kommerzielles Projekt. Die Copyright-Hinweise bleiben in allen Dateien erhalten. GPL-Code
(z. B. der N8-Vocoder) wird nicht in die Firmware gemischt.

## AMBE-Codec

Der DMR-Sprachcodec ist Teil der offiziellen Hersteller-Firmware und urheberrechtlich geschützt. Er ist weder im
Repository noch in Releases enthalten. Siehe [docs/CODEC.md](docs/CODEC.md).

## OpenN8-CPS (`cps-dart/`)

- Neuentwicklung von Die N8schicht in Dart/Flutter, GPL-2.0-or-later ([LICENSE](LICENSE)). Der Upstream-CPS
  (OpenGD77CPS) trägt keine Lizenz und basiert auf dekompiliertem Code des Radioddity-CPS; er wird **nicht** verwendet.
- STM32-Flashen: Containerformat, Ablauf des TYT-DFU-Bootloaders und die XOR-Schlüsseltabellen stammen aus
  [radio_tool](https://github.com/v0l/radio_tool) von Kieran Harkin (v0l), Lizenz **GPL-3.0**. `tyt.dart` und `dfu.dart`
  stehen deshalb unter GPL-3.0-or-later; die ausgelieferten CPS-Programme werden als Ganzes unter **GPL-3.0** weitergegeben.
- hidapi (`cps-dart/third_party/hidapi`) unter seiner eigenen Lizenz (BSD/GPL-3/HIDAPI, siehe dort).
- repeatermap.de: FM- und DMR-Relais über deren API, nur mit dem eigenen Schlüssel des Nutzers; Daten bleiben lokal.
- qdmr-Export: das YAML-Codeplugformat von [qdmr](https://github.com/hmatuschek/qdmr) (Hannes Matuschek DM3MAT) als
  Dateiformat; es wird kein qdmr-Code verwendet.
- DMR-IDs: FreeRadioID.net, Die N8schicht, optional RadioID.net. Talkgroups: Die N8schicht `talkgroup_ids.json`.
- Es wird nur Firmware übertragen, die der Nutzer selbst auswählt oder aus diesem Repository lädt; Hersteller-Firmware ist
  nicht enthalten.

## Frühere Linien

Bis v0.8.0 enthielt das Repository zusätzlich OpenGD77 Stand 2022 (GPLv2, open-ham), OpenRTX (GPLv3), die eigene
Firmware N8-DMR-RTX (GPLv3) und einen CPS in Rust/Tauri. Sie sind in der Git-Historie und in den alten Releases erhalten.
