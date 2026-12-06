/*
 * OpenN8 – Freifunk-Sperre
 *
 * Lizenzfreie Baender (PMR446, Freenet) duerfen nur auf den zugelassenen Kanaelen
 * und mit hoechstens 0,5 W gesendet werden. Empfangen ist ueberall erlaubt.
 * Diese Pruefung ist fest eingebaut und laesst sich nicht abschalten.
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

// Hoechste erlaubte Leistungsstufe (Index in POWER_LEVELS: 0 = 50 mW, 1 = 250 mW, 2 = 500 mW)
#define FREIFUNK_MAX_POWER_LEVEL 2

// Freifunk-Modus: vom OpenN8-CPS im Codeplug gesetzt (Bytes 0xEE/0xEF = 'F','K').
// Ist er aktiv, wird nur noch auf zugelassenen Freifunk-Kanaelen gesendet – auch im VFO.
#define FREIFUNK_CODEPLUG_MARKER_ADDR 0xEE
void freifunkInit(void);
bool freifunkIsModeActive(void);

// Frequenzen in 10-Hz-Einheiten (wie im restlichen Firmware-Code).
freifunkBand_t freifunkGetBand(int frequency);
// true, wenn die Frequenz genau ein zugelassener Freifunk-Kanal ist.
bool freifunkIsChannel(int frequency);
// Darf auf dieser Frequenz in dieser Betriebsart gesendet werden? Ausserhalb der Freifunk-Baender
// entscheidet diese Funktion nichts (true), dort gelten die normalen Bandgrenzen.
bool freifunkTxAllowed(int frequency, int mode, bool bandwidthIs25kHz);
// Leistungsstufe fuer die Sendefrequenz begrenzen.
int freifunkClampPowerLevel(int frequency, int powerLevel);

#endif
