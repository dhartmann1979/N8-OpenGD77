# Changelog

## v0.14.1

### Farben wie am N8-GD-88 (RT3S, RT3S 10 W, DM-1701)
- Das Standard-Farbschema „N8“ ist jetzt in **blassen Blautönen** gehalten wie auf dem Display des N8-GD-88: blasses
  Dunkelblau als Hintergrund, darüber hellere Blauabstufungen für S-Meter-Felder, Tastenhilfe, Trennlinien und
  unbeleuchtete Segmente. Schrift weiß bzw. hellblau, Senden rot, Empfang grün und Warnungen gelb bleiben.

## v0.14.0

### S-Meter mit Rauschpegel statt Signalbalken (RT3S, RT3S 10 W, DM-1701)
- **Zweikanal-Anzeige:** Die Zeile „Empfang auf A“ unter den Kanälen entfällt, jeder Kanal hat sein eigenes S-Meter.
  Nur beim Senden steht dort „SPRICHT auf A“ mit der Sprechzeit.
- **Statusleiste:** Die Signalbalken vor dem Akku entfallen auf der Startanzeige. Ihr Wert erscheint als blasser grauer
  Schatten im S-Meter (Zweikanal: im oberen, großen Kanal) und zeigt ohne Ruf den Rauschpegel; ein Ruf leuchtet farbig darüber.
- **Einkanal-Anzeige (Simplex):** jetzt auch mit S-Meter, eine Zeile über der Tastenhilfe, mit demselben Rauschschatten.
  Die Empfangszeile darüber nennt dann nur noch „Empfang“ bzw. „Squelch offen“.

## v0.13.0

### Hauptanzeige wie am N8-GD-88 (Zweikanal)
- **RT3S, RT3S 10 W, DM-1701:** neuer N8-GD-88-Stand (v26.12b13) und die Zweikanal-Hauptanzeige nach dem Vorbild des
  N8-GD-88 jetzt auch auf dem 160×128-Display: gewählter Kanal groß (A/B, Nummer, Name, **PTT**, große Frequenz mit MHz,
  Zone und Leistung, Ton/Bandbreite bzw. Sprechziel, „Gehört … her“, S-Meter), darunter der andere Kanal klein mit
  eigenem S-Meter, der letzte Ruf und „# Optionen / Zurück stopp“. Einschalten: `*` und **7 Dual**.
- Die kleine Schrift auf RT3S/DM-1701 kann jetzt **ä, ö, ü, Ä, Ö, Ü und ß** („Gehört“ statt „Gehort“).
- **GD-77, GD-77S, DM-1801/A, RD-5R:** Dual Watch (VFO A und B) zeigt beide VFOs als Felder A und B wie die
  128×64-Anzeige des N8-GD-88, mit **PTT**/**RX**, Ton bzw. Zeitschlitz/Farbcode und „Gehört … her“; in der Statusleiste
  steht **DUAL**.
- Betriebsart AFU/Freifunk: Eine Umstellung im OpenN8-CPS wird auf RT3S/DM-1701 jetzt auch in die
  Codeplug-Einstellung des N8-GD-88 übernommen, damit sie beim nächsten Codeplug-Schreiben nicht zurückspringt.
- Mit dem neuen N8-GD-88-Stand kommt auf RT3S/DM-1701 der Schalter **Grenzstreifen BE/PL** (*Einstellungen › Sprechen &
  Hören*): innerhalb von 10 km zur Grenze nach Belgien oder Polen sendet Freenet höchstens mit 500 mW (Vfg. 45/2025).

## v0.12.0

### OpenN8-CPS: Relais von RepeaterMap nach Locator
- **Ohne API-Schlüssel:** unter *Listen > Relaislisten* den eigenen Locator eintragen und **Relais nach Locator holen** –
  der CPS übernimmt alle FM- und DMR-Relais im Umkreis von 50 km von repeatermap.de (Umkreissuche
  `search.php?q=<Locator>`), mit Ort, Locator-Position und Entfernung. Ein- und Ausgabe werden richtig herum
  übernommen (das Gerät empfängt die Relais-Ausgabe).
- **Jetzt aktualisieren** nutzt die Umkreissuche automatisch, wenn kein API-Schlüssel, aber ein Locator eingetragen ist.
- **RepeaterMap-Datei …** liest jetzt auch eine gespeicherte Suchseite (HTML).
- Hinweis: Die Suchseite nennt weder CTCSS-Ton noch Farbcode; FM-Relais kommen ohne Ton, DMR-Relais mit Farbcode 1.

## v0.11.0

### Betriebsart AFU / Freifunk
- **Am Gerät umschaltbar:** GD-77, GD-77S, DM-1801/A und RD-5R unter *Menü > Optionen > Radio Optionen > Betriebsart*, RT3S und
  DM-1701 im Menü (Zeile *Amateurfunk*/*Freifunk*). Die Statusleiste zeigt `AFU` oder `FREI`.
