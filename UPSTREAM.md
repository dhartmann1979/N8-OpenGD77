# Herkunft und Lizenzen

## Firmware

- Quelle: <https://github.com/open-ham/OpenGD77>, Commit `b843c1f050ebcfdb7aea7fad9182af13bc5ef3e6` (19.05.2022).
  Das ist der letzte öffentlich verfügbare Stand; das Original-Repository von Roger Clark VK3KYY wurde gelöscht.
- Ursprünglich von Kai Ludwig DG4KLU, weiterentwickelt von Roger Clark VK3KYY, Daniel Caujolle-Bert F1RMB,
  Alex DL4LEX, Colin G4EML und vielen weiteren. RD-5R-Port von EW1ADG.
- Lizenz: GNU GPL v2. Die Upstream-`readme.md` ergänzt: „intended for amateur and educational use only.
  Use of this software for commercial purposes is strictly forbidden.“ Wir respektieren diesen Wunsch.
- NXP-SDK-Dateien (`CMSIS/`, `device/`, `drivers/`, `usb/`, `board/`) stehen unter BSD-3-Clause (NXP),
  FreeRTOS unter MIT.
- Neuere OpenGD77-Versionen (inkl. MD-9600, MD-UV380/390, DM-1701) gibt es nur als Binärdateien auf
  opengd77.com. Ihr Quellcode ist nicht öffentlich und daher **nicht** Teil dieses Projekts.

Änderungen gegenüber Upstream sind in der Git-Historie dieses Repositories dokumentiert.

## Firmware NEXT (experimentell)

- Quelle: <https://github.com/larsks/OpenGD77>, Commit `032641d574559eb33d8f2b18c4d951afc873649a` (03.08.2023),
  Ordner `firmware/` und `lists/`. Das ist der letzte veröffentlichte MK22-Quellcode der OpenGD77-Entwickler.
- Lizenz: BSD-3-Clause mit Zusatzklausel 4 „Use of this source code or binary releases for commercial purposes is
  strictly forbidden“, siehe [firmware/opengd77-next/LICENCE.txt](firmware/opengd77-next/LICENCE.txt). Die
  Copyright-Hinweise bleiben in allen Dateien erhalten. N8-OpenGD77 ist ein nicht kommerzielles Projekt.
- N8-Änderungen: Makefile für die freie ARM-Toolchain (newlib), DM-1801A-Ziel, Freifunk-Sperre
  (`functions/freifunk.*`, Haken in `trx.c`, `uiTxScreen.c`, `codeplug.c`), nicht initialisierte RAM-Puffer
  nach `.bss` statt `.data`, eigener Ersatz für `atof`, Typfehler in `satellite.h`, Piepton-Warteschleife.
- Codec-Spender ist die offizielle GD-77-Firmware 4.3.6, siehe [docs/CODEC.md](docs/CODEC.md).

## N8-DMR-RTX

- Quelle: <https://github.com/OpenRTX/OpenRTX>, Commit `95f7c42` (02.12.2026), Ordner `firmware/n8-dmr-rtx/`.
- Lizenz: GPL-3.0-or-later (einzelne Teile unter anderen freien Lizenzen, siehe `firmware/n8-dmr-rtx/LICENSES`).
- Enthält **keinen OpenGD77-Code**. Die beiden OpenRTX-Hilfsskripte von OpenGD77-Autoren (`bin2sgl.py`,
  `gd-77_firmware_loader.py`) wurden entfernt. Die CI prüft das bei jedem Build.
- N8-Änderungen: `openrtx/src/n8/`, `openrtx/include/n8/`, deutsche Texte, mit `N8:` markierte Stellen.
  Details: [firmware/N8-DMR-RTX.md](firmware/N8-DMR-RTX.md).

## AMBE-Codec

Der DMR-Sprachcodec ist Teil der offiziellen Radioddity-Firmware und urheberrechtlich geschützt.
Er ist weder im Repository noch in Releases enthalten. Siehe [docs/CODEC.md](docs/CODEC.md).

## Referenz-Werkzeuge

`tools/upstream-reference/bin2sgl.c` (Kai Ludwig DG4KLU) und `codec_dat_files_creator.c`
(Roger Clark VK3KYY, Daniel F1RMB) stehen unter einer BSD-artigen Lizenz (siehe Dateikopf).

## CPS

### STM32-Flashen (DM-1701, MD-UV380/390, MD-9600, MD-380/390)

- Containerformat, Ablauf des TYT-DFU-Bootloaders und die XOR-Schlüsseltabellen (`cps/crates/n8gd77-core/src/data/tyt/`)
  stammen aus [radio_tool](https://github.com/v0l/radio_tool) von Kieran Harkin (v0l), Stand `69b3303`, Lizenz
  **GPL-3.0**. Die Module `tyt.rs` und `dfu.rs` stehen deshalb unter GPL-3.0-or-later; da der CPS
  GPL-2.0-or-later ist, werden die ausgelieferten CPS-Programme als Ganzes unter **GPL-3.0** weitergegeben.
- Es wird nur Firmware übertragen, die der Nutzer selbst auswählt; Hersteller-Firmware ist nicht enthalten.

### Relaislisten und Austausch

- repeatermap.de: FM- und DMR-Relais über deren API (`/api/v1/repeaters.php`, Kopfzeile `X-API-Token`), nur mit dem eigenen Schlüssel des Nutzers; die
  Daten werden nur lokal gespeichert und nicht mit dem CPS verteilt.
- qdmr-Export: das YAML-Codeplugformat von [qdmr](https://github.com/hmatuschek/qdmr) (Hannes Matuschek DM3MAT,
  GPL-3.0) als Dateiformat; es wird kein qdmr-Code verwendet.
- Relaisraster 2 m/70 cm nach IARU-Region-1-Bandplan.

### Allgemein

Der Upstream-CPS (OpenGD77CPS) trägt keine Lizenz und basiert auf dekompiliertem Code des
offiziellen Radioddity-CPS. Er wird deshalb **nicht** übernommen. Der N8-CPS ist eine Neuentwicklung.

### OpenN8 (STM32: MD-UV380/RT3S, DM-1701/RT84)

- Quelle: OpenGD77-Quellstand **R20260131** für MDUV380/DM1701, vom OpenGD77-Team im Januar 2026 veröffentlicht
  (Roger VK3KYY, Daniel F1RMB, Alex DL4LEX, Colin G4EML u. a.). Übernommen über den Spiegel
  `github.com/mangelajo/opengd77-rt3s-experiments` (Stand `5c97d54`: Quellen unverändert, dazu Makefile für gcc und
  portables `codec_cleaner.py`). Liegt in `firmware/openn8/src`.
- Lizenz: modifizierte BSD-3-Clause mit Verbot kommerzieller Nutzung (`firmware/openn8/license.txt`).
- Kein AMBE-Codec im Repo oder Release. Der N8-CPS setzt ihn lokal aus der offiziellen TYT-MD-9600-Firmware v26.45 ein
  (Verfahren wie im Firmware-Loader des OpenGD77-Teams).
