# N8-OpenGD77

OpenGD77-Firmware und ein plattformübergreifender CPS im N8-Design – ein Projekt von **Die N8schicht**.

> [!WARNING]
> Im Aufbau. Bitte noch nicht auf produktiv genutzte Funkgeräte flashen.

## Unterstützte Geräte

| Gerät | Firmware | Status |
|---|---|---|
| Radioddity GD-77 | OpenGD77 (MK22) | baut in CI |
| Radioddity GD-77S | OpenGD77 (MK22) | baut in CI |
| Baofeng DM-1801 / DM-1801A / DM-860 | OpenGD77 (MK22) | baut in CI |
| Baofeng RD-5R / DM-5R Tier 2 | OpenGD77 (MK22) | baut in CI |
| TYT MD-9600, MD-UV380/390, Baofeng DM-1701 | offen, siehe [Roadmap](docs/ROADMAP.md) | – |

Der öffentlich verfügbare OpenGD77-Quellcode deckt nur die MK22-Geräte ab. Die STM32-Varianten
von OpenGD77 wurden nie als Quellcode veröffentlicht (siehe [UPSTREAM.md](UPSTREAM.md)).

## Aufbau

```
firmware/opengd77/   OpenGD77-Quellcode (GPLv2), Stand open-ham/OpenGD77 @ b843c1f
firmware/build.sh    Build-Skript für alle MK22-Geräte
cps/                 N8-CPS (Phase 2)
tools/               Hilfswerkzeuge und Upstream-Referenzen
docs/                Benutzerhandbuch, Codec-Hinweise, Roadmap
```

## Firmware bauen

Voraussetzung: `arm-none-eabi-gcc` (z. B. `apt install gcc-arm-none-eabi libnewlib-arm-none-eabi`).

```sh
firmware/build.sh            # alle Geräte
firmware/build.sh GD77       # nur ein Gerät
```

Ergebnis: `dist/firmware/N8-OpenGD77-<Gerät>-nocodec.bin`.

Das Image enthält **keinen AMBE-Codec**. Der Codec wird beim Flashen lokal aus der offiziellen
Hersteller-Firmware eingesetzt, siehe [docs/CODEC.md](docs/CODEC.md).

## Lizenz

GPLv2, siehe [LICENSE](LICENSE). Upstream versieht die Firmware zusätzlich mit dem Hinweis
„nur für Amateurfunk und Bildungszwecke, keine kommerzielle Nutzung“. Details in [UPSTREAM.md](UPSTREAM.md).
