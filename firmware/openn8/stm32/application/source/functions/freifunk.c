/*
 * OpenN8 – Freifunk-Sperre (siehe include/functions/freifunk.h)
 *
 * Copyright (C) 2026 N8schicht. Lizenz wie OpenGD77 (siehe license.txt), nicht-kommerziell.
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

// Freenet (Deutschland): 6 Kanaele, nur analog FM, 12,5 kHz
static const int FREENET_CHANNELS[] = { 14902500, 14903750, 14905000, 14908750, 14910000, 14911250 };
#define FREENET_BAND_LOW    14901875
#define FREENET_BAND_HIGH   14911875

void freifunkInit(void)
{
	uint8_t marker[2] = { 0, 0 };

	freifunkModeActive = (EEPROM_Read(FREIFUNK_CODEPLUG_MARKER_ADDR, marker, 2) && (marker[0] == 'F') && (marker[1] == 'K'));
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

	// Freenet ist nur fuer analoges FM zugelassen
	if ((band == FREIFUNK_BAND_FREENET) && (mode != RADIO_MODE_ANALOG))
	{
		return false;
	}

	return true;
}

int freifunkClampPowerLevel(int frequency, int powerLevel)
{
	if ((freifunkGetBand(frequency) != FREIFUNK_BAND_NONE) && (powerLevel > FREIFUNK_MAX_POWER_LEVEL))
	{
		return FREIFUNK_MAX_POWER_LEVEL;
	}

	return powerLevel;
}
