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

## AMBE-Codec

Der DMR-Sprachcodec ist Teil der offiziellen Radioddity-Firmware und urheberrechtlich geschützt.
Er ist weder im Repository noch in Releases enthalten. Siehe [docs/CODEC.md](docs/CODEC.md).

## Referenz-Werkzeuge

`tools/upstream-reference/bin2sgl.c` (Kai Ludwig DG4KLU) und `codec_dat_files_creator.c`
(Roger Clark VK3KYY, Daniel F1RMB) stehen unter einer BSD-artigen Lizenz (siehe Dateikopf).

## CPS

Der Upstream-CPS (OpenGD77CPS) trägt keine Lizenz und basiert auf dekompiliertem Code des
offiziellen Radioddity-CPS. Er wird deshalb **nicht** übernommen. Der N8-CPS ist eine Neuentwicklung.