- **AFU:** alle Amateurfunkbänder frei. **Freifunk:** gesendet wird nur auf PMR446 und Freenet, auch im VFO. Empfangen
  geht immer überall.
- Die Betriebsart steht im Codeplug: der OpenN8-CPS setzt sie beim Schreiben, liest sie vom Gerät, und eine Umschaltung
  am Gerät landet wieder im Codeplug. Kanäle außerhalb von PMR446/Freenet bleiben im Freifunk-Modus sendefähig im
  Codeplug, die Firmware sperrt nur; nach dem Zurückschalten auf AFU senden sie wieder.

### Freifunk-Grenzen nach Vfg. 45/2025
- **Freenet:** jetzt FM **und DMR** (direkt) mit höchstens **1 W** (bisher nur FM, 500 mW), gemäß der neuen
  Allgemeinzuteilung der Bundesnetzagentur (gültig bis 30.09.2035). Neue Frequenzliste *Freenet DMR*.
- **PMR446:** unverändert 16 Kanäle, FM und DMR, höchstens 500 mW.
- Beide Grenzen sind fest in Firmware und CPS und nicht abschaltbar.

### OpenN8-CPS
- **Grundeinstellungen** unter *Gerät*: eigenes Rufzeichen, DMR-ID, Betriebsart, Vorgaben für neue Kanäle (Leistung,
  Farbcode, Zeitschlitz). **Sichern …** / **Laden …** als Datei samt Listen-Einstellungen, eigenem Bandplan und eigenen
  Frequenzlisten; auf Wunsch automatisch in jeden gelesenen oder geöffneten Codeplug übernehmen.
- **Eigener Band- und Frequenzplan:** Bandplan als CSV exportieren, ändern und wieder einlesen (auch JSON), zurück zum
  mitgelieferten Plan per Klick.
- **RepeaterMap-Import aus Datei** (JSON oder CSV), ohne API-Schlüssel.
- Betriebsart-Chip oben (AFU/Freifunk) statt „Freifunk an/aus“.

## v0.10.0

### OpenN8 DMR Firmware: Optik wie N8-GD-88
- **RT3S (auch 10 W) und DM-1701/RT84 laufen jetzt auf der N8-GD-88-Firmware** (RadioFoundry) unter dem Namen OpenN8:
  Startanzeige, Statusleiste, Menüs, Schriften und Farben sind 1:1 wie am N8-GD-88. Dateien bleiben
  `OpenN8-RT3S-nocodec.bin`, `OpenN8-RT3S-10W-nocodec.bin` und `OpenN8-DM1701-nocodec.bin`.
- **GD-77, GD-77S, DM-1801, DM-1801A und RD-5R** behalten den OpenGD77-Kern, bekommen aber das N8-GD-88-Layout in
  Schwarzweiß: Statusleiste mit Betriebsart, Zeitschlitz und Akku, großer Kanalname, „Empfang“/„SPRICHT“, Chips für
  TG, Farbcode und Leistung, Aktivitätszeile, Tastenhilfe („Grün Menü“, „Rot VFO“), großes **TX** beim Senden,
  nummerierte Menüs mit vollem Auswahlbalken und „Grün OK“/„Rot Zurück“. Schriften: Spleen 5×8, 6×12, 8×16 wie am GD-88.
- Nach dem Wechsel von OpenN8 0.9.x auf RT3S/DM-1701 den Codeplug bitte einmal neu schreiben.

### OpenN8-CPS
- **Neue Codec-Spender für RT3S und DM-1701:** RT3S nimmt jetzt eine Original-Firmware für RT3S bzw. MD-UV380/390
  (auch 10 W), DM-1701 die TYT MD-9600 v26.45 oder eine DM-1701-Original-Firmware. Der CPS erkennt die Datei an der
  Prüfsumme, zeigt ihren Namen und setzt den Codec lokal ein; jeder verschobene Block wird gegen eine Prüfsumme geprüft.
- Handbuch Kapitel 9 und 10 mit neuen Bildern von GD-77 und RT3S.

## v0.9.1

