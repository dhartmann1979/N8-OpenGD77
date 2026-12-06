# Herkunft und Lizenzen

## OpenN8 DMR Firmware

OpenN8 bringt die Oberfläche des **N8-GD-88** auf alle Geräte. Die GD-77-Familie läuft mit **OpenGD77** (von Kai Ludwig
DG4KLU, weiterentwickelt von Roger Clark VK3KYY, Daniel Caujolle-Bert F1RMB, Alex DL4LEX, Colin G4EML und vielen
weiteren; RD-5R-Port von EW1ADG), RT3S und DM-1701 mit dem **N8-GD-88** (Fork von RadioFoundry).

### MK22: GD-77, GD-77S, DM-1801, DM-1801A, RD-5R (`firmware/openn8/mk22/`)

- Quelle: <https://github.com/larsks/OpenGD77>, Commit `032641d574559eb33d8f2b18c4d951afc873649a` (03.08.2023), Ordner
  `firmware/` und `lists/` – der letzte veröffentlichte MK22-Quellcode der OpenGD77-Entwickler.
- Lizenz: BSD-3-Clause mit Zusatzklausel 4 „Use of this source code or binary releases for commercial purposes is strictly
  forbidden“, siehe [LICENCE.txt](firmware/openn8/mk22/LICENCE.txt). NXP-SDK-Dateien (`CMSIS/`, `device/`, `drivers/`,
  `usb/`, `board/`) stehen unter BSD-3-Clause (NXP), FreeRTOS unter MIT.
- N8-Änderungen: Makefile für die freie ARM-Toolchain (newlib), DM-1801A-Ziel, Startbild und Info „OpenN8“,
  Freifunk-Sperre (`functions/freifunk.*`, Haken in `trx.c`, `uiTxScreen.c`, `codeplug.c`), nicht initialisierte
  RAM-Puffer nach `.bss`, eigener Ersatz für `atof`, Typfehler in `satellite.h`, Piepton-Warteschleife.
- Seit v0.10.0: N8-GD-88-Oberfläche. `source/n8ui/` ist die Zeichenschicht des N8-GD-88 (`core/ui/gfx.c`, Layout und
  Bildschirme aus `core/ui/ui_screens.c`), **MIT**, Copyright The RadioFoundry Authors und Die N8schicht
  ([LICENSES](firmware/openn8/mk22/source/n8ui/LICENSES)); Schriften Spleen 2.1.0 von Frederic Cambus, **BSD-2-Clause**.
  `source/user_interface/n8Screens.c` verbindet sie mit OpenGD77 (Statusleiste, Startbildschirm, Anruf, Senden, Menüs).

### STM32: RT3S / MD-UV380/390, DM-1701 / RT84 (N8-GD-88)

- Quelle seit v0.10.0: [dhartmann1979/n8-gd-88](https://github.com/dhartmann1979/n8-gd-88), der N8-Fork von
  **RadioFoundry** (The RadioFoundry Authors), Lizenz **MIT**. Der Stand steht in
  [firmware/n8-gd-88.lock](firmware/n8-gd-88.lock); `build-openn8.sh` holt ihn und baut `BOARD=dm1701` bzw.
  `BOARD=mduv380` (`POWER=10w` für die 10-W-Geräte) mit `LTO=1 CONFIG_LANG_ES=n`. Einzige Änderung beim Bauen: der Name
  „OpenN8“ im Startbild und im Info-Text (Herkunft „N8-GD-88/RadioFoundry“ bleibt stehen).
- Bis v0.9.x lief hier OpenGD77 R20260131 (modifizierte BSD-3-Clause); der Stand liegt in der Git-Historie.
- TYT MD-9600 und MD-380/390 werden von OpenN8 nicht angeboten.

OpenN8 ist ein nicht kommerzielles Projekt. Die Copyright-Hinweise bleiben in allen Dateien erhalten. GPL-Code
(z. B. der N8-Vocoder) wird nicht in die Firmware gemischt. MIT-Code von RadioFoundry/N8-GD-88 behält seine
Copyright-Zeilen und Lizenztexte.

## AMBE-Codec

Der DMR-Sprachcodec ist Teil der offiziellen Hersteller-Firmware und urheberrechtlich geschützt. Er ist weder im
Repository noch in Releases enthalten. Siehe [docs/CODEC.md](docs/CODEC.md).

## OpenN8-CPS (`cps-dart/`)

- Neuentwicklung von Die N8schicht in Dart/Flutter, GPL-2.0-or-later ([LICENSE](LICENSE)). Der Upstream-CPS
  (OpenGD77CPS) trägt keine Lizenz und basiert auf dekompiliertem Code des Radioddity-CPS; er wird **nicht** verwendet.
- STM32-Flashen: Containerformat, Ablauf des TYT-DFU-Bootloaders und die XOR-Schlüsseltabellen stammen aus
  [radio_tool](https://github.com/v0l/radio_tool) von Kieran Harkin (v0l), Lizenz **GPL-3.0**. `tyt.dart` und `dfu.dart`
  stehen deshalb unter GPL-3.0-or-later; die ausgelieferten CPS-Programme werden als Ganzes unter **GPL-3.0** weitergegeben.
- Codec-Einbau für RT3S/DM-1701 (`rfcodec.dart`, `rfcodec_data.g.dart`): Port von RadioFoundry
  `tools/rfoundry/rfoundry/stockfw.py` und `codecmap.py` (MIT, The RadioFoundry Authors); die Profile und Codec-Karten
  (nur Adressen und Prüfsummen, keine Codec-Bytes) erzeugt `tools/gen_rfcodec.py` aus dem N8-GD-88-Stand.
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
