# AMBE-Codec

OpenGD77 nutzt für DMR-Sprache den AMBE+2-Codec aus der offiziellen GD-77-Firmware: **3.1.1** für
N8-OpenGD77, **4.3.6** für die experimentelle N8-OpenGD77-NEXT.
Diese Bytes dürfen wir nicht weitergeben. Deshalb:

1. Die CI baut `N8-OpenGD77-<Gerät>-nocodec.bin`. Die Codec-Bereiche sind mit Nullen gefüllt;
   `firmware/check_nocodec.py` stellt das bei jedem Build sicher.
2. Beim Flashen liest der N8-CPS die offizielle Firmware-Datei, die der Nutzer selbst beim Hersteller
   herunterlädt, entschlüsselt sie lokal und kopiert die Codec-Bereiche in das Image.
3. Erst dann wird das Image für den Bootloader verschlüsselt (SGL) und übertragen.

## Speicherlayout

Image-Basis ist Flash-Adresse `0x4000`. Die Offsets im Image entsprechen denen der entschlüsselten
offiziellen Firmware:

| Bereich | Image-Offset | Flash-Adresse | Größe |
|---|---|---|---|
| Codec-Teil 1 | `0x00400`–`0x04000` | `0x04400` | 15 360 Bytes |
| Codec-Teil 2 | `0x4C000`–`0x77000` | `0x50000` | 176 128 Bytes |

NEXT (Spender 4.3.6, Image 0x78090 Bytes):

| Bereich | Image-Offset | Flash-Adresse | Größe |
|---|---|---|---|
| Codec-Teil 1 | `0x00400`–`0x04400` | `0x04400` | 16 384 Bytes |
| Codec-Teil 2 | `0x50000`–`0x78090` | `0x54000` | 163 984 Bytes |

Die 4.3.6 ist mit der SGL-Schlüsseltabelle ab Position 17611 verschlüsselt. Der CPS erkennt die Version selbst und
prüft die Kennungen `0x0300EA81` (Flash `0x4400`) und `0xD01C2802` (Flash `0x54000`), die auch die Firmware in
`codecIsAvailable()` prüft. Passen Image und Spender nicht zusammen, bricht der CPS ab.

## Lokaler Build mit Codec

Wer selbst baut, kann die beiden Dateien `codec_bin_section_1.bin` und `codec_bin_section_2.bin`
mit `tools/upstream-reference/codec_dat_files_creator.c` aus der offiziellen Firmware erzeugen und nach
`firmware/opengd77/linkerdata/` (bzw. `firmware/opengd77-next/linkerdata/`) legen. Fehlen sie, erzeugt der Build Platzhalter aus Nullen.
Diese Dateien sind per `.gitignore` ausgeschlossen und dürfen nie eingecheckt werden.
