# OpenN8 DMR Firmware

OpenN8 ist die N8schicht-Fassung von **OpenGD77** – mit derselben Oberfläche auf allen Geräten:

| Gerät | Quelle | Datei im Release |
|---|---|---|
| Radioddity GD-77 | `mk22/` | `OpenN8-GD77-nocodec.bin` |
| Radioddity GD-77S | `mk22/` | `OpenN8-GD77s-nocodec.bin` |
| Baofeng DM-1801 / DM-860 | `mk22/` | `OpenN8-DM1801-nocodec.bin` |
| Baofeng DM-1801A | `mk22/` | `OpenN8-DM1801A-nocodec.bin` |
| Baofeng RD-5R / DM-5R Tier 2 | `mk22/` | `OpenN8-RD5R-nocodec.bin` |
| Retevis RT3S / TYT MD-UV380/390 (5 W) | `stm32/` | `OpenN8-RT3S-nocodec.bin` |
| TYT MD-UV380/390 Plus (10 W) | `stm32/` | `OpenN8-RT3S-10W-nocodec.bin` |
| Baofeng DM-1701 / Retevis RT84 | `stm32/` | `OpenN8-DM1701-nocodec.bin` |

## Was anders ist als im Original

- **N8-Startbild** mit Mond und Schriftzug „OpenN8“; auf RT3S und DM-1701 als Glaskarte im **N8-Farbschema**
  (Nachthimmel `#070b17`, Glasflächen, Akzent `#5ac8fa`). Das Farbschema lässt sich am Gerät weiterhin ändern.
- **Freifunk-Sperre** (fest eingebaut): PMR446 und Freenet nur auf den zugelassenen Kanälen, höchstens 500 mW,
  12,5 kHz, Freenet nur FM. Ist im Codeplug der Freifunk-Modus gesetzt (Marker `FK` an 0xEE), sendet das Gerät nur noch
  auf Freifunk-Kanälen. Empfangen geht überall.
- Info-Bildschirm „OpenN8“, Credits „OpenN8: N8schicht“.

## Codec (Spender-Firmware)

DMR braucht den AMBE-Codec. Er ist **nicht** im Quellcode und **nicht** in den Release-Dateien. Der OpenN8-CPS setzt ihn
beim Flashen lokal ein: für die MK22-Geräte aus der Radioddity **GD-77 Firmware 4.3.6**, für RT3S und DM-1701 aus der
**TYT MD-9600 Firmware v26.45**. Details: [docs/CODEC.md](../../docs/CODEC.md). Ohne Spender läuft OpenN8 nur in FM.

## Bauen

```bash
sudo apt-get install gcc-arm-none-eabi libnewlib-arm-none-eabi
firmware/build-openn8.sh all        # oder mk22, stm32, GD77, RT3S, DM1701 …
```

Ergebnis in `dist/firmware/`.

## Herkunft und Lizenz

Siehe [UPSTREAM.md](../../UPSTREAM.md). Beide Quellstände stehen unter der modifizierten BSD-3-Clause der
OpenGD77-Entwickler mit **Verbot kommerzieller Nutzung** (`license.txt`, `mk22/LICENCE.txt`). Das gilt auch für OpenN8.
