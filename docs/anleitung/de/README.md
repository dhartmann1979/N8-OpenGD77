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

Oben rechts zeigen Chips, ob ein Funkgerät (**CPS**) oder ein **Bootloader** gefunden wurde und welche **Betriebsart**
(AFU oder Freifunk) im Codeplug steht. Ein Klick auf den Chip schaltet um.

## 3. Gerät und Codeplug

![Gerät](bilder/openn8-cps-geraet.webp)

Funkgerät mit OpenN8 **normal einschalten** und per USB-Programmierkabel verbinden, dann **Geräte suchen**.

1. Unter **Schnittstelle** bleibt meist *automatisch* stehen.
2. **Vom Gerät lesen** liest den Codeplug. Dabei legt der CPS automatisch eine **Sicherung** (`.g77`) an.
3. Rechts unter **Codeplug** stehen Rufzeichen, DMR-ID und wie viele Kanäle, Zonen und Kontakte im Gerät sind.
4. **Aufs Gerät schreiben** überträgt den Codeplug nach einer Rückfrage. Nach einmal Lesen schreibt der CPS nur noch die
   geänderten Bereiche – das geht deutlich schneller. Die Freifunk-Regeln werden dabei immer angewendet.

**Betriebsart:** *AFU* (alle Amateurfunkbänder frei) oder *Freifunk* (nur PMR446 und Freenet), siehe
[7](#7-freifunk-modus). Darunter die **Vorgaben für neue Kanäle**: Leistung, Farbcode und Zeitschlitz, die jeder neu
angelegte Kanal bekommt.

**Grundeinstellungen:** eigenes Rufzeichen, eigene DMR-ID und die gewünschte Betriebsart. Mit dem Haken *Beim Lesen oder
Öffnen eines Codeplugs automatisch übernehmen* landen sie in jedem Codeplug, den du liest oder öffnest, ohne Haken per
**Jetzt übernehmen**. **Sichern …** schreibt die Grundeinstellungen samt Vorgaben, Listen-Einstellungen, eigenem Bandplan
und eigenen Frequenzlisten in eine Datei (`openn8-grundeinstellungen.json`), **Laden …** holt sie zurück, etwa auf einem
zweiten Rechner oder nach einer Neuinstallation. Der API-Schlüssel für repeatermap.de wird nicht mitgesichert.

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
| FM- und DMR-Relais in Deutschland | repeatermap.de: ohne Schlüssel alle Relais im Umkreis von 50 km um deinen Locator, mit eigenem API-Schlüssel die ganze Liste |

**Relais nach Locator (repeatermap.de, ohne API-Schlüssel):** unter *Relaislisten* deinen Locator eintragen (z. B.
`JO41OR`) und **Relais nach Locator holen** drücken. Der CPS übernimmt alle FM- und DMR-Relais im Umkreis von 50 km
(C4FM, D-Star, TETRA usw. können die Geräte nicht und bleiben draußen); **Jetzt aktualisieren** holt sie ohne Schlüssel
ebenfalls um den eingetragenen Locator. Die Seite liefert keinen CTCSS-Ton und keinen Farbcode: FM-Relais kommen ohne
Ton, DMR-Relais mit Farbcode 1 – bitte vor dem Schreiben prüfen. Eine im Browser gespeicherte Suchseite
(`repeatermap.de/search.php?q=…`, HTML) lässt sich auch mit **RepeaterMap-Datei …** einlesen, ebenso JSON und CSV.

![Relais um den Locator aus repeatermap.de](bilder/openn8-cps-relais-locator.webp)

Auf der Startseite zeigt **Relais in meiner Nähe …** die geholten Relais nach Entfernung sortiert; markieren und
**Ausgewählte hinzufügen** legt sie als Kanäle an.

**DMR-IDs ins Gerät:** unter *Anzeige* wählen, ob das Gerät Rufzeichen und Vorname (etwa 16.000 Einträge) oder nur das
Rufzeichen (etwa 21.800 Einträge) zeigt. Passen nicht alle hinein, kommen die bevorzugten ID-Anfänge zuerst
(voreingestellt: Deutschland, Österreich, Schweiz). **DMR-IDs schreiben** überträgt die Liste.

Darunter: eigene **Relaislisten** als CSV einlesen, **eigene Frequenzlisten** anlegen und der **Bandplan** für 2 m,
70 cm und die lizenzfreien Bänder.

**Eigener Band- oder Frequenzplan:** **Bandplan exportieren …** speichert den aktuellen Plan als CSV
(`Name;von MHz;bis MHz;Senden;Hinweis`, Senden = `afu`, `pmr446`, `freenet` oder `nein`). Die Datei lässt sich in einer
Tabellenkalkulation ändern und mit **Bandplan einlesen …** übernehmen (JSON geht auch). **Mitgelieferten Plan nehmen**
schaltet zurück. Der Bandplan steuert die Anzeige und *Aus Bandplan*; die Freifunk-Grenzen auf PMR446 und Freenet gelten
immer, egal was im Plan steht.

## 7. Freifunk-Modus

OpenN8 kennt zwei **Betriebsarten**:

| Betriebsart | Senden | Anzeige am Gerät |
|---|---|---|
| **AFU** | auf allen Amateurfunkbändern (mit Zulassung), dazu PMR446 und Freenet mit deren Grenzen | `AFU` in der Statusleiste |
| **Freifunk** | **nur** auf PMR446 und Freenet, auch im VFO | `FREI` in der Statusleiste |

**Empfangen geht immer überall.** Umschalten lässt sich an drei Stellen:

- **im CPS** oben über den Chip *Betriebsart* oder unter *Gerät > Betriebsart*; die Betriebsart wird beim nächsten
  Schreiben übertragen,
- **an der GD-77-Familie** unter *Menü > Optionen > Radio Optionen > Betriebsart* mit ◀ ▶, dann **Grün**,
- **an RT3S und DM-1701** im Menü in der vierten Zeile (*Amateurfunk* bzw. *Freifunk*) mit **OK**; die Zeile hat keine
  Ziffer, damit niemand versehentlich umschaltet.

Die Betriebsart steht im Codeplug. Liest der CPS ein Gerät, übernimmt er, was am Gerät eingestellt ist. Kanäle außerhalb
von PMR446 und Freenet bleiben im Freifunk-Modus im Codeplug; die Firmware sperrt nur das Senden. Nach dem Umschalten auf
AFU darf das Gerät dort sofort wieder senden.

Unabhängig von der Betriebsart gilt immer, im CPS und fest in der Firmware (nicht abschaltbar):

| Band | Kanäle | Betriebsart | höchstens |
|---|---|---|---|
| **PMR446** | 16 Kanäle, 446,00625–446,19375 MHz, 12,5 kHz | FM und DMR (direkt, ohne Relais) | **500 mW** |
| **Freenet** | 6 Kanäle, 149,025–149,1125 MHz, 12,5 kHz | FM und DMR (direkt, ohne Relais) | **1 W** |

Grundlage für Freenet ist die Allgemeinzuteilung der Bundesnetzagentur Vfg. 45/2025 (gültig bis 30.09.2035). Sie erlaubt
1 W ERP, im 10-km-Streifen an der Grenze zu Belgien und Polen nur 0,5 W; dort bitte die Leistung selbst auf 500 mW
stellen. Freenet ist nur für Handfunkgeräte ohne Außenantenne und ohne Relais zugelassen. Die Leistungsstufen der Geräte
sind Sendeleistung am Antennenanschluss; mit der Gummiantenne liegt die abgestrahlte Leistung (ERP) darunter.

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
auf RT3S/DM-1701 auch die gleichen Farben: blasse Blautöne, ein blasses Dunkelblau als Hintergrund und darüber
hellere Blauabstufungen (Farbschema „N8“, *Einstellungen › Anzeige*). Die Bilder sind am Rechner aus dem Firmware-Code erzeugt (kein Foto vom Gerät).

| | GD-77-Familie (128×64, einfarbig) | RT3S (160×128, Farbe) |
|---|---|---|
| Startanzeige DMR | ![](../../screenshots/openn8-gd77-start-dmr.png) | ![](../../screenshots/openn8-rt3s-start-dmr.png) |
| Startanzeige FM | ![](../../screenshots/openn8-gd77-start-fm.png) | ![](../../screenshots/openn8-rt3s-start-fm.png) |
| Eingehender Ruf | ![](../../screenshots/openn8-gd77-anruf.png) | ![](../../screenshots/openn8-rt3s-anruf.png) |
| Senden | ![](../../screenshots/openn8-gd77-senden.png) | ![](../../screenshots/openn8-rt3s-senden.png) |
| Menü | ![](../../screenshots/openn8-gd77-menue.png) | ![](../../screenshots/openn8-rt3s-menue.png) |
| Zweikanal (Dual Watch) | ![](../../screenshots/openn8-gd77-dual.png) | ![](../../screenshots/openn8-rt3s-dual.png) |
| Zweikanal: Ruf / Senden | ![](../../screenshots/openn8-gd77-dual-empfang.png) | ![](../../screenshots/openn8-rt3s-dual-senden.png) |

**Aufbau der Startanzeige:** oben die Statusleiste (Betriebsart, Zeitschlitz, Akku), darunter groß der Kanalname, die
Zeile „Empfang“/„SPRICHT“ mit Rufzeichen, Chips für TG, Farbcode und Leistung, unten die letzte Aktivität und die
Tastenhilfe („Grün Menü“, „Rot VFO“ bzw. „Rot Kanal“). Beim Senden erscheint groß **TX** mit Ziel und Zeit, „PTT
loslassen zum Beenden“. Menüs sind nummeriert; der gewählte Eintrag ist ein voller heller Balken, unten steht „Grün OK“
und „Rot Zurück“.

**Zweikanal-Anzeige (wie am N8-GD-88):** Im Zweikanal-Betrieb zeigt die Startanzeige beide Kanäle A und B. Auf
RT3S und DM-1701 ist der gewählte Kanal groß: Kennung A/B, Nummer und Name, rechts **PTT**, darunter die Frequenz in
großer Schrift mit „MHz“, Zone und Leistung, dann Sprechziel oder Ton und Bandbreite und rechts „Gehört … her“, darunter
das S-Meter (beim Senden MIC, bei einem DMR-Ruf BER). Unter einem Strich der andere Kanal klein mit Frequenz, Sprechziel,
„Gehört … her“ und eigenem S-Meter, ganz unten „# Optionen“ / „Zurück stopp“ (beim Senden darüber „SPRICHT auf A“
mit der Sprechzeit). Einschalten: `*`
(Schnelleinstellungen) und **7 Dual**, oder die Sprechziel-Taste lang drücken. Die GD-77-Familie zeigt bei OpenGD77s
Dual Watch (VFO A und B, im VFO-Schnellmenü „Dual Watch“) die beiden VFOs als Felder A und B wie die 128×64-Anzeige des
N8-GD-88, mit **PTT**/**RX** und „Gehört … her“; eine beliebige Taste beendet Dual Watch.

**S-Meter und Rauschpegel (RT3S, DM-1701):** Die Startanzeige hat immer ein S-Meter, auch im Einkanal-Betrieb
(ganz unten über der Tastenhilfe), im Zweikanal-Betrieb eins je Kanal. Die Signalbalken in der Statusleiste entfallen
dafür. Ihr Wert, der Pegel, den der Empfänger gerade misst, steht als **blasser grauer Schatten** im S-Meter (im
Zweikanal-Betrieb in dem des oberen, großen Kanals): Ohne Ruf zeigt er den Rauschpegel, bei einem Ruf leuchten die
Segmente farbig (grün, ab S9 gelb, ab +40 rot). Die Zeile „Empfang auf A“ unter den Kanälen gibt es nicht mehr.

**Zwei Grundlagen, eine Oberfläche:**

- **RT3S (auch 10 W) und DM-1701/RT84** laufen jetzt mit der **N8-GD-88-Firmware** (RadioFoundry) unter dem Namen OpenN8.
  Bedienung, Menüs und Farben sind 1:1 wie am N8-GD-88. Nach dem ersten Wechsel von der alten OpenN8-Version (0.9.x)
  den Codeplug bitte **einmal neu schreiben**.
- **GD-77, GD-77S, DM-1801, DM-1801A und RD-5R** behalten den OpenGD77-Kern (DMR Tier 2, beide Zeitschlitze, FM,
  Hotspot, Talker Alias, APRS, Satelliten, Scan, Last Heard) und haben die N8-GD-88-Optik in Schwarzweiß. Die Bedienung
  der Tasten entspricht OpenGD77; das englische Handbuch dazu liegt unter
  [docs/OpenGD77_User_Guide.md](../../OpenGD77_User_Guide.md). Das RD-5R zeigt wegen des kleineren Displays 3 statt 5
  Menüzeilen.

Auf allen Geräten gilt die **Freifunk-Sperre** wie in [7](#7-freifunk-modus). Die Betriebsart steht oben in der
Statusleiste (`AFU` oder `FREI`) und lässt sich am Gerät umschalten:

| Betriebsart umschalten (GD-77) | Freifunk-Modus auf PMR446 |
|---|---|
| ![](../../screenshots/openn8-gd77-betriebsart.png) | ![](../../screenshots/openn8-gd77-freifunk.png) |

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
| *Kanal sendet nicht* (Anzeige „Nur RX“) | Freifunk-Regeln: Kanal liegt zwischen den PMR446-/Freenet-Kanälen oder hat 25 kHz, oder die Betriebsart ist Freifunk (`FREI` oben im Display): auf AFU umschalten. |
| *Keine OpenN8-Grundeinstellungen-Datei* | Nur Dateien laden, die mit **Sichern …** erzeugt wurden. |
| *Keine Bänder erkannt* | Bandplan-CSV braucht die Spalten Name; von MHz; bis MHz; Senden; Hinweis. Am besten erst exportieren und dann ändern. |
| *Listen holen: Fehler* | Internetverbindung prüfen; die übrigen Listen werden trotzdem geladen. |
| macOS: „App ist beschädigt“ | Im Terminal `xattr -cr /Applications/OpenN8-CPS.app` und erneut starten. |

Fehler und Wünsche gern als [Issue](https://github.com/dhartmann1979/OpenN8/issues) melden.
