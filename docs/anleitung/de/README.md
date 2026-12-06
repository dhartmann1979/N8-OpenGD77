# OpenN8 DMR Firmware – Handbuch

![OpenN8-CPS](../../media/openn8-banner.webp)

**OpenN8 DMR Firmware** ist OpenGD77 im N8-Design für GD-77, GD-77S, DM-1801, DM-1801A, RD-5R, Retevis RT3S
(MD-UV380/390, auch 10 W) und Baofeng DM-1701 (RT84). Alle Geräte bekommen dieselbe Oberfläche mit N8-Startbild und
fest eingebauter Freifunk-Sperre. Der **OpenN8-CPS** flasht die Firmware, bearbeitet den Codeplug und lädt DMR-IDs und
Talkgroups. Dieses Handbuch führt Schritt für Schritt von der Installation bis zum fertigen Funkgerät.

> [!WARNING]
> OpenN8 ist neu und noch **nicht an jedem Gerät getestet**. Vor dem ersten Schreiben oder Flashen immer zuerst den
> Codeplug lesen und die Sicherung aufheben.

**Inhalt:** [1 Installieren](#1-installieren) · [2 Die Startseite](#2-die-startseite) · [3 Gerät und Codeplug](#3-gerät-und-codeplug) ·
[4 Kanäle](#4-kanäle) · [5 Zonen, Kontakte, RX-Gruppen](#5-zonen-kontakte-und-rx-gruppen) · [6 Listen und DMR-IDs](#6-listen-und-dmr-ids) ·
[7 Freifunk-Modus](#7-freifunk-modus) · [8 Bootloader-Modus](#8-bootloader-modus) · [9 Firmware flashen](#9-firmware-flashen) ·
[10 OpenN8 am Funkgerät](#10-openn8-am-funkgerät) · [Fehlerbehebung](#fehlerbehebung)

---

## 1. Installieren

Das passende Paket unter **[Releases](https://github.com/dhartmann1979/OpenN8/releases/latest)** laden:

| System | Datei | Start |
|---|---|---|
| Windows x64 | `OpenN8-CPS-windows-x64.zip` | entpacken, `n8_cps.exe` starten (libusb liegt bei) |
| macOS | `OpenN8-CPS-macos.dmg` | *OpenN8-CPS* in *Programme* ziehen, beim ersten Start **Rechtsklick → Öffnen** |
| Linux x64 | `OpenN8-CPS-linux-x64.tar.gz` | entpacken, `OpenN8-CPS/n8_cps` starten |
| Android 7+ | `OpenN8-CPS-android.apk` | installieren, Funkgerät per **USB-OTG-Kabel** anstecken, Zugriff erlauben |

**Linux:** Damit der CPS ohne root auf das Funkgerät darf, einmal die udev-Regel `99-openn8.rules` (liegt im Release und
im entpackten Ordner) nach `/etc/udev/rules.d/` kopieren und das Funkgerät neu anstecken:

```sh
sudo cp 99-openn8.rules /etc/udev/rules.d/ && sudo udevadm control --reload-rules
```

**Windows:** Für GD-77, DM-1801 und RD-5R sind keine Treiber nötig. Zum Flashen von RT3S und DM-1701 einmalig mit
[Zadig](https://zadig.akeo.ie/) für „STM32 BOOTLOADER“ (0483:df11) den Treiber **WinUSB** installieren.

## 2. Die Startseite

![Startseite](bilder/openn8-cps-start.webp)

Der CPS startet in der **einfachen Ansicht**. Alles Wichtige steht auf einer Seite, oben in vier Schritten:
Funkgerät anstecken und **Vom Gerät lesen**, dein Rufzeichen und deine DMR-ID eintragen, Listen wählen und
**Aufs Gerät schreiben**.

- **Meine Frequenzen** – jede Frequenzliste ist ein Knopf: antippen, und die Liste kommt als eigene Zone ins Gerät
  (grün mit Haken). Nochmal antippen nimmt sie wieder heraus. Darunter deinen Locator eintragen und
  **Relais in meiner Nähe …** wählen, um FM- und DMR-Relais im Umkreis zu übernehmen.
- **Talkgroups** – von FreeRadioID.net und Die N8schicht. Nummer oder Name suchen und antippen, oder
  **Alle Talkgroups übernehmen** (so viele, wie ins Gerät passen).
- **DMR-IDs** – Quellen sind **FreeRadioID.net** (enthält auch alle Amateurfunk-IDs) und **Die N8schicht**.
  **Listen holen** lädt IDs, Talkgroups und Relais aus dem Netz, **IDs ins Gerät** schreibt die DMR-IDs ins Funkgerät.
- **Experte** (oben rechts) blendet alle weiteren Seiten ein. Die folgenden Abschnitte beschreiben diese Ansicht.

Oben rechts zeigen Chips, ob ein Funkgerät (**CPS**) oder ein **Bootloader** gefunden wurde und ob der
**Freifunk**-Modus an ist.

## 3. Gerät und Codeplug

![Gerät](bilder/openn8-cps-geraet.webp)

Funkgerät mit OpenN8 **normal einschalten** und per USB-Programmierkabel verbinden, dann **Geräte suchen**.

1. Unter **Schnittstelle** bleibt meist *automatisch* stehen.
2. **Vom Gerät lesen** liest den Codeplug. Dabei legt der CPS automatisch eine **Sicherung** (`.g77`) an.
3. Rechts unter **Codeplug** stehen Rufzeichen, DMR-ID und wie viele Kanäle, Zonen und Kontakte im Gerät sind.
4. **Aufs Gerät schreiben** überträgt den Codeplug nach einer Rückfrage. Nach einmal Lesen schreibt der CPS nur noch die
   geänderten Bereiche – das geht deutlich schneller. Die Freifunk-Regeln werden dabei immer angewendet.

Alles, was du bearbeitest, speichert der CPS sofort in seiner **SQLite-Datenbank**. Über **Datei öffnen …** und
**Speichern unter …** lassen sich `.g77`-Dateien auch ohne Gerät bearbeiten. OpenN8 spricht auf allen Geräten – auch auf
RT3S und DM-1701 – dasselbe USB-Protokoll wie OpenGD77 auf dem GD-77.

## 4. Kanäle

![Kanäle](bilder/openn8-cps-kanaele.webp)

- **Aus Frequenzliste** – fertige Kanäle zum Ankreuzen: PMR446 (FM und DMR), Freenet, 2-m- und 70-cm-Simplex,
  DMR-Simplex, das 2-m- und 70-cm-Relaisraster (FM und DMR, mit Ablage), Satelliten und APRS sowie eigene Listen.
- **Aus Relaisliste** – FM- und DMR-Relais suchen, nach Rufzeichen, Ort oder im Umkreis um deinen Locator.
- **Aus Bandplan** – je Band einen Kanal am Bandanfang anlegen. Reine Empfangsbereiche werden automatisch „nur Empfang“.
- **Neuer Kanal** legt einen leeren Kanal an.

Über der Tabelle filterst du nach Betriebsart (FM, DMR) und Band; ein Klick auf eine Spaltenüberschrift sortiert. Mit den
Kästchen links markierst du mehrere Kanäle und änderst Leistung, Betriebsart, Zeitschlitz, Colorcode oder Zone für alle
auf einmal. **Neu nummerieren** schließt Lücken. Unter **Austausch …** gibt es CSV-Export und -Import (auch fremde
Listen, z. B. aus CHIRP) und den Export für qdmr.

![DMR im Kanal-Editor](bilder/openn8-cps-kanal-dmr.webp)

Ein Klick auf einen Kanal öffnet den **Kanal-Editor**. Er zeigt das Band, erkennt Freifunk-Kanäle und sagt sofort, ob dort
gesendet werden darf. DMR-Kanäle haben Colorcode, Zeitschlitz, Kontakt und RX-Gruppe:

- **Ziel direkt:** Talkgroup (TG), Private Call (PC) oder All Call wählen, Nummer eintippen, **Als Kontakt setzen**.
- **DMR-Extras:** **Talker Alias** je Zeitschlitz (Rufzeichen als Text und/oder **APRS-Position in-band**, ganz ohne
  eigenen APRS-Kanal), **eigene DMR-ID** nur für diesen Kanal, **VOX**, **Talkaround**, **kein Quittungston**, **Eco aus**.

## 5. Zonen, Kontakte und RX-Gruppen

![Zonen](bilder/openn8-cps-zonen.webp)

**Zonen:** Neue Zone anlegen und benennen, rechts Kanäle anklicken, um sie hineinzuholen, mit ▲ ▼ sortieren, mit ✕
herausnehmen. Bis zu 68 Zonen mit je 80 Kanälen.

![Kontakte](bilder/openn8-cps-kontakte.webp)

**Kontakte:** Talkgroups nach Nummer oder Name suchen (z. B. `262` oder `Lokal`) und mit einem Klick anlegen. Eine
DMR-ID oder ein Rufzeichen lässt sich nachschlagen und als privater Kontakt anlegen. **RX-Gruppen** fassen Talkgroups
zusammen, die ein DMR-Kanal gleichzeitig hören soll (bis zu 32 je Gruppe).

## 6. Listen und DMR-IDs

![Listen und IDs](bilder/openn8-cps-listen.webp)

**Jetzt aktualisieren** lädt aus dem Netz und speichert alles in der lokalen Datenbank:

| Liste | Quelle |
|---|---|
| DMR-IDs (inkl. Amateurfunk-IDs) | FreeRadioID.net |
| DMR-IDs der N8schicht | Die N8schicht |
| Talkgroups | Die N8schicht (`talkgroup_ids.json`) und FreeRadioID |
| DMR-IDs nur Amateurfunk (optional) | RadioID.net |
| FM- und DMR-Relais in Deutschland (optional) | repeatermap.de, nur mit eigenem API-Schlüssel |

**DMR-IDs ins Gerät:** unter *Anzeige* wählen, ob das Gerät Rufzeichen und Vorname (etwa 16.000 Einträge) oder nur das
Rufzeichen (etwa 21.800 Einträge) zeigt. Passen nicht alle hinein, kommen die bevorzugten ID-Anfänge zuerst
(voreingestellt: Deutschland, Österreich, Schweiz). **DMR-IDs schreiben** überträgt die Liste.

Darunter: eigene **Relaislisten** als CSV einlesen, **eigene Frequenzlisten** anlegen und der **Bandplan** für 2 m,
70 cm und die lizenzfreien Bänder.

## 7. Freifunk-Modus

Für den lizenzfreien Funk ohne Amateurfunk-Zulassung oben **Freifunk** anklicken.

- Gesendet wird **nur** auf **PMR446** (16 Kanäle, FM und DMR) und **Freenet** (6 Kanäle, nur FM), mit **höchstens
  500 mW** und 12,5 kHz Bandbreite.
- Alle anderen Kanäle werden beim Schreiben auf **„nur Empfang“** gesetzt. **Empfangen geht überall.**
- OpenN8 liest den Modus aus dem Codeplug und sperrt das Senden außerhalb dieser Kanäle **auch im VFO**.

Unabhängig vom Modus gilt immer, im CPS und fest in der Firmware: Auf PMR446 und Freenet wird nur auf den zugelassenen
Kanälen und mit höchstens 500 mW gesendet, auf Freenet nur in FM. Das lässt sich nicht abschalten.

## 8. Bootloader-Modus

Zum Flashen muss das Funkgerät im **Bootloader-Modus** sein:

| Gerät | So geht's | Meldung im CPS |
|---|---|---|
| GD-77, DM-1801, DM-1801A, RD-5R | Gerät aus, die **beiden Tasten unter der PTT** halten und einschalten | Bootloader (USB 15a2:0073) |
| GD-77S | Gerät aus, **PTT und die orange Taste** halten und einschalten | Bootloader (USB 15a2:0073) |
| RT3S / MD-UV380/390, DM-1701 / RT84 | Gerät aus, **PTT und die Taste darüber** halten und einschalten (LED blinkt) | STM32-Bootloader (USB 0483:df11) |

Der Bootloader selbst wird nie überschrieben. Geht beim Flashen etwas schief, einfach erneut in den Bootloader-Modus und
noch einmal flashen – auch zurück zur Herstellerfirmware geht jederzeit.

## 9. Firmware flashen

![Firmware](bilder/openn8-cps-firmware.webp)

OpenN8 enthält **keinen AMBE-Codec** (er ist urheberrechtlich geschützt). Der CPS setzt ihn beim Flashen auf deinem Rechner
aus der offiziellen Hersteller-Firmware ein, die du **einmal** selbst herunterlädst. Der CPS prüft die Datei, merkt sie sich
lokal und lädt sie nie hoch:

| Gerät | Codec-Spender |
|---|---|
| GD-77, GD-77S, DM-1801, DM-1801A, RD-5R | Radioddity **GD-77 Firmware 4.3.6** (`.sgl`, aus dem Paket „GD-77 CPS & Firmware – Ham Version“) |
| RT3S / MD-UV380/390 (auch 10 W) | eine **Original-Firmware für RT3S bzw. MD-UV380/390** (`.bin`, z. B. MD-UV380(CSV) V19.26, bei TYT oder Retevis; auch die 10-W-Fassungen) |
| DM-1701 / RT84 | **TYT MD-9600 Firmware v26.45** oder eine **Original-Firmware der DM-1701** (`.bin`, z. B. V02.06) |

Welche Dateien genau passen, erkennt der CPS an der Prüfsumme und zeigt nach der Auswahl den Namen an („Codec-Spender
erkannt: …“).

Ohne Spender läuft OpenN8 nur in FM.

**Neueste Firmware direkt aus GitHub** (oben auf der Seite):

1. **Funkgerät** wählen. Der CPS fragt das neueste Release ab und zeigt die passende OpenN8-Datei.
2. Beim ersten Mal unten bei **3 · Codec-Spender** die Spender-Datei wählen.
3. Gerät in den Bootloader-Modus bringen ([8](#8-bootloader-modus)) und **Herunterladen und flashen**. **Nicht trennen!**
4. Nach „Fertig“ das Gerät aus- und wieder einschalten.

**Eigene Datei flashen:** eine heruntergeladene `OpenN8-<Gerät>-nocodec.bin` unter **2 · N8-Firmware** wählen. Das Gerät
unter **1 · Gerät** wird am Dateinamen erkannt. Dann **Firmware flashen**. Der Codeplug bleibt beim Flashen erhalten.

| Gerät | Datei |
|---|---|
| GD-77 / GD-77S | `OpenN8-GD77-nocodec.bin` / `OpenN8-GD77s-nocodec.bin` |
| DM-1801 / DM-1801A | `OpenN8-DM1801-nocodec.bin` / `OpenN8-DM1801A-nocodec.bin` |
| RD-5R | `OpenN8-RD5R-nocodec.bin` |
| RT3S, MD-UV380/390 (5 W) / Plus 10 W | `OpenN8-RT3S-nocodec.bin` / `OpenN8-RT3S-10W-nocodec.bin` |
| DM-1701, RT84 | `OpenN8-DM1701-nocodec.bin` |

> [!NOTE]
> Bluetooth-Flashen gibt es nicht: keines der Geräte hat Bluetooth im Bootloader. Flashen und Codeplug gehen immer über das
> USB-Programmierkabel, am Handy über ein OTG-Adapterkabel.

## 10. OpenN8 am Funkgerät

OpenN8 sieht auf allen Geräten aus wie das **N8-GD-88**: gleiche Statusleiste, gleiche Startanzeige, gleiche Menüs und
auf RT3S/DM-1701 auch die gleichen Farben. Die Bilder sind am Rechner aus dem Firmware-Code erzeugt (kein Foto vom Gerät).

| | GD-77-Familie (128×64, einfarbig) | RT3S (160×128, Farbe) |
|---|---|---|
| Startanzeige DMR | ![](../../screenshots/openn8-gd77-start-dmr.png) | ![](../../screenshots/openn8-rt3s-start-dmr.png) |
| Startanzeige FM | ![](../../screenshots/openn8-gd77-start-fm.png) | ![](../../screenshots/openn8-rt3s-start-fm.png) |
| Eingehender Ruf | ![](../../screenshots/openn8-gd77-anruf.png) | ![](../../screenshots/openn8-rt3s-anruf.png) |
| Senden | ![](../../screenshots/openn8-gd77-senden.png) | ![](../../screenshots/openn8-rt3s-senden.png) |
| Menü | ![](../../screenshots/openn8-gd77-menue.png) | ![](../../screenshots/openn8-rt3s-menue.png) |

**Aufbau der Startanzeige:** oben die Statusleiste (Betriebsart, Zeitschlitz, Akku), darunter groß der Kanalname, die
Zeile „Empfang“/„SPRICHT“ mit Rufzeichen, Chips für TG, Farbcode und Leistung, unten die letzte Aktivität und die
Tastenhilfe („Grün Menü“, „Rot VFO“ bzw. „Rot Kanal“). Beim Senden erscheint groß **TX** mit Ziel und Zeit, „PTT
loslassen zum Beenden“. Menüs sind nummeriert; der gewählte Eintrag ist ein voller heller Balken, unten steht „Grün OK“
und „Rot Zurück“.

**Zwei Grundlagen, eine Oberfläche:**

- **RT3S (auch 10 W) und DM-1701/RT84** laufen jetzt mit der **N8-GD-88-Firmware** (RadioFoundry) unter dem Namen OpenN8.
  Bedienung, Menüs und Farben sind 1:1 wie am N8-GD-88. Nach dem ersten Wechsel von der alten OpenN8-Version (0.9.x)
  den Codeplug bitte **einmal neu schreiben**.
- **GD-77, GD-77S, DM-1801, DM-1801A und RD-5R** behalten den OpenGD77-Kern (DMR Tier 2, beide Zeitschlitze, FM,
  Hotspot, Talker Alias, APRS, Satelliten, Scan, Last Heard) und haben die N8-GD-88-Optik in Schwarzweiß. Die Bedienung
  der Tasten entspricht OpenGD77; das englische Handbuch dazu liegt unter
  [docs/OpenGD77_User_Guide.md](../../OpenGD77_User_Guide.md). Das RD-5R zeigt wegen des kleineren Displays 3 statt 5
  Menüzeilen.

Auf allen Geräten gilt die **Freifunk-Sperre** wie in [7](#7-freifunk-modus).

![Info](bilder/openn8-cps-info.webp)

## Fehlerbehebung

| Meldung / Problem | Lösung |
|---|---|
| *kein Funkgerät mit OpenN8 am USB* | Gerät eingeschaltet und **nicht** im Bootloader? Kabel prüfen (manche Kabel laden nur). Linux: udev-Regel installiert und Gerät neu angesteckt? |
| *kein Funkgerät im Bootloader-Modus* | Tastenkombination aus [8](#8-bootloader-modus) wiederholen. |
| *kein STM32-Gerät im DFU-Bootloader* | RT3S/DM-1701: aus, PTT + Taste darüber halten, einschalten. Windows: WinUSB per Zadig. |
| *Die gewählte Spender-Datei ist nicht die offizielle …* | GD-77-Familie: genau die GD-77 4.3.6 (`.sgl`) nehmen. |
| *Diese Datei ist keine bekannte Original-Firmware für …* / *Unbekannte Spenderdatei* | RT3S: eine RT3S-/MD-UV380-Original-Firmware wählen; DM-1701: MD-9600 v26.45 oder DM-1701-Original. Die Meldung nennt passende Dateien. |
| *Diese Original-Firmware gehört zu …* | Die Datei ist für das andere Gerät (z. B. RT3S-Firmware bei DM-1701). Passende Datei wählen. |
| *Codec-Bereiche im Image sind nicht leer* | Die Datei ist keine `-nocodec.bin` aus dem Release, sondern schon gepatcht. |
| *Kanal sendet nicht* (Anzeige „Nur RX“) | Freifunk-Regeln: Kanal liegt außerhalb der erlaubten Freifunk-Kanäle oder der Freifunk-Modus ist an. |
| *Listen holen: Fehler* | Internetverbindung prüfen; die übrigen Listen werden trotzdem geladen. |
| macOS: „App ist beschädigt“ | Im Terminal `xattr -cr /Applications/OpenN8-CPS.app` und erneut starten. |

Fehler und Wünsche gern als [Issue](https://github.com/dhartmann1979/OpenN8/issues) melden.
