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
- **Freifunk-Sperre** (fest eingebaut): PMR446 nur auf den 16 Kanälen mit höchstens 500 mW, Freenet (Vfg. 45/2025) nur
  auf den 6 Kanälen mit höchstens 1 W, jeweils 12,5 kHz, FM oder DMR. Empfangen geht überall.
- **Betriebsart AFU/Freifunk:** im Codeplug an 0xEE (`FK` Freifunk, `AF` AFU), vom OpenN8-CPS gesetzt und am Gerät
  umschaltbar (GD-77-Familie: Optionen > Radio Optionen > Betriebsart; RT3S/DM-1701: Menü). Im Freifunk-Modus sendet das Gerät nur
  auf PMR446/Freenet, auch im VFO. Statusleiste: `AFU` oder `FREI`.
- RT3S/DM-1701: die OpenN8-Änderungen an N8-GD-88 liegen als Patches in [`../n8-gd-88-patches`](../n8-gd-88-patches)
  (Freenet digital, Betriebsart im Codeplug); der Build wendet sie an.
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
