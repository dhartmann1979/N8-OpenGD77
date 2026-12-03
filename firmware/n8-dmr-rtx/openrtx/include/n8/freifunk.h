/*
 * N8-DMR-RTX – Freifunk-Sperre
 *
 * Empfangen ist ueberall erlaubt. Gesendet wird nur, wo es zulaessig ist:
 *  - PMR446: 16 Kanaele ab 446,00625 MHz im 12,5-kHz-Raster, FM und DMR,
 *    hoechstens 500 mW.
 *  - Freenet (Deutschland): 6 Kanaele um 149 MHz, nur FM, 12,5 kHz,
 *    hoechstens 500 mW.
 *  - Ist der Freifunk-Modus an, wird ausserhalb dieser Kanaele gar nicht
 *    gesendet. Ist er aus, gelten die normalen Geraetegrenzen.
 * 25-kHz-Kanaele sind in beiden Freifunk-Baendern immer gesperrt.
 *
 * SPDX-FileCopyrightText: Copyright 2026 N8schicht
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#ifndef N8_FREIFUNK_H
#define N8_FREIFUNK_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/** Hoechstleistung in den Freifunk-Baendern, in mW. */
#define N8_FREIFUNK_MAX_POWER_MW 500u

typedef enum
{
    N8_FF_BAND_NONE = 0,
    N8_FF_BAND_PMR446,
    N8_FF_BAND_FREENET
}
n8_ffBand_t;

/** Freifunk-Band einer Frequenz in Hz. */
n8_ffBand_t n8_freifunkBand(uint32_t freqHz);

/** true, wenn die Frequenz genau auf einem Freifunk-Kanal liegt. */
bool n8_freifunkIsChannel(uint32_t freqHz);

/**
 * Darf auf dieser Frequenz gesendet werden?
 * \param freqHz   Sendefrequenz in Hz
 * \param opMode   Betriebsart (OPMODE_FM, OPMODE_DMR, ...)
 * \param bw25k    true bei 25-kHz-Kanal
 * \param ffMode   Freifunk-Modus eingeschaltet
 */
bool n8_freifunkTxAllowed(uint32_t freqHz, uint8_t opMode, bool bw25k, bool ffMode);

/** Sendeleistung in mW auf das in diesem Band Erlaubte begrenzen. */
uint32_t n8_freifunkClampPower(uint32_t freqHz, uint32_t powerMw);

#ifdef __cplusplus
}
#endif

#endif /* N8_FREIFUNK_H */
