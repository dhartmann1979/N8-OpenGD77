/*
 * N8-DMR-RTX – fluessiges S-Meter, siehe include/n8/smeter.h
 *
 * SPDX-FileCopyrightText: Copyright 2026 N8schicht
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#include "n8/smeter.h"

/* Pegel in 1/256 dB */
#define Q               256
#define FLOOR_DBM       (-127)
#define TOP_DBM         (-53)
#define PEAK_HOLD_MS    1200
#define PEAK_FALL_Q     (Q * 6 / 10)     /* 0,6 dB je Takt = ca. 18 dB/s */
#define RES_STEPS       512              /* Aufloesung fuer "sichtbar veraendert" */

static int32_t  level = FLOOR_DBM * Q;   /* gedaempfter Pegel */
static int32_t  peak  = FLOOR_DBM * Q;   /* Spitzenwert */
static long long peakUntil = 0;
static uint16_t lastPos  = 0xFFFF;
static uint16_t lastPeak = 0xFFFF;

/* dBm (Q8) -> Skalenposition 0..RES_STEPS, stufenlos; S1..S9 je 6 dB, darueber 10 dB */
static uint16_t toScale(int32_t dbmQ)
{
    if (dbmQ <= FLOOR_DBM * Q)
        return 0;
    if (dbmQ >= TOP_DBM * Q)
        return RES_STEPS;

    /* S-Stufe in Q8 */
    int32_t sQ;
    if (dbmQ < -73 * Q)
        sQ = (dbmQ - FLOOR_DBM * Q) / 6;
    else
        sQ = 9 * Q + (dbmQ + 73 * Q) / 10;

    return (uint16_t)((sQ * RES_STEPS) / (11 * Q));
}

void n8_smeterReset(rssi_t rssi)
{
    level     = rssi * Q;
    peak      = level;
    peakUntil = 0;
    lastPos   = 0xFFFF;
    lastPeak  = 0xFFFF;
}

bool n8_smeterUpdate(rssi_t rssi, long long nowMs)
{
    int32_t target = rssi * Q;
    if (target < FLOOR_DBM * Q) target = FLOOR_DBM * Q;
    if (target > (TOP_DBM + 10) * Q) target = (TOP_DBM + 10) * Q;

    /* Ballistik wie ein Drehspulinstrument: rauf schnell, runter weich */
    if (target > level)
        level += ((target - level) * 5) / 8;      /* ca. 60 % je Takt */
    else
        level -= ((level - target) * 3) / 16;     /* ca. 19 % je Takt */

    /* Spitzenwert halten und dann gleichmaessig fallen lassen */
    if (level >= peak) {
        peak = level;
        peakUntil = nowMs + PEAK_HOLD_MS;
    } else if (nowMs > peakUntil) {
        peak -= PEAK_FALL_Q;
        if (peak < level) peak = level;
    }

    uint16_t pos = toScale(level);
    uint16_t pk  = toScale(peak);
    bool changed = (pos != lastPos) || (pk != lastPeak);
    lastPos  = pos;
    lastPeak = pk;
    return changed;
}

uint16_t n8_smeterWidth(uint16_t width)
{
    if (width == 0) return 0;
    return (uint16_t)(((uint32_t)toScale(level) * (width - 1) + RES_STEPS / 2) / RES_STEPS);
}

uint16_t n8_smeterPeak(uint16_t width)
{
    if ((width == 0) || (peak <= level + Q)) return 0;
    return (uint16_t)(((uint32_t)toScale(peak) * (width - 1) + RES_STEPS / 2) / RES_STEPS);
}

rssi_t n8_smeterDbm(void)
{
    return (level >= 0) ? (level + Q / 2) / Q : -((-level + Q / 2) / Q);
}
