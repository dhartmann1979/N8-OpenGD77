/*
 * OpenN8 – Freifunk-Sperre (siehe include/functions/freifunk.h)
 *
 * Copyright (C) 2026 N8schicht. Lizenz wie OpenGD77 (siehe LICENCE.txt), nicht-kommerziell.
 */
#include "functions/freifunk.h"
#include "functions/trx.h"
#include "hardware/EEPROM.h"

static bool freifunkModeActive = false;

// PMR446: 16 Kanaele, 446,00625 MHz + n * 12,5 kHz, analog FM und digital (DMR Tier I, dPMR)
#define PMR446_FIRST        44600625
#define PMR446_STEP         1250
#define PMR446_CHANNELS     16
#define PMR446_BAND_LOW     44600000
#define PMR446_BAND_HIGH    44620000

// Freenet (Deutschland, Vfg. 45/2025): 6 Kanaele, 12,5 kHz, analog FM oder digital, hoechstens 1 W ERP
static const int FREENET_CHANNELS[] = { 14902500, 14903750, 14905000, 14908750, 14910000, 14911250 };
#define FREENET_BAND_LOW    14901875
#define FREENET_BAND_HIGH   14911875

static const uint8_t FREIFUNK_MARKER[2] = { 'F', 'K' };
static const uint8_t AFU_MARKER[2] = { 'A', 'F' };

void freifunkInit(void)
{
	uint8_t marker[2] = { 0, 0 };

	freifunkModeActive = (EEPROM_Read(FREIFUNK_CODEPLUG_MARKER_ADDR, marker, 2) && (marker[0] == FREIFUNK_MARKER[0]) && (marker[1] == FREIFUNK_MARKER[1]));
}

bool freifunkSetModeActive(bool on)
{
	// Im Codeplug ablegen, damit der OpenN8-CPS beim Lesen dieselbe Betriebsart sieht
	if (!EEPROM_Write(FREIFUNK_CODEPLUG_MARKER_ADDR, (uint8_t *)(on ? FREIFUNK_MARKER : AFU_MARKER), 2))
	{
		return false;
	}
	freifunkModeActive = on;
	return true;
}

bool freifunkIsModeActive(void)
{
	return freifunkModeActive;
}

freifunkBand_t freifunkGetBand(int frequency)
{
	if ((frequency >= PMR446_BAND_LOW) && (frequency <= PMR446_BAND_HIGH))
	{
		return FREIFUNK_BAND_PMR446;
	}

	if ((frequency >= FREENET_BAND_LOW) && (frequency <= FREENET_BAND_HIGH))
	{
		return FREIFUNK_BAND_FREENET;
	}

	return FREIFUNK_BAND_NONE;
}

bool freifunkIsChannel(int frequency)
{
	switch (freifunkGetBand(frequency))
	{
		case FREIFUNK_BAND_PMR446:
		{
			int offset = frequency - PMR446_FIRST;
			return ((offset >= 0) && ((offset % PMR446_STEP) == 0) && ((offset / PMR446_STEP) < PMR446_CHANNELS));
		}
		case FREIFUNK_BAND_FREENET:
			for (unsigned int i = 0; i < (sizeof(FREENET_CHANNELS) / sizeof(FREENET_CHANNELS[0])); i++)
			{
				if (FREENET_CHANNELS[i] == frequency)
				{
					return true;
				}
			}
			return false;
		default:
			return false;
	}
}

bool freifunkTxAllowed(int frequency, int mode, bool bandwidthIs25kHz)
{
	freifunkBand_t band = freifunkGetBand(frequency);

	if (band == FREIFUNK_BAND_NONE)
	{
		// Im Freifunk-Modus wird ausserhalb der Freifunk-Kanaele gar nicht gesendet
		return !freifunkModeActive;
	}

	if (!freifunkIsChannel(frequency) || bandwidthIs25kHz)
	{
		return false;
	}

	// PMR446 und Freenet: analog FM und digital (DMR direkt) erlaubt
	(void)mode;
	return true;
}

int freifunkMaxPowerLevel(int frequency)
{
	switch (freifunkGetBand(frequency))
	{
		case FREIFUNK_BAND_PMR446:
			return FREIFUNK_PMR446_MAX_POWER_LEVEL;
		case FREIFUNK_BAND_FREENET:
			return FREIFUNK_FREENET_MAX_POWER_LEVEL;
		default:
			return -1;
	}
}

int freifunkClampPowerLevel(int frequency, int powerLevel)
{
	int max = freifunkMaxPowerLevel(frequency);

	if ((max >= 0) && (powerLevel > max))
	{
		return max;
	}

	return powerLevel;
}
