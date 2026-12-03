# N8 OpenGD77 CPS – Anleitung

Schritt für Schritt von der Installation bis zum geflashten Funkgerät. Gelbe Rahmen mit Ziffern zeigen, wo man klickt;
die Ziffern im Text gehören dazu.

> [!WARNING]
> Der CPS ist neu und wurde noch **nicht an jeder Hardware getestet**. Vor dem ersten Schreiben oder Flashen immer
> zuerst den Codeplug lesen und die `.g77`-Datei als Sicherung aufheben.

**Inhalt:** [1 Installieren](#1-installieren) · [2 Gerät suchen](#2-gerät-suchen) · [3 Codeplug lesen](#3-codeplug-lesen) ·
[4 Codeplug schreiben](#4-codeplug-schreiben) · [5 Bootloader-Modus](#5-bootloader-modus) ·
[6 Firmware flashen](#6-firmware-flashen) · [7 Kommandozeile](#7-kommandozeile-n8gd77) ·
[8 TYT- und DM-1701-Geräte (OpenRTX)](#8-tyt--und-dm-1701-geräte-openrtx) · [Fehlerbehebung](#fehlerbehebung)

---

## 1. Installieren

Das passende Paket unter **[Releases](https://github.com/dhartmann1979/N8-OpenGD77/releases/latest)** laden:

| System | Datei | Installation |
|---|---|---|
| Windows x64 | `N8_OpenGD77_CPS_…_x64-setup.exe` oder `.msi` | Doppelklick, durch den Assistenten |
| Windows arm64 | `N8_OpenGD77_CPS_…_arm64-setup.exe` | Doppelklick |
| macOS (Apple Silicon / Intel) | `…_aarch64.dmg` / `…_x64.dmg` | DMG öffnen, in *Programme* ziehen. Beim ersten Start **Rechtsklick → Öffnen** (nicht notarisiert) |
| Debian, Ubuntu, Mint | `n8-opengd77-cps_…_amd64.deb` / `_arm64.deb` | `sudo apt install ./n8-opengd77-cps_…deb` |
| Fedora, openSUSE | `n8-opengd77-cps-….x86_64.rpm` / `.aarch64.rpm` | `sudo dnf install ./n8-opengd77-cps-….rpm` |
| Arch, CachyOS, Manjaro | `n8-opengd77-cps-…-x86_64.pkg.tar.zst` | `sudo pacman -U n8-opengd77-cps-…pkg.tar.zst` |
| alle anderen Linux | `…AppImage` | `chmod +x` und starten; die udev-Regel `99-n8-opengd77.rules` nach `/etc/udev/rules.d/` kopieren |

**Am bequemsten unter Linux ist die Paketquelle der N8schicht** – dann kommt der CPS mit den normalen System-Updates.
Paketname: `n8-opengd77-cps`. Die Anleitung zum Einbinden je Distribution steht auf der
[Startseite der Paketquelle](https://dhartmann1979.github.io/adn-frn-server/) und im Portal unter
[N8-Software](https://www.auf-der-nachtschicht.de/software). Danach reicht z. B. `sudo apt install n8-opengd77-cps`.

Die Linux-Pakete bringen die udev-Regel gleich mit: Funkgerät nach der Installation einmal neu anstecken, dann klappt der
Zugriff ohne root. Unter Windows sind keine Treiber nötig (der Bootloader ist ein HID-Gerät, die OpenGD77-Firmware meldet
sich als serieller Port).

## 2. Gerät suchen

![Gerät suchen](bilder/01-geraet-suchen.webp)

Funkgerät **normal einschalten** und per USB-Programmierkabel verbinden. **① Geräte suchen** prüft, was angeschlossen ist:

- **② CPS: /dev/ttyACM0** (Windows: `COM3` o. ä.) in Grün – ein Gerät mit OpenGD77-Firmware ist bereit für den Codeplug.
- **Bootloader: …** in Gelb – ein Gerät steckt im Bootloader-Modus und kann geflasht werden (siehe [5](#5-bootloader-modus)).

## 3. Codeplug lesen

![Codeplug lesen](bilder/02-codeplug-lesen.webp)

1. Unter **① Schnittstelle** bleibt meist *automatisch* stehen. Bei mehreren Geräten den Port wählen.
2. **② Codeplug lesen …** fragt nach einem Dateinamen (`.g77`) und liest dann EEPROM und Flash (128 KiB). Der
   Fortschritt steht unten im Fenster.
3. Unter **③ Codeplug** erscheinen Rufzeichen und DMR-ID aus dem Gerät.

Die `.g77`-Datei ist das bekannte GD-77-Codeplug-Format und gleichzeitig die **Sicherung** des Geräts.

![Codeplug wird gelesen](../../screenshots/cps-codeplug-lesen.png)

## 4. Codeplug schreiben

![Codeplug schreiben](bilder/03-codeplug-schreiben.webp)

1. **① Datei wählen …** öffnet eine `.g77`-Datei. Der CPS prüft die Größe und zeigt Rufzeichen und DMR-ID an.
2. **②** zeigt die gewählte Datei.
3. **③ Schreiben** überträgt den Codeplug nach einer Rückfrage. Danach speichert das Gerät seine Einstellungen und startet neu.

> Ein Kanal-, Zonen- und Kontakt-Editor folgt in einer der nächsten Versionen. Bis dahin lässt sich die `.g77`-Datei
> auch mit anderen GD-77-kompatiblen Werkzeugen bearbeiten.

## 5. Bootloader-Modus

![Bootloader-Modus](bilder/04-bootloader.webp)

Zum Flashen muss das Funkgerät im **Bootloader-Modus** sein:

| Gerät | So geht's |
|---|---|
| GD-77, DM-1801, RD-5R | Gerät aus, die **beiden Tasten unter der PTT** gedrückt halten und einschalten |
| GD-77S | Gerät aus, **PTT und die orange Taste** gedrückt halten und einschalten |

Das Display bleibt dunkel bzw. die LED leuchtet. Nach **Geräte suchen** steht oben **① Bootloader: Radioddity GD-77** (der
GD-77S und der RD-5R melden sich gleich, deshalb das Modell unter **②** immer selbst prüfen).

## 6. Firmware flashen

![Firmware flashen](bilder/05-firmware-flashen.webp)

Die N8-Firmware enthält **keinen AMBE-Codec** (er ist urheberrechtlich geschützt). Der CPS setzt ihn beim Flashen lokal aus der
offiziellen Hersteller-Firmware ein. Dafür einmalig die offizielle **GD-77-Firmware V3.1.1** (`.sgl`) bei Radioddity laden –
sie gilt für alle vier Geräte.

1. Unter [Releases](https://github.com/dhartmann1979/N8-OpenGD77/releases/latest) die Firmware für das Gerät laden:
   `N8-OpenGD77-GD77-nocodec.bin`, `…-GD77s-…`, `…-DM1801-…` oder `…-RD5R-…`.
2. **① Image wählen …** – die N8-Firmware. Das Gerät unter *1 · Gerät* wird anhand des Dateinamens vorgewählt.
3. **② GD-77 V3.1.1 .sgl wählen …** – die offizielle Firmware.
4. **③ Firmware flashen** – nach der Rückfrage läuft die Übertragung (ca. 1–2 Minuten). **Nicht trennen!**

![Firmware wird übertragen](../../screenshots/cps-firmware-flashen.png)

Danach startet das Gerät mit OpenGD77. Der Codeplug bleibt erhalten.

## 7. Kommandozeile `n8gd77`

Alle Funktionen gibt es auch ohne Oberfläche – praktisch für Skripte und den Raspberry Pi:

```sh
n8gd77 list                                   # angeschlossene Geräte
n8gd77 read -o sicherung.g77                  # Codeplug lesen
n8gd77 write sicherung.g77                    # Codeplug schreiben
n8gd77 flash N8-OpenGD77-GD77-nocodec.bin -r GD77 --official GD-77_V3.1.1.sgl
n8gd77 patch N8-OpenGD77-GD77-nocodec.bin --official GD-77_V3.1.1.sgl -o fuer-mich.bin
n8gd77 sgl fuer-mich.bin -r GD77 -o fuer-mich.sgl   # für den Hersteller-Updater
```

Dateien mit eingesetztem Codeplug-Codec (`patch`, `sgl`) sind nur für den eigenen Gebrauch und dürfen nicht weitergegeben werden.

## 8. TYT- und DM-1701-Geräte (OpenRTX)

Für **TYT MD-UV380/390, MD-9600, MD-380/390 und Baofeng DM-1701** gibt es keinen öffentlichen OpenGD77-Quellcode. Diese
Geräte bekommen **OpenRTX** (`N8-OpenRTX-<Gerät>.wrapped.bin` im Release). OpenRTX kann **FM und M17, aber kein DMR**.

Flashen bis zur direkten Unterstützung im CPS mit dem Hersteller-Updater oder mit
[`radio_tool`](https://github.com/v0l/radio_tool): `radio_tool -d 0 -f -i N8-OpenRTX-MD-UV380-390.wrapped.bin`.
Mehr in [firmware/OPENRTX.md](../../../firmware/OPENRTX.md).

## Fehlerbehebung

| Meldung / Problem | Lösung |
|---|---|
| *CPS: kein Gerät* | Gerät eingeschaltet und **nicht** im Bootloader? Kabel prüfen (manche Kabel laden nur). Linux: Gerät nach der Installation neu anstecken. |
| *Kein Funkgerät im Bootloader-Modus* | Tastenkombination aus [5](#5-bootloader-modus) wiederholen; Linux: udev-Regel installiert? |
| *Offizielle Firmware passt nicht* | Es muss genau die **GD-77 V3.1.1** als `.sgl` sein – auch für DM-1801 und RD-5R. |
| *Codec-Bereiche im Image sind nicht leer* | Die gewählte Datei ist keine `-nocodec.bin` aus dem Release, sondern schon gepatcht – dann ohne offizielle Firmware flashen. |
| *Geräte meldet Fehler bei Befehl 'W'* | Codeplug-Datei passt nicht oder das Gerät hat keine OpenGD77-Firmware. Erst lesen, dann die gelesene Datei schreiben. |
| macOS: „App ist beschädigt“ | Im Terminal `xattr -cr "/Applications/N8 OpenGD77 CPS.app"` und erneut starten. |

Fehler und Wünsche gern als [Issue](https://github.com/dhartmann1979/N8-OpenGD77/issues) melden.
