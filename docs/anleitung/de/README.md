# N8 OpenGD77 CPS – Anleitung

Schritt für Schritt von der Installation bis zum geflashten Funkgerät. Gelbe Rahmen mit Ziffern zeigen, wo man klickt;
die Ziffern im Text gehören dazu.

> [!WARNING]
> Der CPS ist neu und wurde noch **nicht an jeder Hardware getestet**. Vor dem ersten Schreiben oder Flashen immer
> zuerst den Codeplug lesen und die `.g77`-Datei als Sicherung aufheben.

**Inhalt:** [Schnellstart: die Startseite](#schnellstart-die-startseite) · [1 Installieren](#1-installieren) · [2 Gerät suchen](#2-gerät-suchen) · [3 Codeplug lesen](#3-codeplug-lesen) ·
[4 Kanäle](#4-kanäle) · [5 Zonen](#5-zonen) · [6 Kontakte und RX-Gruppen](#6-kontakte-und-rx-gruppen) ·
[7 DMR-IDs und Listen](#7-dmr-ids-und-listen) · [8 Freifunk-Modus](#8-freifunk-modus) · [9 Codeplug schreiben](#9-codeplug-schreiben) ·
[10 Bootloader-Modus](#10-bootloader-modus) · [11 Firmware flashen](#11-firmware-flashen) · [12 Kommandozeile](#12-kommandozeile-n8gd77) ·
[13 TYT- und DM-1701-Geräte (OpenRTX)](#13-tyt--und-dm-1701-geräte-openrtx) · [14 N8-DMR-RTX](#14-n8-dmr-rtx-eigene-n8-firmware-vorschau) ·
[15 Neuer CPS in Dart (Vorschau)](#15-neuer-cps-in-dart-vorschau) ·
[Fehlerbehebung](#fehlerbehebung)

---

## Schnellstart: die Startseite

![Startseite](bilder/00-start.webp)

Der CPS startet in der **einfachen Ansicht**. Alles Wichtige steht auf einer Seite, oben in vier Schritten:
Funkgerät anstecken und **Vom Gerät lesen**, dein Rufzeichen und deine DMR-ID eintragen, Listen wählen und
**Aufs Gerät schreiben**.

- **① Meine Frequenzen** – jede Frequenzliste ist ein Knopf: antippen, und die Liste kommt als eigene Zone ins Gerät
  (grün mit Haken). Nochmal antippen nimmt sie wieder heraus. Darunter deinen Locator eintragen und
  **Relais in meiner Nähe …** wählen, um FM- und DMR-Relais im Umkreis zu übernehmen.
- **② Talkgroups** – von FreeRadioID.net und der N8schicht. Nummer oder Name suchen und antippen, oder
  **Alle Talkgroups übernehmen** (so viele, wie ins Gerät passen). ✕ an einer Talkgroup nimmt sie heraus.
- **③ DMR-IDs** – Quellen sind **FreeRadioID.net** (enthält auch alle Amateurfunk-IDs) und **Die N8schicht**.
  **Listen holen** lädt IDs, Talkgroups und Relais aus dem Netz, **IDs ins Gerät** schreibt die DMR-IDs der gewählten
  Quellen ins Funkgerät.
- **④ Experte** blendet alle weiteren Funktionen ein: Gerät und Datei, Zonen, Kontakte, RX-Gruppen, Listen & IDs,
  Sammelbearbeitung, Austausch und eigene Relaislisten. Die folgenden Abschnitte beschreiben diese Ansicht.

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
- **Bootloader: …** in Gelb – ein Gerät steckt im Bootloader-Modus und kann geflasht werden (siehe [10](#10-bootloader-modus)).

## 3. Codeplug lesen

![Codeplug lesen](bilder/02-codeplug-lesen.webp)

1. Unter **① Schnittstelle** bleibt meist *automatisch* stehen. Bei mehreren Geräten den Port wählen.
2. **② Vom Gerät lesen** liest EEPROM und Flash (128 KiB). Der Fortschritt steht unten im Fenster.
3. Unter **③ Codeplug** stehen Rufzeichen, DMR-ID und wie viele Kanäle, Zonen und Kontakte im Gerät sind. Rufzeichen und
   DMR-ID lassen sich dort direkt ändern.

Bei jedem Lesen legt der CPS automatisch eine **Sicherung** als `.g77`-Datei ab (Ordner `sicherungen` im Datenordner des
CPS). Alles, was du bearbeitest, speichert der CPS sofort in seiner **SQLite-Datenbank** – nichts geht verloren, wenn das
Fenster zugeht. Über **Datei öffnen …** und **Speichern unter …** lassen sich `.g77`-Dateien auch ohne Gerät bearbeiten.

![Codeplug wird gelesen](../../screenshots/cps-codeplug-lesen.png)

## 4. Kanäle

![Kanäle](bilder/03-kanaele.webp)

- **① Aus Frequenzliste** – fertige Kanäle zum Ankreuzen: PMR446 (FM und DMR für FreeRadioID), Freenet, 2-m- und
  70-cm-Simplex, DMR-Simplex, das komplette 2-m- und 70-cm-Relaisraster (FM und DMR, mit Ablage), Satelliten (ISS,
  SO-50, AO-91, PO-101) und APRS sowie deine eigenen Listen. Leistung, Raster und Betriebsart sind schon richtig gesetzt.
- **② Aus Relaisliste** – analoge (FM) und digitale (DMR) Relais suchen, nach Rufzeichen, Ort, Land oder Netz oder im
  Umkreis um deinen Locator, und als Kanal übernehmen. Ablage, CTCSS-Ton und Colorcode kommen aus der Liste. Die Listen
  werden unter [7](#7-dmr-ids-und-listen) geladen.
- **③ Aus Bandplan** – je gewähltem Band einen Kanal am Bandanfang anlegen; die genaue Frequenz stellst du danach im
  Kanal-Editor ein. Reine Empfangsbereiche werden automatisch „nur Empfang“.
- **④ Neuer Kanal** legt einen leeren Kanal an.
- **⑤** Ein Klick auf eine Zeile öffnet den Kanal zum Bearbeiten. Gelbe Hinweise zeigen, was die Freifunk-Regeln beim
  Schreiben ändern.

![Aus Frequenzliste](bilder/05-frequenzliste.webp)

In der Frequenzliste oben **①** die Liste wählen, **②** die gewünschten Kanäle ankreuzen und **④ Ausgewählte hinzufügen**.
Mit **③ zusätzlich als Zone anlegen** landen die Kanäle gleich in einer neuen Zone mit dem Namen der Liste.

![Aus Relaisliste](bilder/13-relaisliste.webp)

In der Relaisliste **①** das Band wählen, **②** FM, DMR oder beides und **③** den Umkreis um deinen Locator (25 bis
200 km oder überall). Die Treffer sind nach Entfernung sortiert; ins Suchfeld passen Rufzeichen, Ort, Land oder Netz.
Mit **④** wird aus den Treffern gleich eine Zone, **⑤** übernimmt sie. FM-Relais bekommen ihren CTCSS-Ton als Sendeton.

### Kanalliste bearbeiten

![Mehrfachauswahl](bilder/15-mehrfachauswahl.webp)

Über der Tabelle filterst du nach **① Betriebsart** (FM oder DMR) und **② Band**; ein Klick auf eine Spaltenüberschrift
sortiert. Mit den Kästchen links markierst du Kanäle (Umschalt-Klick markiert einen Bereich, Strg-Klick einzelne). Für
alle markierten Kanäle gleichzeitig **③**: Leistung, Betriebsart, Zeitschlitz, Colorcode und „nur Empfang“ setzen, in eine
Zone legen, duplizieren, löschen oder **als eigene Liste** speichern (Name aus dem Feld unter *Listen & IDs › Eigene
Frequenzlisten*, sonst „Auswahl“ mit Datum). **Neu nummerieren** unten rechts schließt Lücken, Zonen werden angepasst.

**④ Austausch …**

- **Kanäle als CSV exportieren** – Tabelle für Excel/LibreOffice (Semikolon, deutsche Spaltennamen).
- **Kanäle aus CSV einlesen** – liest die eigene CSV und auch fremde Listen, z. B. aus CHIRP oder einer Relaisliste: Spalten
  wie *Name, Frequency/RX, TX oder Offset, Mode, Tone* werden erkannt. Was nicht passt, meldet der CPS.
- **Codeplug für qdmr (RT3S, MD-UV380, AnyTone …)** – schreibt eine qdmr-Datei (`.yaml`). Damit kommen dieselben Kanäle,
  Zonen und Kontakte mit [qdmr](https://dm3mat.darc.de/qdmr/) auf Geräte mit Herstellerfirmware, etwa das **Retevis RT3S**.
  Freifunk-Kanäle (PMR446, Freenet) stehen dort immer auf „nur Empfang“, weil die Herstellerfirmware 500 mW nicht
  garantieren kann. Mit der N8-Firmware auf dem RT3S kommt der direkte Codeplug später.

![Kanal bearbeiten](bilder/04-kanal-bearbeiten.webp)

Im Kanal-Editor zeigt **① Band**, in welchem Bereich des Bandplans der Kanal liegt. Wählst du ein anderes Band, springt
die Frequenz an dessen Anfang. Lizenzfreie Kanäle erkennt der CPS selbst **②** (hier PMR446 Kanal 8). Unter
**③ Leistung** steht die Sendeleistung; ist sie für einen Freifunk-Kanal zu hoch, sagt der Hinweis **④**, dass beim
Schreiben auf 500 mW begrenzt wird. Liegt die Sendefrequenz in keinem Sendeband, erscheint dort ebenfalls ein Hinweis. FM-Kanäle haben Bandbreite und CTCSS/DCS-Töne (z. B. `88.5` oder `D023N`), DMR-Kanäle Colorcode, Zeitschlitz,
Kontakt und RX-Gruppe.

## 5. Zonen

![Zonen](bilder/06-zonen.webp)

**① Neue Zone** anlegen und benennen. Rechts **②** einen Kanal anklicken, um ihn in die Zone zu holen. Mit **③** ▲ ▼ ändert
man die Reihenfolge, ✕ nimmt den Kanal wieder heraus. Bis zu 68 Zonen mit je 80 Kanälen.

## 6. Kontakte und RX-Gruppen

![Kontakte](bilder/07-kontakte.webp)

In **① Talkgroups hinzufügen** nach Nummer oder Name suchen, z. B. `262` oder `Lokal`. Ein Klick auf **②** legt die
Talkgroup als Kontakt an. Die rund 1.400 FreeRadioID-Talkgroups sind schon dabei. Darunter lässt sich eine DMR-ID oder ein
Rufzeichen nachschlagen und als privater Kontakt anlegen. In der Tabelle **③** werden Name, ID, Art und ein fester
Zeitschlitz direkt bearbeitet.

Unter **RX-Gruppen** fasst man Talkgroups zusammen, die ein DMR-Kanal gleichzeitig hören soll (bis zu 32 je Gruppe).

## 7. DMR-IDs und Listen

![DMR-IDs](bilder/08-dmr-ids.webp)

**① Jetzt aktualisieren** lädt aus dem Netz:

| Liste | Quelle |
|---|---|
| DMR-IDs (FreeRadioID, inkl. Amateurfunk-IDs) | FreeRadioID.net |
| DMR-IDs der N8schicht | Die N8schicht |
| DMR-IDs (nur Amateurfunk, nur im Expertenmodus angehakt) | RadioID.net |
| DMR-Relais und Hotspots | RadioID.net und FreeRadioID (N8schicht-Liste) |
| FM- und DMR-Relais in Deutschland | repeatermap.de (nur mit eigenem API-Schlüssel) |
| Talkgroups | FreeRadioID (N8schicht-Liste) |

Alles landet in der lokalen Datenbank und steht danach auch ohne Internet bereit.

**DMR-IDs ins Gerät:** Unter **② Anzeige** wählen, ob das Gerät Rufzeichen und Vorname (etwa 16.000 Einträge) oder nur das
Rufzeichen (etwa 21.800 Einträge) zeigt. Passen nicht alle IDs hinein, werden die bevorzugten ID-Anfänge zuerst genommen
(voreingestellt: Deutschland, Österreich, Schweiz). **③ DMR-IDs schreiben** überträgt die Liste; das Gerät startet danach
neu und zeigt bei jedem Durchgang Rufzeichen und Namen.

### Relaislisten und eigene Listen

![Relais- und eigene Listen](bilder/16-relais-und-eigene-listen.webp)

- **① Locator** (z. B. `JO62QM`) – dein Standort für die Umkreissuche in der Relaisliste.
- **② API-Schlüssel repeatermap.de** – analoge Relais gibt es nicht als freie Liste. repeatermap.de liefert FM- und
  DMR-Relais für Deutschland mit CTCSS und Standort; den Schlüssel bekommst du beim Betreiber der Seite. Danach lädt
  **Jetzt aktualisieren** diese Liste mit.
- **③** zeigt, welche Relaislisten in der Datenbank sind, ✕ entfernt eine.
- **④ CSV einlesen** – eigene Relaislisten, z. B. vom Distrikt oder OV. Erkannt werden Spalten wie *Rufzeichen, Ausgabe,
  Eingabe oder Ablage, CTCSS, Art, Ort, Locator oder Breite/Länge*. C4FM-, D-Star- und andere Relais, die das Gerät
  nicht kann, werden übersprungen.
- **⑤ Eigene Frequenzlisten** – aus markierten Kanälen oder einer CSV. Sie erscheinen unter *Aus Frequenzliste* als
  „Eigene: …“.

Darunter steht der **Bandplan** für 2 m, 70 cm und die lizenzfreien Bänder mit dem Hinweis, wo gesendet werden darf.

## 8. Freifunk-Modus

![Freifunk-Modus](bilder/09-freifunk.webp)

Für den lizenzfreien Funk ohne Amateurfunk-Zulassung: **① Freifunk** oben anklicken. Das Band **②** zeigt, dass der Modus an ist.

- Gesendet wird **nur** auf **PMR446** (16 Kanäle, FM und DMR) und **Freenet** (6 Kanäle, nur FM), mit **höchstens 500 mW**
  und 12,5 kHz Bandbreite.
- Alle anderen Kanäle werden beim Schreiben auf **„nur Empfang“** gesetzt. **Empfangen geht überall.**
- Die N8-Firmware liest den Modus aus dem Codeplug und sperrt das Senden außerhalb dieser Kanäle **auch im VFO**.

Unabhängig vom Modus gilt immer – im CPS und fest in der N8-Firmware: Auf PMR446 und Freenet wird nur auf den
zugelassenen Kanälen und mit höchstens 500 mW gesendet, auf Freenet nur in FM. Das lässt sich nicht abschalten.
LPD433 ist zwar lizenzfrei, aber nur mit 10 mW erlaubt – das schaffen die Geräte nicht, deshalb dort nur Empfang.

![Kanäle im Freifunk-Modus](../../screenshots/cps-freifunk-kanaele.png)

## 9. Codeplug schreiben

![Codeplug schreiben](bilder/10-schreiben.webp)

**① Aufs Gerät schreiben** überträgt den Codeplug nach einer Rückfrage; die Freifunk-Regeln werden dabei immer angewendet.
Danach speichert das Gerät seine Einstellungen und startet neu. **② Speichern unter …** legt den Codeplug als `.g77`-Datei ab.

## 10. Bootloader-Modus

![Bootloader-Modus](bilder/11-bootloader.webp)

Zum Flashen muss das Funkgerät im **Bootloader-Modus** sein:

| Gerät | So geht's |
|---|---|
| GD-77, DM-1801, RD-5R | Gerät aus, die **beiden Tasten unter der PTT** gedrückt halten und einschalten |
| GD-77S | Gerät aus, **PTT und die orange Taste** gedrückt halten und einschalten |

Das Display bleibt dunkel bzw. die LED leuchtet. Nach **Geräte suchen** steht oben **① Bootloader: Radioddity GD-77** (der
GD-77S und der RD-5R melden sich gleich, deshalb das Modell unter **②** immer selbst prüfen).

## 11. Firmware flashen

![Firmware flashen](bilder/12-firmware-flashen.webp)

Die N8-Firmware enthält **keinen AMBE-Codec** (er ist urheberrechtlich geschützt). Der CPS setzt ihn beim Flashen lokal aus der
offiziellen Hersteller-Firmware ein. Dafür einmalig die offizielle **GD-77-Firmware V3.1.1** (`.sgl`) bei Radioddity laden –
sie gilt für alle vier Geräte. Für die experimentelle **N8-OpenGD77-NEXT** (Stand 2023) braucht es stattdessen die
**GD-77-Firmware V4.3.6**; der CPS erkennt, welche Datei du gewählt hast, und meldet, wenn sie nicht zum Image passt.

1. Unter [Releases](https://github.com/dhartmann1979/N8-OpenGD77/releases/latest) die Firmware für das Gerät laden:
   `N8-OpenGD77-GD77-nocodec.bin`, `…-GD77s-…`, `…-DM1801-…` oder `…-RD5R-…`. Die experimentelle Variante heißt
   `N8-OpenGD77-NEXT-<Gerät>-nocodec.bin` und gibt es zusätzlich als eigenes Image für den DM-1801A.
2. **① Image wählen …** – die N8-Firmware. Das Gerät unter *1 · Gerät* wird anhand des Dateinamens vorgewählt.
3. **② GD-77 .sgl wählen …** – die offizielle Firmware (3.1.1, für NEXT 4.3.6).
4. **③ Firmware flashen** – nach der Rückfrage läuft die Übertragung (ca. 1–2 Minuten). **Nicht trennen!**

![Firmware wird übertragen](../../screenshots/cps-firmware-flashen.png)

Danach startet das Gerät mit OpenGD77. Der Codeplug bleibt erhalten.

## 12. Kommandozeile `n8gd77`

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

## 13. TYT- und DM-1701-Geräte (OpenRTX)

Für **TYT MD-UV380/390, MD-9600, MD-380/390 und Baofeng DM-1701** gibt es keinen öffentlichen OpenGD77-Quellcode. Diese
Geräte bekommen **OpenRTX** (`N8-OpenRTX-<Gerät>.wrapped.bin` im Release). OpenRTX kann **FM und M17, aber kein DMR**.

**Flashen direkt im CPS** (ab v0.4.1), Reiter **Firmware**:

![STM32-Gerät flashen](bilder/14-stm32-flashen.webp)

1. Gerät ausschalten, **PTT und die Taste darüber** gedrückt halten und einschalten. Das Gerät meldet sich am Rechner als
   `0483:df11` „STM Device in DFU Mode“, der CPS zeigt oben **Bootloader: STM32 …**.
2. Unter **1 · Gerät** das Modell aus der Gruppe **STM32** wählen (DM-1701, MD-UV380/390, MD-9600, MD-380/390).
   Beim Wählen der Datei erkennt der CPS das Modell am Dateinamen.
3. Unter **2 · N8-Firmware** die Datei wählen: am besten `N8-OpenRTX-<Gerät>.wrapped.bin` aus dem Release. Ein rohes
   Image ab `0x0800C000` (z. B. eine selbst besorgte OpenDM1701-Datei) geht auch – der CPS verschlüsselt es lokal mit dem
   Schlüssel des Modells. Eine offizielle Firmware ist hier nicht nötig.
4. **Firmware flashen**, warten, bis „Fertig“ erscheint, dann das Gerät aus- und wieder einschalten.

Der Bootloader (0x08000000–0x0800BFFF) wird **nie** gelöscht – geht etwas schief, einfach erneut in den Bootloader-Modus
und noch einmal flashen. Eine Datei für ein anderes Modell lehnt der CPS ab.

* **Linux:** Die udev-Regel des Pakets gibt `0483:df11` frei. Nach dem Update das Gerät einmal neu anstecken.
* **Windows:** Einmalig mit [Zadig](https://zadig.akeo.ie/) für „STM32 BOOTLOADER“ den Treiber **WinUSB** installieren.

Kommandozeile: `n8gd77 flash-stm N8-OpenRTX-DM-1701.wrapped.bin -r DM1701`.

Mehr in [firmware/OPENRTX.md](../../../firmware/OPENRTX.md).

## 14. N8-DMR-RTX (eigene N8-Firmware, Vorschau)

![N8-DMR-RTX: Start und S-Meter](../../screenshots/n8-dmr-rtx-demo.gif)

**N8-DMR-RTX** ist die neue, eigene Firmware für GD-77, DM-1801 und Retevis RT3S. Sie basiert auf OpenRTX, enthält keinen
OpenGD77-Code und braucht **keinen Hersteller-Codec**. Für DMR bekommt sie später den freien N8-Vocoder.
Die Vorschau 0.3 kann **nur FM** (auf dem RT3S plus GPS). Wer DMR braucht, bleibt vorerst bei N8-OpenGD77.

**Flashen:** wie in [11](#11-firmware-flashen), nur ohne offizielle Firmware. `N8-DMR-RTX-GD77.bin` bzw.
`N8-DMR-RTX-DM1801.bin` aus dem Release wählen, der CPS zeigt bei *② GD-77 .sgl* „nicht nötig“ an, dann
**③ Firmware flashen**. Zurück zu OpenGD77 geht jederzeit genauso.

| | |
|---|---|
| ![Startbild](../../screenshots/n8-dmr-rtx-start.png) | **Startgrafik:** Mondsichel und N8 bauen sich mit einer Abtastkante auf, darunter läuft ein Balken, unten steht dein Rufzeichen. |
| ![S-Meter](../../screenshots/n8-dmr-rtx-smeter.png) | **S-Meter:** läuft stufenlos mit ca. 30 Bildern pro Sekunde, steigt schnell und fällt weich. Der senkrechte Strich ist der Spitzenwert der letzten gut 1 Sekunde. |
| ![Squelch](../../screenshots/n8-dmr-rtx-squelch.png) | **Squelch:** erster Punkt im Menü. Mit ◄/► (oder ▲/▼) die Stufe wählen, AUS heißt immer offen. Die Kreise zeigen die Stufe, darunter läuft das S-Meter mit. Mit der Menütaste oder der roten Taste zurück. |
| ![Menü](../../screenshots/n8-dmr-rtx-menue.png) | **Menü mit Symbolen:** mit der grünen Menütaste öffnen. Die Punkte stehen als Symbole nebeneinander (Squelch, Bänke, Kanäle, Kontakte, GPS, SMS, Optionen, Info, Über). Mit ◄/► ein Symbol weiter, mit ▲/▼ eine Zeile, mit der Menütaste öffnen, mit der roten Taste zurück. Der Name des gewählten Symbols steht darunter, die Punkte unten zeigen die Seite. |
| ![Freifunk](../../screenshots/n8-dmr-rtx-freifunk.png) | **Freifunk:** *Einstellungen › Funk › Freifunk*, mit ◄/► umschalten. **AN** = nur auf PMR446- und Freenet-Kanälen senden. Die Kanal-, Bandbreiten- und 500-mW-Grenzen in diesen Bändern gelten immer. |
| ![Info](../../screenshots/n8-dmr-rtx-info.png) | **Info:** zeigt die Version (z. B. *N8 0.1.0-…*), Akkuspannung und den Empfangspegel in dBm. |

### Retevis RT3S (MD-UV380) im N8-Farbdesign

![RT3S im N8-Farbdesign](../../screenshots/n8-dmr-rtx-rt3s-demo.gif)

Ab 0.2 läuft N8-DMR-RTX auch auf dem **Retevis RT3S** (baugleich TYT MD-UV380/390) mit Farbdisplay und GPS.

**Flashen:** RT3S ausschalten, **PTT und die Taste darüber** halten und einschalten (LED blinkt). Im CPS das Gerät
*TYT MD-UV380/390 / Retevis RT3S* wählen, `N8-DMR-RTX-RT3S-MD-UV380.bin` öffnen und flashen. Der CPS erkennt die
Datei am Namen und verschlüsselt sie passend. Kommandozeile: `n8gd77 flash-stm N8-DMR-RTX-RT3S-MD-UV380.bin -r RT3S`.

| | |
|---|---|
| ![Start RT3S](../../screenshots/n8-dmr-rtx-rt3s-start.png) | **Startgrafik in Farbe:** N8-Logo in N8-Blau auf dem Nachthimmel mit weichen Lichtern wie im N8-CPS, darunter ein Ladebalken im S-Meter-Verlauf und dein Rufzeichen. |
| ![S-Meter RT3S](../../screenshots/n8-dmr-rtx-rt3s-smeter.png) | **Hauptbild:** Glas-Kopfzeile mit Uhr und Akku, Pillen für Betriebsart, Ton und Kanal, Frequenz auf einer Glas-Karte. Das S-Meter wechselt von Blau über Grün (S9) zu Rot, das gelbe Dreieck ist die Squelch-Schwelle. |
| ![Squelch RT3S](../../screenshots/n8-dmr-rtx-rt3s-squelch.png) | **Squelch:** erster Menüpunkt, Stufe groß in der Farbe des S-Meters, darunter das Live-S-Meter. |
| ![Menü RT3S](../../screenshots/n8-dmr-rtx-rt3s-menue.png) | **Menü mit Symbolen:** 6 farbige Symbol-Kacheln je Seite wie App-Symbole, die Auswahl leuchtet in N8-Blau. Bedienung wie beim GD-77. In den Untermenüs bleibt die Liste mit N8-Blau-Auswahl. |
| ![GPS RT3S](../../screenshots/n8-dmr-rtx-rt3s-gps.png) | **GPS:** *Menü › GPS* zeigt Fix, Position und Kompass auf einer Glas-Karte, Höhe, Tempo und Satelliten als Pillen und die Signale der Satelliten im S-Meter-Verlauf. Ein- und ausschalten unter *Einstellungen › GPS*. |
| ![Freifunk RT3S](../../screenshots/n8-dmr-rtx-rt3s-freifunk.png) | **Freifunk:** gleiche Sperre wie beim GD-77. |

**DMR-APRS** (Position inband im Sprachdurchgang und als Datenpaket an eine TG oder einen Privatruf, z. B. ein
APRS-Gateway) kommt zusammen mit DMR-Senden. Den Codeplug des RT3S bearbeitet man vorerst am Gerät, der
Codeplug-Editor im CPS folgt mit dem kompakten Codeplug.

Mehr Technik, Speicherbedarf und den Fahrplan bis DMR gibt es in [firmware/N8-DMR-RTX.md](../../../firmware/N8-DMR-RTX.md).

## 15. Neuer CPS in Dart (Vorschau)

![N8 CPS](../../media/n8-cps-banner.webp)

Ab v0.7.0 gibt es den CPS zusätzlich als neue App in Dart/Flutter – gleiche Funktionen, gleiche Datenbank, aber
schneller und auch für **Android**. Der bisherige CPS bleibt erhalten, bis der neue an allen Geräten getestet ist.

| System | Datei | Start |
|---|---|---|
| Windows x64 | `N8-CPS-Dart-windows-x64.zip` | entpacken, `n8_cps.exe` starten (libusb liegt bei) |
| macOS | `N8-CPS-Dart-macos.dmg` | in *Programme* ziehen, beim ersten Start **Rechtsklick → Öffnen** |
| Linux x64 | `N8-CPS-Dart-linux-x64.tar.gz` | entpacken, `N8-OpenGD77-CPS/n8_cps` starten; udev-Regel aus dem Ordner nach `/etc/udev/rules.d/` |
| Android 7+ | `N8-CPS-Dart-android.apk` | installieren, Funkgerät per **USB-OTG-Kabel** anstecken, Zugriff erlauben |

![Startseite des neuen CPS](bilder/dart-home.webp)

Die **Startseite** ist dieselbe wie oben beschrieben: vier Schritte, Meine Frequenzen, Talkgroups und DMR-IDs.
Oben rechts zeigen Chips, ob ein Funkgerät (CPS) oder ein Bootloader gefunden wurde; **Experte** blendet die weiteren
Seiten ein.

![Kanäle](bilder/dart-channels.webp)

**Kanäle:** sortieren, filtern, mehrere markieren und gemeinsam ändern, neu nummerieren, CSV und qdmr austauschen.
Ein Klick auf einen Kanal öffnet den Editor mit Bandwahl. Er zeigt sofort, ob die Frequenz ein Freifunk-Kanal ist und
ob dort gesendet werden darf; außerhalb eines Sendebands verlangt er „nur Empfang“.

![DMR im Kanal-Editor](bilder/dart-kanal-dmr.webp)

**DMR im Kanal-Editor** (Art „DMR“):

- **Ziel direkt:** Talkgroup (TG), Private Call (PC) oder All Call wählen, Nummer eintippen, **Als Kontakt setzen**. Gibt
  es den Kontakt noch nicht, legt der CPS ihn an (bei Talkgroups mit dem Namen aus den Listen). Die Kontaktliste zeigt
  vor jedem Eintrag TG, PC oder Alle.
- **DMR-Extras** (für N8-OpenGD77-NEXT):
  - **Talker Alias TS 1 / TS 2:** sendet beim Senden dein Rufzeichen als Text und/oder deine **APRS-Position (dAPRS
    in-band)** mit, ganz ohne eigenen APRS-Kanal. Die Position kommt aus dem Funkgerät (Optionen → Standort oder GPS);
    ist dort keine eingetragen, wird keine gesendet.
  - **Eigene DMR-ID:** eine andere ID nur für diesen Kanal, z. B. für ein Zweitrufzeichen. Leer heißt: die normale ID.
  - **VOX**, **Talkaround** (Senden auf der Empfangsfrequenz), **kein Quittungston**, **Eco aus** (schnellerer Empfang,
    etwas mehr Stromverbrauch).

![Listen und IDs](bilder/dart-lists.webp)

**Listen & IDs:** holt DMR-IDs, Talkgroups und Relais von FreeRadioID.net und der N8schicht (optional RadioID.net und
repeatermap.de) und schreibt die IDs ins Gerät. Eigene Relaislisten lassen sich importieren und wieder löschen.

![Zonen](bilder/dart-zones.webp) ![Kontakte](bilder/dart-contacts.webp)

![Gerät](bilder/dart-device.webp)

**Gerät:** Codeplug lesen (mit automatischer Sicherung), schreiben, als Datei laden oder speichern. Nach einmal Lesen
überträgt **Schreiben** nur noch die geänderten Bereiche – deutlich schneller als ein komplettes Schreiben.

![Firmware](bilder/dart-firmware.webp)

**Neueste Firmware direkt aus GitHub:** oben auf der Seite das Funkgerät wählen. Der CPS fragt das neueste Release ab und
bietet an, was es dafür gibt: **N8-DMR-RTX** (eigene N8-Firmware), **N8-OpenGD77-NEXT** und **N8-OpenGD77** (GD-77,
DM-1801, RD-5R) oder **OpenRTX** (STM32-Geräte). **Herunterladen und flashen** lädt die Datei und flasht sie sofort.
Für die OpenGD77-Linien wird der Codec wie bisher lokal aus der offiziellen GD-77-Firmware eingesetzt; die `.sgl` wählst
du nur einmal unter „3 · Offizielle Firmware“, danach merkt der CPS sie sich auf diesem Rechner.

> [!NOTE]
> **OpenGD77-NEXT gibt es nur für GD-77, GD-77S, DM-1801/A und RD-5R.** Für RT3S, MD-UV380 und DM-1701 wurde der
> OpenGD77-Quellcode nie veröffentlicht. Dort ist **N8-DMR-RTX** die N8-Firmware mit DMR (RT3S schon im Release, DM-1701
> folgt), alternativ OpenRTX.

**Eigene Datei flashen:** MK22-Geräte (GD-77, DM-1801, RD-5R) im Bootloader per HID, STM32-Geräte (MD-UV380/390, RT3S, DM-1701,
MD-9600) per USB-DFU. Unter Windows braucht das DFU-Flashen den WinUSB-Treiber: einmal mit
[Zadig](https://zadig.akeo.ie/) für `STM32 BOOTLOADER` (0483:df11) installieren.

> [!NOTE]
> **Bluetooth-Flashen gibt es nicht:** keines der unterstützten Funkgeräte hat Bluetooth im Bootloader. Flashen und
> Codeplug gehen immer über das USB-Programmierkabel (am Handy über ein OTG-Adapterkabel).

## 16. OpenN8 für DM-1701 und RT3S

**OpenN8** ist OpenGD77 für die STM32-Geräte im N8-Design: DMR, FM, Hotspot, APRS und alles, was OpenGD77 kann,
dazu N8-Farben, ein N8-Startbild und die fest eingebaute Freifunk-Sperre. Grundlage ist der Quellcode, den das
OpenGD77-Team im Januar 2026 veröffentlicht hat (Stand R20260131).

![OpenN8-Startbild](../../screenshots/openn8-start-vorschau.png)

*Startbild von OpenN8, am Rechner nach dem Firmware-Code nachgezeichnet (kein Foto vom Gerät). Die beiden unteren Zeilen
sind der Starttext aus dem Codeplug.*

| Gerät | Datei im Release |
|---|---|
| Retevis RT3S / TYT MD-UV380/390 (5 W) | `OpenN8-RT3S-nocodec.bin` |
| TYT MD-UV380/390 Plus (10 W) | `OpenN8-RT3S-10W-nocodec.bin` |
| Baofeng DM-1701 / Retevis RT84 | `OpenN8-DM1701-nocodec.bin` |

**Codec-Spender:** Für DMR braucht OpenN8 den AMBE-Codec. Er ist nicht in der Datei, der CPS setzt ihn beim Flashen
auf deinem Rechner ein. Dafür einmal die offizielle **TYT MD-9600 Firmware v26.45** (`.bin`) bei TYT oder Retevis
herunterladen. Der CPS prüft die Prüfsumme und merkt sich die Datei lokal; sie wird nie hochgeladen. Auch für RT3S
und DM-1701 ist es genau diese MD-9600-Datei.

**Flashen mit dem N8-CPS (Dart):**

![OpenN8 im Flasher](bilder/dart-openn8.webp)

1. Seite **Firmware**, oben Funkgerät wählen (z. B. „Retevis RT3S / TYT MD-UV380/390“) und als Firmware **OpenN8**.
2. Beim ersten Mal unten bei **3 · Codec-Spender** die MD-9600-Datei wählen.
3. Gerät in den Bootloader bringen: aus, PTT und die Taste darüber halten, einschalten (LED blinkt).
   Unter Windows einmalig den WinUSB-Treiber für „STM32 BOOTLOADER“ mit Zadig installieren.
4. **Herunterladen und flashen**. Danach das Gerät aus- und wieder einschalten.

Eine heruntergeladene `OpenN8-…-nocodec.bin` lässt sich genauso unten bei **Eigene Datei flashen** auswählen.

**Codeplug:** OpenN8 spricht am USB dasselbe Protokoll wie OpenGD77 auf dem GD-77. Kanäle, Zonen, Kontakte,
TG-Liste der N8schicht und DMR-IDs von FreeRadioID.net schreibt der CPS also wie gewohnt über **Codeplug schreiben**
und **DMR-IDs schreiben**.

**Freifunk:** PMR446 und Freenet nur auf den zugelassenen Kanälen, mit 12,5 kHz und höchstens 500 mW, Freenet nur FM.
Ist im CPS der Freifunk-Modus an, sendet das Gerät nur noch dort. Empfangen geht überall.

**Lizenz:** wie OpenGD77 nur für nicht-kommerzielle Nutzung.

> [!WARNING]
> OpenN8 ist neu und noch nicht auf echter Hardware getestet. Vor dem ersten Flashen den Codeplug mit der
> Hersteller-CPS sichern. Der Bootloader wird nie überschrieben, zur Herstellerfirmware kommst du jederzeit zurück.

## Fehlerbehebung

| Meldung / Problem | Lösung |
|---|---|
| *CPS: kein Gerät* | Gerät eingeschaltet und **nicht** im Bootloader? Kabel prüfen (manche Kabel laden nur). Linux: Gerät nach der Installation neu anstecken. |
| *Kein STM32-Gerät im Bootloader-Modus (USB 0483:df11)* | DM-1701/MD-UV380: aus, PTT + Taste darüber halten, einschalten. Linux: Gerät nach der Installation neu anstecken; Windows: WinUSB per Zadig. |
| *Die Datei ist für …, gewählt ist …* | Firmware passt nicht zum gewählten STM32-Modell – passende `.wrapped.bin` nehmen. |
| *Kein Funkgerät im Bootloader-Modus* | Tastenkombination aus [10](#10-bootloader-modus) wiederholen; Linux: udev-Regel installiert? |
| *Offizielle Firmware passt nicht* | Es muss genau die **GD-77 V3.1.1** als `.sgl` sein – auch für DM-1801 und RD-5R. |
| *Codec-Bereiche im Image sind nicht leer* | Die gewählte Datei ist keine `-nocodec.bin` aus dem Release, sondern schon gepatcht – dann ohne offizielle Firmware flashen. |
| *Geräte meldet Fehler bei Befehl 'W'* | Codeplug-Datei passt nicht oder das Gerät hat keine OpenGD77-Firmware. Erst lesen, dann die gelesene Datei schreiben. |
| *Kanal sendet nicht* (Anzeige „Nur RX“) | Freifunk-Regeln: Kanal liegt außerhalb der erlaubten Freifunk-Kanäle oder der Freifunk-Modus ist an, siehe [8](#8-freifunk-modus). |
| N8-DMR-RTX RT3S: *kein GPS-Fix* | *Einstellungen › GPS* einschalten, freie Sicht zum Himmel, der erste Fix dauert einige Minuten. |
| N8-DMR-RTX: *kein DMR* | Die Vorschau kann nur FM. DMR mit dem N8-Vocoder kommt in einer der nächsten Versionen. |
| *Listen aktualisieren: Fehler* | Internetverbindung prüfen; die übrigen Listen werden trotzdem geladen. |
| macOS: „App ist beschädigt“ | Im Terminal `xattr -cr "/Applications/N8 OpenGD77 CPS.app"` und erneut starten. |

Fehler und Wünsche gern als [Issue](https://github.com/dhartmann1979/N8-OpenGD77/issues) melden.
