/*
 * N8-DMR-RTX – Freifunk-Sperre, siehe include/n8/freifunk.h
 *
 * SPDX-FileCopyrightText: Copyright 2026 N8schicht
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#include "n8/freifunk.h"
#include "rtx/rtx.h"

/* PMR446: Kanal n (1..16) = 446,00625 MHz + (n - 1) * 12,5 kHz */
#define PMR_FIRST_HZ    446006250u
#define PMR_STEP_HZ     12500u
#define PMR_CHANNELS    16u
#define PMR_LOW_HZ      446000000u
#define PMR_HIGH_HZ     446200000u

/* Freenet: feste Kanaele, nur FM */
static const uint32_t freenet[] =
{
    149025000u, 149037500u, 149050000u, 149087500u, 149100000u, 149112500u
};
#define FREENET_LOW_HZ  149018750u
#define FREENET_HIGH_HZ 149118750u

n8_ffBand_t n8_freifunkBand(uint32_t f)
{
    if ((f >= PMR_LOW_HZ) && (f <= PMR_HIGH_HZ))
        return N8_FF_BAND_PMR446;
    if ((f >= FREENET_LOW_HZ) && (f <= FREENET_HIGH_HZ))
        return N8_FF_BAND_FREENET;
    return N8_FF_BAND_NONE;
}

bool n8_freifunkIsChannel(uint32_t f)
{
    switch (n8_freifunkBand(f))
    {
        case N8_FF_BAND_PMR446:
            if (f < PMR_FIRST_HZ)
                return false;
            return (((f - PMR_FIRST_HZ) % PMR_STEP_HZ) == 0) &&
                   (((f - PMR_FIRST_HZ) / PMR_STEP_HZ) < PMR_CHANNELS);

        case N8_FF_BAND_FREENET:
            for (unsigned i = 0; i < sizeof(freenet) / sizeof(freenet[0]); i++)
                if (freenet[i] == f)
                    return true;
            return false;

        default:
            return false;
    }
}

bool n8_freifunkTxAllowed(uint32_t f, uint8_t opMode, bool bw25k, bool ffMode)
{
    n8_ffBand_t band = n8_freifunkBand(f);

    if (band == N8_FF_BAND_NONE)
        return !ffMode;     // im Freifunk-Modus nur auf Freifunk-Kanaelen senden

    if (!n8_freifunkIsChannel(f) || bw25k)
        return false;

    if ((band == N8_FF_BAND_FREENET) && (opMode != OPMODE_FM))
        return false;       // Freenet ist nur fuer FM zugelassen

    if ((band == N8_FF_BAND_PMR446) && (opMode != OPMODE_FM) && (opMode != OPMODE_DMR))
        return false;       // PMR446: FM und DMR Tier I

    return true;
}

uint32_t n8_freifunkClampPower(uint32_t f, uint32_t mw)
{
    if ((n8_freifunkBand(f) != N8_FF_BAND_NONE) && (mw > N8_FREIFUNK_MAX_POWER_MW))
        return N8_FREIFUNK_MAX_POWER_MW;
    return mw;
}