### OpenN8-CPS
- **Fehler behoben: Flashen, Codeplug lesen/schreiben und DMR-IDs schreiben brachen unter Windows, macOS und Linux mit
  „Illegal argument in isolate message: object is unsendable … FfiDatabase“ ab.** Die USB-Aufgabe läuft in einem
  Hintergrund-Isolate und hat dabei versehentlich die Fortschrittsanzeige samt SQLite-Datenbank mitgenommen. Jetzt
  bekommt das Isolate nur noch die Aufgabe und einen Kanal für den Fortschritt. Ein Test sichert das ab.
- Gleiche Absicherung für „Listen holen“ und das Zusammenstellen der DMR-IDs.

## v0.9.0

### OpenN8 DMR Firmware für alle Geräte
- **Eine Firmware, eine Oberfläche:** OpenN8 gibt es jetzt für **GD-77, GD-77S, DM-1801, DM-1801A, RD-5R, Retevis RT3S
  (MD-UV380/390, auch 10 W) und Baofeng DM-1701 (RT84)** – überall mit N8-Startbild „OpenN8“, Info „OpenN8“ und fest
  eingebauter Freifunk-Sperre. Dateien: `OpenN8-<Gerät>-nocodec.bin`.
- Die GD-77-Familie baut auf dem OpenGD77-Stand von 2023 auf (Codec-Spender GD-77 4.3.6), RT3S und DM-1701 auf dem
  STM32-Stand R20260131 (Codec-Spender TYT MD-9600 v26.45).
- **Neuer Name:** Das Projekt heißt jetzt **OpenN8 DMR Firmware**, das Repository `dhartmann1979/OpenN8`.

### OpenN8-CPS
- Der CPS heißt jetzt **OpenN8-CPS**, mit neuem Iconset und Banner. Dateien: `OpenN8-CPS-windows-x64.zip`,
  `OpenN8-CPS-macos.dmg`, `OpenN8-CPS-linux-x64.tar.gz`, `OpenN8-CPS-android.apk`, udev-Regel `99-openn8.rules`.
- Der Flasher lädt für jedes Gerät die OpenN8-Firmware direkt aus dem GitHub-Release und fragt nach dem passenden
  Codec-Spender (GD-77 4.3.6 oder TYT MD-9600 v26.45). Beide werden lokal gemerkt und nie hochgeladen.

### Aufgeräumt
- Aus den Builds entfernt: OpenGD77 Stand 2022, N8-OpenGD77-NEXT (jetzt OpenN8), OpenRTX, N8-DMR-RTX und der alte CPS in
  Rust/Tauri. Ihr Stand bleibt in der Git-Historie und in den Releases bis v0.8.0.
- **Nicht mehr unterstützt:** TYT MD-9600 und MD-380/390 – für sie gibt es keinen baubaren OpenGD77-Quellcode.
- Handbuch, README, Screenshots und Lizenzhinweise neu geschrieben.

## v0.8.0

### OpenN8: OpenGD77 für Retevis RT3S und Baofeng DM-1701 im N8-Design
- **Neue Firmware-Linie OpenN8** auf Basis des OpenGD77-Quellcodes für die STM32-Geräte, den das OpenGD77-Team im
  Januar 2026 veröffentlicht hat (Stand R20260131): DMR, FM, Hotspot, APRS, GPS (RT3S) und alles Weitere aus OpenGD77.
