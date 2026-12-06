# AMBE-Codec

OpenN8 nutzt für DMR-Sprache den AMBE+2-Codec aus der offiziellen Hersteller-Firmware. Diese Bytes dürfen wir nicht
weitergeben. Deshalb:

1. Die CI baut `OpenN8-<Gerät>-nocodec.bin`. Die Codec-Bereiche sind leer; `firmware/check_nocodec.py` stellt das bei
   jedem Build sicher.
2. Beim Flashen liest der OpenN8-CPS die offizielle Firmware-Datei, die der Nutzer selbst beim Hersteller herunterlädt,
   entschlüsselt sie lokal und kopiert den Codec in das Image.
3. Erst dann wird das Image für den Bootloader verschlüsselt und übertragen. Nichts davon verlässt den Rechner.

## GD-77, GD-77S, DM-1801, DM-1801A, RD-5R (MK22)

Spender: Radioddity **GD-77 Firmware 4.3.6** (`.sgl`). Image-Basis ist Flash-Adresse `0x4000`.

| Bereich | Image-Offset | Flash-Adresse | Größe | Leer als |
|---|---|---|---|---|
| Codec-Teil 1 | `0x00400`–`0x04400` | `0x04400` | 16 384 Bytes | Nullen |
| Codec-Teil 2 | `0x50000`–`0x78090` | `0x54000` | 163 984 Bytes | Nullen |

Die 4.3.6 ist mit der SGL-Schlüsseltabelle ab Position 17611 verschlüsselt. Der CPS prüft die Kennungen `0x0300EA81`
(Flash `0x4400`) und `0xD01C2802` (Flash `0x54000`), die auch die Firmware in `codecIsAvailable()` prüft.

## RT3S / MD-UV380/390, DM-1701 / RT84 (STM32, N8-GD-88-Basis)

Seit v0.10.0 laufen RT3S und DM-1701 mit der N8-GD-88-Firmware (RadioFoundry). Das Image endet vor Flash-Adresse
`0x080C0000`; die Sektoren 10 und 11 sind für den Codec frei. Der CPS macht beim Flashen genau, was RadioFoundry
`tools/codec_extract.py` macht:

1. Spender-Datei an der SHA-256 erkennen (Profile aus RadioFoundry, `rfcodec_data.g.dart`): für die **DM-1701** die
   **TYT MD-9600** (z. B. v26.45, auch V5-Dateien) oder die **DM-1701-Firmware** (V02.01–V02.06), für das **RT3S** die
   **RT3S-/MD-UV380/390-Firmware** (V18.03–V219.74, auch 10 W, GPS und AES).
2. Code- und Tabellenfenster mit dem Schlüssel des Containers entschlüsseln und gegen die SHA-256 des Profils prüfen.
3. Den Codec nach der Codec-Karte in die Sektoren 10/11 verschieben (Selbstverweise, Tabellenverweise und BL-Sprünge
   umschreiben), das Ergebnis wieder per Prüfsumme prüfen und den Deskriptor an `0x080FFF80` schreiben.

Die Karten enthalten nur Adressen und Prüfsummen. Der Port ist byte-genau gegen die Python-Referenz getestet
(`cps-dart/packages/n8gd77/test/rfcodec_test.dart`, Testdaten aus `tools/gen_rfcodec.py --vectors`).

## Lokaler Build mit Codec

Die Codec-Dateien sind per `.gitignore` ausgeschlossen und dürfen nie eingecheckt werden. Fehlen sie, erzeugt der Build
Platzhalter. Dateien mit eingesetztem Codec sind nur für den eigenen Gebrauch.
