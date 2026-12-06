# OpenN8 – N8-Firmware für DM-1701 und RT3S

OpenN8 ist die N8schicht-Fassung von **OpenGD77** für die STM32-Geräte:

| Gerät | Datei im Release |
|---|---|
| Retevis RT3S / TYT MD-UV380/390 (5 W) | `OpenN8-RT3S-nocodec.bin` |
| TYT MD-UV380/390 Plus (10 W) | `OpenN8-RT3S-10W-nocodec.bin` |
| Baofeng DM-1701 / Retevis RT84 | `OpenN8-DM1701-nocodec.bin` |

## Was anders ist als im Original

- **N8-Design**: Standard-Theme in den N8-Farben (Nachthimmel `#070b17`, Glasflächen, Akzent `#5ac8fa`),
  Startbild mit Glaskarte, Mond und Schriftzug "OpenN8". Das Theme lässt sich am Gerät weiterhin ändern.
- **Freifunk-Sperre** (fest eingebaut): PMR446 und Freenet nur auf den zugelassenen Kanälen, höchstens
  500 mW, 12,5 kHz, Freenet nur FM. Ist im Codeplug der Freifunk-Modus gesetzt (Marker `FK` an 0xEE),
  sendet das Gerät nur noch auf Freifunk-Kanälen. Empfangen geht überall.
- Info-Bildschirm zeigt "OpenN8".

## Codec (Spender-Firmware)

DMR braucht den AMBE-Codec. Er ist **nicht** im Quellcode und **nicht** in den Release-Dateien
(Bereich `0x6937C`–`0xB1F2C` des Images ist `0xFF`, geprüft von `firmware/check_nocodec.py`).
Der N8-CPS setzt ihn beim Flashen lokal ein, aus der offiziellen **TYT MD-9600 Firmware v26.45**
(SHA-256 `d8a65330…66cf11f`), die du selbst bei TYT/Retevis herunterlädst. Ohne Spender läuft OpenN8 nur in FM.

## Bauen

```bash
sudo apt-get install gcc-arm-none-eabi libnewlib-arm-none-eabi
firmware/build-openn8.sh all        # oder RT3S, RT3S-10W, DM1701
```

Ergebnis in `dist/firmware/`.

## Herkunft und Lizenz

- Quelle: OpenGD77-Quellstand **R20260131** für MDUV380/DM1701 (OpenGD77-Team, Roger VK3KYY u. a.),
  übernommen über den Spiegel `mangelajo/opengd77-rt3s-experiments` (Stand `5c97d54`, mit Makefile für
  gcc und portablem `codec_cleaner.py`). Container-, Flash- und Loader-Werkzeuge sind entfernt.
- Lizenz: modifizierte BSD-3-Clause mit **Verbot kommerzieller Nutzung** (`license.txt`). Das gilt auch für OpenN8.
  Deshalb wird hier kein GPL-Code (z. B. der N8-Vocoder) hineingemischt.