- **N8-Design:** Standard-Theme in den N8-Farben (Nachthimmel, Glasflächen, Akzent #5ac8fa) für Tag und Nacht,
  Startbild mit Glaskarte, Mond und Schriftzug „OpenN8“, Info-Bildschirm „OpenN8“. Das Theme bleibt am Gerät änderbar.
- **Freifunk-Sperre** fest eingebaut, wie bei N8-OpenGD77: PMR446 und Freenet nur auf zugelassenen Kanälen, 12,5 kHz,
  höchstens 500 mW, Freenet nur FM; im Freifunk-Modus des CPS wird nur dort gesendet. Empfang überall.
- **Dateien:** `OpenN8-RT3S-nocodec.bin` (RT3S / MD-UV380/390), `OpenN8-RT3S-10W-nocodec.bin` (MD-UV380/390 Plus 10 W),
  `OpenN8-DM1701-nocodec.bin` (DM-1701 / RT84). Ohne AMBE-Codec, das prüft die CI bei jedem Build.
- Lizenz wie OpenGD77: nur nicht-kommerziell. Noch nicht auf echter Hardware getestet.

### N8-CPS (Dart)
- **OpenN8 im Flasher:** RT3S, RT3S 10 W und DM-1701 wählen, Firmware „OpenN8“ direkt aus dem GitHub-Release laden und
  flashen. Der Codec wird lokal aus der offiziellen **TYT MD-9600 Firmware v26.45** eingesetzt (Prüfsumme wird
  kontrolliert, Datei wird nur einmal gewählt und lokal gemerkt, nie hochgeladen).
- Codeplug, TG-Liste der N8schicht und DMR-IDs von FreeRadioID.net gehen über dasselbe USB-Protokoll wie beim GD-77.

## v0.7.0

### N8-DMR-RTX 0.5: DMR-Empfang mit dem N8-Vocoder (Testfassung)
- **DMR-Empfang auf RT3S/MD-UV380 und DM-1701:** eigener Treiber für den HR-C6000 nach dessen Handbuch (Layer 2,
  passiver Empfang), Voice-LC-Header mit Talkgroup oder Privatruf und DMR-ID, Sprach-Bursts mit FEC-Prüfung,
  Späteinstieg in laufende Rufe, Ende per Terminator. Die Sprache dekodiert der freie **N8-Vocoder** (GPL-3.0) direkt im
  Funkgerät, kein Hersteller-Codec nötig.
- **Rufkarte im N8-Design** statt der Frequenz (TG/PC, „von“ DMR-ID, Zeitschlitz) und eine Diagnosezeile zum Einmessen.
- Bedienung: MONI+5 Betriebsart FM/DMR/M17, MONI+1 Farbcode, MONI+3 Zeitschlitz. Senden in DMR und die Auswahl nach
  Zeitschlitz folgen. Noch nicht auf echter Hardware getestet.
- **Baofeng DM-1701 / Retevis RT84** neu: `N8-DMR-RTX-DM1701.bin`.

### Neuer N8-CPS in Dart/Flutter (Vorschau)
- **Flasher und Kanal-Editor komplett neu in reinem Dart** – eine App für **Windows, macOS, Linux und Android**
  (Android per USB-OTG-Kabel). Alles aus dem bisherigen CPS ist dabei: die einfache Startseite mit Meine Frequenzen,
  Talkgroups und DMR-IDs, Kanäle mit Sammelbearbeitung, Zonen, Kontakte, RX-Gruppen, Listen von FreeRadioID.net und
  der N8schicht, eigene Relaislisten, Freifunk-Modus, CSV/qdmr-Austausch, Firmware flashen (MK22 und STM32).
- **Schneller über USB:** Beim Schreiben überträgt der CPS nur noch EEPROM-Blöcke und Flash-Sektoren, die sich
  gegenüber dem zuletzt gelesenen Stand geändert haben – eine kleine Änderung am Kanal ist in Sekunden im Gerät.
  STM32-Flashen spart die doppelte Zustandsabfrage je Block. Gerätezugriff, Listen-Download und DMR-ID-Aufbau laufen im
  Hintergrund, die Oberfläche bleibt flüssig.
- **N8-Iconset und Banner-Logo:** 33 eigene Symbole, neues App-Symbol und Banner, Glas-Design wie Portal und Hotspot.
- **Kanal-Editor** mit Bandwahl und Live-Hinweisen: Freifunk-Kanalname, Sendeband, „nur Empfang“, wenn außerhalb.
  Der Freifunk-Modus lässt beim Senden nie mehr Leistung oder Frequenz zu als erlaubt, empfangen geht überall.
- **Firmware direkt aus GitHub:** Funkgerät wählen (GD-77, GD-77S, DM-1801/A, RD-5R, RT3S/MD-UV380, DM-1701, MD-9600,
  MD-380), der CPS zeigt die Firmware des neuesten Releases (N8-DMR-RTX, N8-OpenGD77-NEXT, N8-OpenGD77, OpenRTX), lädt sie
  und flasht sie in einem Rutsch. Die offizielle GD-77-Firmware für den Codec wird nur einmal gewählt und lokal gemerkt.
- **DMR im Kanal-Editor:** Ziel direkt als Talkgroup, Private Call oder All Call eintragen (Kontakt wird angelegt),
  **dAPRS in-band** über Talker Alias je Zeitschlitz (APRS-Position, Text oder beides), eigene DMR-ID pro Kanal, VOX,
  Talkaround, Quittungston und Eco-Modus. Gilt für N8-OpenGD77-NEXT.
- Bluetooth-Flashen gibt es nicht: GD-77, DM-1801, RD-5R und die TYT-Geräte haben kein Bluetooth im Bootloader.
- Datenbank und Codeplug-Format sind bitgleich zum bisherigen CPS (automatische Tests gegen den Rust-Kern).
- Dateien: `N8-CPS-Dart-windows-x64.zip`, `N8-CPS-Dart-macos.dmg`, `N8-CPS-Dart-linux-x64.tar.gz`,
  `N8-CPS-Dart-android.apk`. Der bisherige CPS bleibt parallel in den Releases, bis der neue an allen Geräten getestet ist.

## v0.6.2

### N8-DMR-RTX 0.4: Hauptmenü mit Symbolen
- **Symbol-Menü** statt Liste, mit eigenen N8-Symbolen für Squelch, Bänke, Kanäle, Kontakte, GPS, SMS, Optionen,
  Info und Über. Auf dem RT3S farbige Glas-Kacheln wie App-Symbole (3x2 je Seite) mit leuchtender N8-Blau-Auswahl, auf
  GD-77/DM-1801 vier Symbole je Seite mit invertierter Auswahl und dem Namen darunter. Seitenpunkte unten.
- Bedienung: ◄/► ein Symbol weiter, ▲/▼ eine Zeile, Menütaste öffnet.
- **Baofeng DM-1701 / Retevis RT84** als eigenes Ziel: `N8-DMR-RTX-DM1701.bin` (STM32-Rohimage ab 0x0800C000, Flashen per
  USB-DFU mit dem N8-CPS).

## v0.6.1

### N8-DMR-RTX 0.3: N8-Design und Squelch im Hauptmenü
- **N8-Design wie im N8-CPS:** Nachthimmel mit weichen Lichtern (blau, violett, grün, ohne Farbstufen dank Dithering),
  Glas-Karten mit runden Ecken für Frequenz und S-Meter, Pillen für Betriebsart, Ton, Kanal und Freifunk, Akku-Pille,
  Menüauswahl als runde N8-Blau-Pille mit Glanzkante, neue GPS-Seite mit Kompass, Positions-Karte und
  Satelliten-Balken, Startgrafik mit Farbverlauf-Balken und Rufzeichen-Pille.
- **S-Meter mit Farbverlauf:** Blau bis S5, Grün bei S9, Bernstein und Rot darüber, S-Stufe und dBm als Text,
  Squelch-Marke als Dreieck.
- **Squelch im Hauptmenü:** erster Menüpunkt mit großer Stufenanzeige, Segmentleiste und Live-S-Meter.
- GD-77/DM-1801: Mondsichel in der Kopfzeile, Betriebsart als Pille, runde Auswahl, Squelch-Seite.
- **DMR:** wird gerade gebaut (Empfang zuerst), siehe Fahrplan in `firmware/N8-DMR-RTX.md`.

## v0.6.0

### N8-CPS: einfacher und im N8-Design
- **Neue Startseite** mit allem Wichtigen auf einen Blick: vier Schritte (Gerät lesen, Rufzeichen und DMR-ID, Listen
  wählen, schreiben) und drei Kacheln für **Meine Frequenzen**, **Talkgroups** und **DMR-IDs**.
- **Frequenzlisten mit einem Klick:** jede Liste ist ein Knopf und kommt als eigene Zone ins Gerät, nochmal klicken
  nimmt sie wieder heraus. Relais in der Nähe direkt über den Locator.
- **Talkgroups** von FreeRadioID.net und der N8schicht suchen und antippen oder alle auf einmal übernehmen.
- **DMR-IDs** von **FreeRadioID.net** und neu **Die N8schicht** (eigene Nutzerliste). RadioID.net wird nur noch im
  Expertenmodus zusätzlich geladen, FreeRadioID enthält die Amateurfunk-IDs bereits.
- **Expertenmodus:** Zonen, Kontakte, RX-Gruppen, Listen, Sammelbearbeitung und Austausch sind standardmäßig
  ausgeblendet und kommen mit einem Klick auf „Experte“ zurück.
- **Optik:** N8-Farbverlauf in Kopfzeile und Reitern, Kacheln mit Farbkante und Leuchten, größere Bedienelemente.
- Handbuch mit neuem Schnellstart, Screenshots aktualisiert.

## v0.5.0

### N8-CPS: Kanaleditor, Frequenz-, Band- und Relaislisten
- **Kanaleditor:** Filter nach FM/DMR und Band, Sortieren per Klick auf die Spalte, Mehrfachauswahl (Umschalt/Strg).
  Für viele Kanäle auf einmal Leistung, Art, Zeitschlitz, Colorcode und „nur Empfang“ setzen, in eine Zone legen,
  duplizieren, löschen oder als eigene Liste speichern. „Neu nummerieren“ schließt Lücken.
- **Relaislisten analog und digital:** neben RadioID und FreeRadioID (DMR) jetzt auch FM- und DMR-Relais von
  **repeatermap.de** (mit eigenem API-Schlüssel) und eigene Relaislisten als CSV, z. B. vom Distrikt. FM-Relais bringen
  ihren CTCSS-Ton mit.
- **Umkreissuche:** eigenen Locator eintragen, Relais im Umkreis von 25 bis 200 km nach Entfernung sortiert.
- **Neue Frequenzlisten:** komplettes 2-m- und 70-cm-Relaisraster (FM und DMR, mit Ablage), Satelliten SO-50, AO-91,
  PO-101 und ISS-APRS. **Eigene Listen** aus markierten Kanälen oder einer CSV.
- **Austausch:** Kanäle als CSV exportieren und einlesen, fremde Listen (z. B. CHIRP) werden erkannt.
- **Retevis RT3S / MD-UV380 und andere:** Codeplug als **qdmr-Datei** exportieren, um dieselben Kanäle mit
  Herstellerfirmware zu nutzen. Freifunk-Kanäle stehen dort immer auf „nur Empfang“. Der direkte Codeplug für die
  N8-Firmware auf dem RT3S folgt.
- Datenbank wird automatisch auf das neue Format gebracht, nichts geht verloren.
- Handbuch und Screenshots aktualisiert.

## v0.4.2

### N8-DMR-RTX 0.2: Retevis RT3S im N8-Farbdesign
- **Retevis RT3S / TYT MD-UV380/390** als neues Gerät für N8-DMR-RTX: `N8-DMR-RTX-RT3S-MD-UV380.bin`, mit **GPS**
  (Position, Höhe, Geschwindigkeit, Satelliten, Kompass, Uhrzeit aus GPS). Vorschau mit FM, DMR folgt.
- **N8-Farbdesign** für Farbdisplays: Nachtblau-Verlauf, Glas-Kopfzeile, N8-Blau für Auswahlbalken, Betriebsart,
  Trennlinien und Kompass, Startgrafik in Farbe.
- **Fahrplan:** DMR-APRS kommt mit DMR-Senden, inband im Sprachdurchgang (Embedded-LC) und als Datenpaket an eine
  Talkgroup oder einen Privatruf (z. B. APRS-Gateway).

### N8-CPS
- Erkennt `N8-DMR-RTX-RT3S-*.bin` und wählt automatisch *TYT MD-UV380/390 / Retevis RT3S* zum Flashen per USB-DFU.
- Handbuch: RT3S flashen, Screenshots im Farbdesign, GPS-Fehlerbehebung.

## v0.4.1

### N8-CPS: STM32-Geräte flashen
- **DM-1701, MD-UV380/390, MD-9600 und MD-380/390 direkt im CPS flashen** über ihren Hersteller-Bootloader
  (USB-DFU `0483:df11`). Bisher erkannte der CPS diese Geräte nicht.
- Nimmt die `N8-OpenRTX-<Gerät>.wrapped.bin` aus dem Release oder ein rohes Image ab `0x0800C000` (z. B. eine eigene
  OpenDM1701-Datei), das lokal mit dem Modellschlüssel verschlüsselt wird.
- Sicher: Der Bootloader wird nie gelöscht, nur die belegten Sektoren werden gelöscht, eine Datei für ein anderes
  Modell wird abgelehnt. Der CPS zeigt die Modellkennung des Bootloaders an.
- Linux: udev-Regel für `0483:df11`. Windows: WinUSB-Treiber per Zadig (einmalig).
- Kommandozeile: `n8gd77 flash-stm <datei> -r DM1701`.

### Prüfung und Korrekturen
- Codeplug-Prüfung vor dem Schreiben erweitert: fehlende oder zu große Frequenzen, Zonen mit nicht vorhandenen Kanälen
  (konnten Zonen vorzeitig beenden), Kanäle mit fehlendem Kontakt oder fehlender RX-Gruppe, RX-Gruppen mit fehlenden
  Kontakten werden gemeldet statt still falsch geschrieben.
- Listen-Downloads (DMR-IDs, Relais, Talkgroups) mit Zeitlimits, der CPS hängt bei schlechter Verbindung nicht mehr.
- Handbuch: neuer Ablauf für STM32-Geräte und Fehlerbehebung.

## v0.4.0

### Neu: N8-DMR-RTX, die eigene N8-Firmware (Vorschau)
- **Ohne OpenGD77-Code und ohne Hersteller-Codec:** neue Firmware auf Basis von OpenRTX (GPL-3.0) für **GD-77 und
  DM-1801**. Sie kann damit später den freien **N8-Vocoder** für DMR mitbringen und frei verteilt werden.
- **Startgrafik im N8-Design:** Mondsichel und N8 bauen sich mit Abtastkante auf, darunter ein Balken und das Rufzeichen.
- **Flüssiges S-Meter:** ca. 30 Bilder pro Sekunde, stufenlos statt ganzer S-Stufen, gedämpft wie ein Zeigerinstrument
  und mit Spitzenwert-Marke.
- **Deutsche Menüs**, Sprachansagen funktionieren weiter.
- **Freifunk-Sperre** neu geschrieben: PMR446 (FM und DMR) und Freenet (nur FM) nur auf den zugelassenen Kanälen, mit
  12,5 kHz und höchstens 500 mW. Freifunk-Modus unter *Einstellungen › Funk › Freifunk*.
- **Vorschau: nur FM, noch kein DMR.** Bisher nur im Emulator getestet. Die bisherigen N8-OpenGD77-Firmwares bleiben
  unverändert im Release.
- Speicher auf dem GD-77: 185 KB von 494 KB Flash belegt, Platz für Vocoder und DMR ist da.
- CI baut die Firmware, testet die Freifunk-Sperre und prüft, dass kein OpenGD77-Code enthalten ist.

### N8-CPS
- Flasht N8-DMR-RTX-Images ohne offizielle Firmware als Codec-Spender und zeigt das beim Auswählen an.


## v0.3.1

### N8-CPS: Listen und Bänder direkt im Codeplug-Editor
- **Relaisliste nach Band filtern** (2 m, 70 cm oder alle) und die Treffer mit einem Klick als Kanäle übernehmen.
- **Aus Bandplan:** je Band einen Kanal am Bandanfang anlegen, die Frequenz danach im Editor anpassen. Reine
  Empfangsbereiche werden automatisch „nur Empfang“.
- **Band-Auswahl im Kanal-Editor:** zeigt, in welchem Bandbereich ein Kanal liegt, springt beim Wechsel an den Bandanfang
  und warnt, wenn die Sendefrequenz in keinem Sendeband liegt oder eine Amateurfunk-Zulassung braucht.
- **Zusätzlich als Zone anlegen:** Kanäle aus Frequenzliste, Relaisliste oder Bandplan landen auf Wunsch gleich in einer
  neuen Zone (bei mehr als 80 Kanälen in mehreren).
- Kanalliste mit neuer Spalte **Band**. Überlappen sich Bereiche (z. B. LPD433 im 70-cm-Band), gewinnt das Sendeband.
- Handbuch und Screenshots aktualisiert.

## v0.3.0

### N8-CPS: Codeplug-Editor
- **Kanäle, Zonen, Kontakte und RX-Gruppen** direkt im CPS bearbeiten – lesen vom Gerät, schreiben aufs Gerät, öffnen und
  speichern als `.g77`. Unbekannte Einstellungen im Codeplug bleiben unverändert erhalten.
- **SQLite-Datenbank:** alles wird sofort lokal gespeichert; beim Lesen legt der CPS automatisch eine Sicherung ab.
- **Frequenzlisten zum Ankreuzen:** PMR446 (FM und DMR für FreeRadioID), Freenet, 2-m- und 70-cm-Simplex, DMR-Simplex,
  ISS und APRS. **Bandplan** für 2 m, 70 cm und die lizenzfreien Bänder.
- **Relaisliste** (RadioID.net und FreeRadioID) durchsuchen und als Kanal übernehmen.
- **Talkgroups:** rund 1.400 FreeRadioID-Talkgroups sind dabei, Suche nach Nummer oder Name.
- **DMR-IDs:** FreeRadioID.net und RadioID.net (Amateurfunk) laden, nachschlagen und **ins Gerät schreiben** – das Gerät zeigt
  dann Rufzeichen und Vornamen an. Bevorzugte Länder werden zuerst genommen, wenn nicht alle IDs passen.

### Freifunk (lizenzfrei)
- **Freifunk-Modus** im CPS: gesendet wird nur auf PMR446 (16 Kanäle) und Freenet (6 Kanäle, nur FM) mit höchstens 500 mW;
  alle anderen Kanäle werden „nur Empfang“. Empfangen geht überall.
- **Fest in der Firmware**, nicht abschaltbar: auf PMR446 und Freenet nur auf den zugelassenen Kanälen, mit 12,5 kHz und
  höchstens 500 mW senden, auf Freenet nur FM. Ist der Freifunk-Modus im Codeplug gesetzt, sperrt die Firmware das Senden
  außerhalb dieser Kanäle auch im VFO.

### Firmware N8-OpenGD77-NEXT (experimentell)
- Neue zweite Firmware-Linie auf dem **OpenGD77-Stand von 2023** (larsks/OpenGD77, 03.08.2023) für GD-77, GD-77S,
  DM-1801, **DM-1801A** (eigenes Image) und RD-5R: mit Satelliten-Modus, Hotspot-Verbesserungen und den neueren Menüs.
- Die **Freifunk-Sperre** steckt genauso fest drin wie in der klassischen Firmware.
- Codec-Spender ist die offizielle **GD-77-Firmware 4.3.6**; der CPS erkennt die Spender-Version selbst und setzt den
  Codec passend zum Image ein.
- Platz geschaffen, damit der Stand von 2023 mit der freien Toolchain vor den Codec-Bereich passt: rund 35 KB nicht
  initialisierte Puffer lagen als Nullen im Flash, `atof` zog die komplette `strtod`-Bibliothek nach.
- Kleiner Fehler behoben: Warteschleife beim Piepton prüfte `>> 0` statt `> 0`.
- Ungetestet auf echter Hardware – bitte erst ausprobieren, wenn die klassische Firmware schon läuft.

### Sonstiges
- Release-Bau repariert: App-Kennung ohne Unterstrich, macOS x64 baut auf Intel-Runnern.
- Handbuch und Screenshots für alle neuen Funktionen.

## v0.2.0

Nicht als eigenes Release erschienen (Bundler-Fehler bei der App-Kennung); alles steckt in v0.3.0.

### N8-CPS
- **N8-Paketquelle:** eigene Linux-Pakete `n8-opengd77-cps` als DEB (amd64, arm64), RPM (x86_64, aarch64) und Arch-Paket
  (x86_64) – mit Startmenü-Eintrag, Icons in allen Größen, AppStream-Beschreibung und udev-Regel.
- **Handbuch** mit Schritt-für-Schritt-Bildern: [docs/anleitung/de](docs/anleitung/de/README.md).
- Info-Seite mit Version und Impressum.
- Dateipfade werden vorne gekürzt, damit der Dateiname sichtbar bleibt (vorher rutschte der Schrägstrich ans Ende).
- App-Kennung `de.dien8schicht.n8-opengd77-cps` (der Bundler erlaubt keine Unterstriche).

## v0.1.1

### Firmware (OpenGD77)
- Fehler behoben: PIN-Eingabe in der Meldungsbox nutzte `sprintf` mit überlappenden Puffern (undefiniertes Verhalten).
- Fehler behoben: USB-Deskriptor berechnete die Anzahl der Schnittstellen-Einstellungen mit dem falschen Typ.
- Fehler behoben: `isalpha()` mit vorzeichenbehaftetem `char` im Hotspot-Modus (undefiniertes Verhalten bei Umlauten).
- Alle 57 Compiler-Warnungen je Gerät beseitigt (Formatangaben, Zeigertypen); die CI lässt keine neuen Warnungen mehr zu.

## v0.1.0

Erste Vorabversion von N8-OpenGD77. **Noch nicht an echter Hardware getestet.**

### Firmware
- OpenGD77 (letzter öffentlicher Stand, GPLv2) für **GD-77, GD-77S, DM-1801/A, RD-5R**, gebaut mit GCC 13.
  Dateien `N8-OpenGD77-<Gerät>-nocodec.bin` – **ohne AMBE-Codec**, der wird beim Flashen lokal eingesetzt.
- OpenRTX v0.4.5 (GPLv3) für **MD-UV380/390, MD-9600, DM-1701, MD-380/390**.
  Dateien `N8-OpenRTX-<Gerät>.wrapped.bin` für den Hersteller-Updater oder `radio_tool`.
  Hinweis: OpenRTX kann FM und M17, aber **kein DMR**.

### N8-CPS 0.1.0
- Windows, macOS und Linux, jeweils x64 und arm64, im N8-Glasdesign.
- Codeplug lesen, speichern (`.g77`) und schreiben.
- OpenGD77-Firmware flashen; der Codec wird dabei aus der offiziellen GD-77-Firmware 3.1.1 eingesetzt, die du selbst beim Hersteller lädst.
- Kommandozeile `n8gd77` (list, read, write, flash, patch, sgl).

### Downloads
| Datei | Für |
|---|---|
| `*_x64-setup.exe`, `*.msi` | Windows x64 |
| `*_arm64-setup.exe` | Windows arm64 |
| `*_x64.dmg` / `*_aarch64.dmg` | macOS Intel / Apple Silicon (nicht signiert: Rechtsklick → Öffnen) |
| `*.deb`, `*.rpm`, `*.AppImage` | Linux x64 und arm64 |
