# OpenN8 DMR Firmware

OpenN8 bringt die Oberfläche des **N8-GD-88** auf alle Geräte. RT3S und DM-1701 laufen mit der N8-GD-88-Firmware
selbst (RadioFoundry, MIT; Stand in [`../n8-gd-88.lock`](../n8-gd-88.lock), der Build holt sie), die GD-77-Familie mit
**OpenGD77**, dessen Bildschirme `mk22/source/n8ui` im N8-GD-88-Layout zeichnet:

| Gerät | Quelle | Datei im Release |
|---|---|---|
| Radioddity GD-77 | `mk22/` | `OpenN8-GD77-nocodec.bin` |
| Radioddity GD-77S | `mk22/` | `OpenN8-GD77s-nocodec.bin` |
| Baofeng DM-1801 / DM-860 | `mk22/` | `OpenN8-DM1801-nocodec.bin` |
| Baofeng DM-1801A | `mk22/` | `OpenN8-DM1801A-nocodec.bin` |
| Baofeng RD-5R / DM-5R Tier 2 | `mk22/` | `OpenN8-RD5R-nocodec.bin` |
| Retevis RT3S / TYT MD-UV380/390 (5 W) | N8-GD-88 `mduv380` | `OpenN8-RT3S-nocodec.bin` |
| TYT MD-UV380/390 Plus (10 W) | N8-GD-88 `mduv380`, `POWER=10w` | `OpenN8-RT3S-10W-nocodec.bin` |
| Baofeng DM-1701 / Retevis RT84 | N8-GD-88 `dm1701` | `OpenN8-DM1701-nocodec.bin` |

## Was anders ist als im Original

- **N8-GD-88-Oberfläche:** Statusleiste (RUHE/RX/TX, Betriebsart, Signal, Akku), Startbildschirm (Kanalnummer, Name,
  Sprechziel, Chips, Aktivität, Hinweiszeile), Anruf- und Sendebildschirm, Menüs mit fünf Zeilen und Auswahlbalken.
  Auf der GD-77-Familie mit den Spleen-Schriften 5x8, 6x12 und 8x16 wie das N8-GD-88 auf 128x64-Displays.
  Vorschau am Rechner: `mk22/source/n8ui/preview`.
- **Freifunk-Sperre** (fest eingebaut): PMR446 und Freenet nur auf den zugelassenen Kanälen, höchstens 500 mW,
  12,5 kHz, Freenet nur FM. Ist im Codeplug der Freifunk-Modus gesetzt (Marker `FK` an 0xEE), sendet das Gerät nur noch
  auf Freifunk-Kanälen. Empfangen geht überall.
- Info-Bildschirm „OpenN8“, Credits „OpenN8: N8schicht“.

## Codec (Spender-Firmware)

DMR braucht den AMBE-Codec. Er ist **nicht** im Quellcode und **nicht** in den Release-Dateien. Der OpenN8-CPS setzt ihn
beim Flashen lokal ein: für die MK22-Geräte aus der Radioddity **GD-77 Firmware 4.3.6**, für die DM-1701 aus der
**TYT MD-9600 Firmware v26.45** oder der DM-1701-Firmware, für das RT3S aus der RT3S-/MD-UV380-Firmware. Details: [docs/CODEC.md](../../docs/CODEC.md). Ohne Spender läuft OpenN8 nur in FM.

## Bauen

```bash
sudo apt-get install gcc-arm-none-eabi libnewlib-arm-none-eabi
firmware/build-openn8.sh all        # oder mk22, stm32, GD77, RT3S, DM1701 …
```

Ergebnis in `dist/firmware/`.

## Herkunft und Lizenz

Siehe [UPSTREAM.md](../../UPSTREAM.md). Die GD-77-Familie steht unter der modifizierten BSD-3-Clause der
OpenGD77-Entwickler mit **Verbot kommerzieller Nutzung** (`license.txt`, `mk22/LICENCE.txt`); `mk22/source/n8ui` unter
MIT (RadioFoundry/N8-GD-88), die Schriften unter BSD-2-Clause. RT3S und DM-1701: N8-GD-88/RadioFoundry, MIT.
