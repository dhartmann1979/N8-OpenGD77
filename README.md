# OpenN8 DMR Firmware

![OpenN8-CPS](docs/media/openn8-banner.webp)

**OpenN8 DMR Firmware** ist OpenGD77 im N8-Design für alle unterstützten DMR-Funkgeräte – mit DMR, N8-Startbild,
N8-Farben und fest eingebauter Freifunk-Sperre. Dazu gehört der **OpenN8-CPS** für Windows, macOS, Linux und Android:
Firmware flashen, Codeplug bearbeiten, DMR-IDs und Talkgroups laden. Ein Projekt von **Die N8schicht**.

> [!WARNING]
> Noch nicht auf allen Geräten am echten Funkgerät getestet. Vor dem Flashen den Codeplug sichern.

## Unterstützte Geräte

Alle Geräte bekommen dieselbe OpenN8-Oberfläche.

| Gerät | Datei im Release | Codec-Spender (selbst herunterladen) |
|---|---|---|
| Radioddity GD-77 | `OpenN8-GD77-nocodec.bin` | Radioddity GD-77 Firmware 4.3.6 |
| Radioddity GD-77S | `OpenN8-GD77s-nocodec.bin` | Radioddity GD-77 Firmware 4.3.6 |
| Baofeng DM-1801 / DM-860 | `OpenN8-DM1801-nocodec.bin` | Radioddity GD-77 Firmware 4.3.6 |
| Baofeng DM-1801A | `OpenN8-DM1801A-nocodec.bin` | Radioddity GD-77 Firmware 4.3.6 |
| Baofeng RD-5R / DM-5R Tier 2 | `OpenN8-RD5R-nocodec.bin` | Radioddity GD-77 Firmware 4.3.6 |
| Retevis RT3S, TYT MD-UV380/390 | `OpenN8-RT3S-nocodec.bin` | TYT MD-9600 Firmware v26.45 |
| TYT MD-UV380/390 Plus 10 W | `OpenN8-RT3S-10W-nocodec.bin` | TYT MD-9600 Firmware v26.45 |
| Baofeng DM-1701, Retevis RT84 | `OpenN8-DM1701-nocodec.bin` | TYT MD-9600 Firmware v26.45 |

Die Release-Dateien enthalten **keinen AMBE-Codec**. Der OpenN8-CPS setzt ihn beim Flashen lokal aus der
Hersteller-Firmware ein, die du selbst herunterlädst ([docs/CODEC.md](docs/CODEC.md)). Ohne Spender läuft OpenN8 nur in FM.

TYT MD-9600 und MD-380/390 werden seit v0.9.0 nicht mehr unterstützt: Für sie gibt es keinen baubaren OpenGD77-Quellcode.
Ältere Releases mit OpenRTX und N8-DMR-RTX bleiben unter [Releases](https://github.com/dhartmann1979/OpenN8/releases) erhalten.

## Download

Firmware und OpenN8-CPS gibt es unter [Releases](https://github.com/dhartmann1979/OpenN8/releases):

- `OpenN8-CPS-windows-x64.zip`, `OpenN8-CPS-macos.dmg`, `OpenN8-CPS-linux-x64.tar.gz`, `OpenN8-CPS-android.apk`
- `OpenN8-<Gerät>-nocodec.bin` – der CPS lädt die passende Datei auch selbst aus GitHub.
- `99-openn8.rules` – udev-Regeln für Linux (USB-Zugriff ohne root).

**Handbuch:** [docs/anleitung/de](docs/anleitung/de/README.md)

![OpenN8-CPS: Start](docs/anleitung/de/bilder/openn8-cps-start.webp)

## Was OpenN8 anders macht als OpenGD77

- **N8-Design:** Startbild mit Glaskarte, Mond und Schriftzug „OpenN8“; auf den Farbgeräten (RT3S, DM-1701) ein
  N8-Farbschema (Nachthimmel `#070b17`, Akzent `#5ac8fa`).
- **Freifunk-Sperre:** Ist im Codeplug der Freifunk-Modus gesetzt, sendet das Gerät nur auf PMR446 und Freenet,
  mit höchstens 500 mW und 12,5 kHz. Empfangen geht überall.
- Info-Bildschirm „OpenN8“, Credits „OpenN8: N8schicht“.

## Der OpenN8-CPS kann

- Firmware flashen: GD-77-Familie über USB-HID, RT3S/DM-1701 über den TYT-Bootloader (USB-DFU `0483:df11`), Codec lokal aus dem Spender.
- Codeplug lesen, bearbeiten und schreiben: Kanäle, Zonen, Kontakte, RX-Gruppen – gespeichert in SQLite.
- Einfache Startseite: Frequenzlisten, Talkgroups von Die N8schicht und DMR-IDs (FreeRadioID.net) mit einem Klick; alles Weitere im Expertenmodus.
- Kanaleditor mit Filtern und Mehrfachauswahl, Frequenzlisten (PMR446, Freenet, Simplex, Relaisraster, Satelliten), Relaislisten, CSV- und qdmr-Export.
- **Freifunk-Modus:** senden nur auf PMR446 und Freenet mit höchstens 0,5 W, empfangen überall.

## Aufbau

```
firmware/openn8/mk22/   OpenN8 für GD-77, GD-77S, DM-1801, DM-1801A, RD-5R (OpenGD77 Stand 2023)
firmware/openn8/stm32/  OpenN8 für RT3S/MD-UV380 und DM-1701/RT84 (OpenGD77 R20260131)
firmware/build-openn8.sh  Build aller Geräte (all | mk22 | stm32 | <Gerät>)
firmware/check_nocodec.py Prüft, dass kein Codec im Image steckt
cps-dart/               OpenN8-CPS (Dart/Flutter, SQLite)
docs/                   Handbuch, Codec-Hinweise, Roadmap
```

## Firmware bauen

```sh
sudo apt-get install gcc-arm-none-eabi libnewlib-arm-none-eabi
firmware/build-openn8.sh all     # oder z. B. RT3S, DM1701, GD77
```

Ergebnis: `dist/firmware/OpenN8-<Gerät>-nocodec.bin`.

## Lizenz

- Firmware: modifizierte BSD-3-Clause der OpenGD77-Entwickler mit **Verbot kommerzieller Nutzung**
  ([firmware/openn8/license.txt](firmware/openn8/license.txt), [LICENCE.txt](firmware/openn8/mk22/LICENCE.txt)).
- OpenN8-CPS: GPL-2.0-or-later ([LICENSE](LICENSE)); die STM32-Flashmodule stammen aus radio_tool (GPL-3.0),
  die ausgelieferten CPS-Programme stehen daher als Ganzes unter GPL-3.0.

Details in [UPSTREAM.md](UPSTREAM.md).

## Releases

Jeder Push auf `main` baut Firmware und CPS. Steht in `VERSION` eine neue Versionsnummer, veröffentlicht
die CI automatisch ein GitHub-Release mit allen Dateien; die Notizen kommen aus `CHANGELOG.md`.
