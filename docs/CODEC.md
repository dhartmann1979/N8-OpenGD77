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

## RT3S / MD-UV380/390, DM-1701 / RT84 (STM32)

Spender: **TYT MD-9600 Firmware v26.45** (`.bin`, SHA-256 `d8a653307222e576ee416ab6d4704d14758fa71c1b0e826ffd840f26266cf11f`).

| Bereich | Image-Offset | Größe | Leer als |
|---|---|---|---|
| Codec | `0x6937C`–`0xB1F2C` | `0x48BB0` (298 928 Bytes) | `0xFF` |

Der Codec liegt in der Spender-Datei ab Offset `0xC2C7C` und ist mit dem MD-9600-Schlüssel verschlüsselt
(`tytKeyMd9600[(j + 0x6937C % 1024) % 1024]`). Der CPS prüft die Prüfsumme der Spender-Datei und lehnt andere Dateien ab.

## Lokaler Build mit Codec

Die Codec-Dateien sind per `.gitignore` ausgeschlossen und dürfen nie eingecheckt werden. Fehlen sie, erzeugt der Build
Platzhalter. Dateien mit eingesetztem Codec sind nur für den eigenen Gebrauch.
