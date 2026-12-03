# OpenRTX für die STM32-Geräte

Für TYT MD-UV380/390, TYT MD-9600, Baofeng DM-1701 und TYT MD-380/390 gibt es keinen öffentlichen
OpenGD77-Quellcode. Diese Geräte bekommen deshalb [OpenRTX](https://github.com/OpenRTX/OpenRTX)
(GPLv3), eingebunden als Git-Submodul unter `firmware/openrtx`, festgenagelt auf Release **v0.4.5**.

## Wichtig: Funktionsumfang

OpenRTX unterstützt derzeit **FM (analog) und M17**, aber **kein DMR**. Auf diesen Geräten gibt es
mit OpenRTX also keinen DMR-Betrieb. Wer DMR auf MD-UV380/390, MD-9600 oder DM-1701 braucht, muss
bei der Hersteller-Firmware (oder der geschlossenen OpenGD77-Binärversion) bleiben.

## Bauen

OpenRTX braucht die Miosix-Toolchain (`arm-miosix-eabi-gcc`), `meson` und `radio_tool`.
Am einfachsten im offiziellen Container:

```sh
git submodule update --init
docker run --rm -v "$PWD":/w -w /w ghcr.io/openrtx/openrtx-devcontainer:latest firmware/build-openrtx.sh all
```

Ergebnis in `dist/firmware/`:

| Datei | Zweck |
|---|---|
| `N8-OpenRTX-<Gerät>.wrapped.bin` | für den Hersteller-Updater bzw. `radio_tool -f -i` |
| `N8-OpenRTX-<Gerät>.bin` | Roh-Image |
| `N8-OpenRTX-<Gerät>.elf` | mit Debug-Symbolen |

## Flashen

Bis der N8-CPS TYT-Geräte direkt unterstützt: `radio_tool -d 0 -f -i N8-OpenRTX-<Gerät>.wrapped.bin`
oder das Hersteller-Update-Programm. Anleitung: <https://openrtx.org/#/user_guide>.

## Lizenz

OpenRTX steht unter GPLv3 (einzelne Teile unter anderen freien Lizenzen, siehe `firmware/openrtx/LICENSES`).
Es ist ein eigenständiges Programm neben der GPLv2-OpenGD77-Firmware; die beiden werden nicht zusammengelinkt.
