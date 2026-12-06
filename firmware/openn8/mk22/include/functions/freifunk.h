/*
 * OpenN8 – Freifunk-Sperre
 *
 * Lizenzfreie Baender duerfen nur auf den zugelassenen Kanaelen mit 12,5 kHz gesendet werden:
 * PMR446 mit hoechstens 500 mW, Freenet (Vfg. 45/2025) mit hoechstens 1 W, jeweils FM oder DMR.
 * Empfangen ist ueberall erlaubt. Diese Pruefung ist fest eingebaut und laesst sich nicht abschalten.
 * Betriebsart: AFU (alle Amateurfunkbaender frei) oder Freifunk (nur PMR446 und Freenet), am Geraet
 * im Menue Optionen umschaltbar oder vom OpenN8-CPS im Codeplug gesetzt.
 *
 * Copyright (C) 2026 N8schicht. Lizenz wie OpenGD77 (siehe LICENCE.txt), nicht-kommerziell.
 */
#ifndef _N8_FREIFUNK_H_
#define _N8_FREIFUNK_H_

#include <stdbool.h>
#include <stdint.h>

typedef enum
{
	FREIFUNK_BAND_NONE = 0,
	FREIFUNK_BAND_PMR446,
	FREIFUNK_BAND_FREENET
} freifunkBand_t;

// Hoechste erlaubte Leistungsstufe (Index in POWER_LEVELS: 0 = 50 mW, 1 = 250 mW, 2 = 500 mW, 3 = 750 mW, 4 = 1 W)
#define FREIFUNK_PMR446_MAX_POWER_LEVEL  2
#define FREIFUNK_FREENET_MAX_POWER_LEVEL 4

// Freifunk-Modus: im Codeplug gespeichert (Bytes 0xEE/0xEF = 'F','K' Freifunk, 'A','F' oder anderes = AFU).
// Ist er aktiv, wird nur noch auf zugelassenen Freifunk-Kanaelen gesendet – auch im VFO.
#define FREIFUNK_CODEPLUG_MARKER_ADDR 0xEE
void freifunkInit(void);
bool freifunkIsModeActive(void);
// Betriebsart am Geraet umschalten (schreibt den Marker in den Codeplug). false bei Schreibfehler.
bool freifunkSetModeActive(bool on);

// Frequenzen in 10-Hz-Einheiten (wie im restlichen Firmware-Code).
freifunkBand_t freifunkGetBand(int frequency);
// true, wenn die Frequenz genau ein zugelassener Freifunk-Kanal ist.
bool freifunkIsChannel(int frequency);
// Darf auf dieser Frequenz in dieser Betriebsart gesendet werden? Ausserhalb der Freifunk-Baender
// entscheidet diese Funktion nichts (true), dort gelten die normalen Bandgrenzen.
bool freifunkTxAllowed(int frequency, int mode, bool bandwidthIs25kHz);
// Hoechste Leistungsstufe auf dieser Frequenz, -1 = keine Freifunk-Grenze.
int freifunkMaxPowerLevel(int frequency);
// Leistungsstufe fuer die Sendefrequenz begrenzen.
int freifunkClampPowerLevel(int frequency, int powerLevel);

#endif
