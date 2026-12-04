/*
 * SPDX-FileCopyrightText: Copyright 2020-2026 OpenRTX Contributors
 * 
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#include "emulator/emulator.h"
#include "interfaces/radio.h"
#include <cstdio>
#include <string>

void radio_init(const rtxStatus_t *rtxState)
{
    (void) rtxState;
    puts("radio_linux: init() called");
}

void radio_terminate()
{
    puts("radio_linux: terminate() called");
}

void radio_setOpmode(const enum opmode mode)
{
    std::string mStr(" ");
    if(mode == OPMODE_NONE) mStr = "NONE";
    if(mode == OPMODE_FM)   mStr = "FM";
    if(mode == OPMODE_DMR)  mStr = "DMR";
    if(mode == OPMODE_M17)  mStr = "M17";

    printf("radio_linux: setting opmode to %s\n", mStr.c_str());
}

bool radio_checkRxDigitalSquelch()
{
//     puts("radio_linux: radio_checkRxDigitalSquelch(), returning 'false'");
    return false;
}

void radio_enableRx()
{
    puts("radio_linux: enableRx() called");
}

void radio_enableTx()
{
    puts("radio_linux: enableTx() called");
}

void radio_disableRtx()
{
    puts("radio_linux: disableRtx() called");
}

void radio_updateConfiguration()
{
    puts("radio_linux: updateConfiguration() called");
}

rssi_t radio_getRssi()
{
    // Commented to reduce verbosity on Linux
    // printf("radio_linux: requested RSSI at freq %d, returning -100dBm\n", rxFreq);
    return static_cast< rssi_t >(emulator_state.RSSI);
}

enum opstatus radio_getStatus()
{
    return OFF;
}

#ifdef CONFIG_DMR
/*
 * N8: simuliertes DMR-Basisband fuer den Emulator. Ein Ruf (Befehl "dmr")
 * liefert einen Voice-LC-Header und danach alle 60 ms einen Sprach-Burst mit
 * gueltiger FEC (Stille), am Ende einen Terminator.
 */
#include "n8/dmr_bb.h"
#include "interfaces/delays.h"
#include "n8vocoder.h"
#include <cstring>

static uint8_t   simCC;
static uint8_t   simR51;
static bool      simInCall;
static long long simNext;
static uint8_t   simLc[9];

void dmrbb_rxStart(uint8_t colorCode)
{
    simCC     = colorCode;
    simInCall = false;
    simNext   = 0;
}

void dmrbb_stop(void)
{
    simInCall = false;
}

void dmrbb_voiceOut(bool on)
{
    (void) on;
}

uint8_t dmrbb_pollIrq(void)
{
    long long now = getTick();
    if (now < simNext)
        return 0;

    if (emulator_state.dmrActive && !simInCall) {
        uint8_t flco = emulator_state.dmrPrivate ? 0x03 : 0x00;
        uint32_t d = emulator_state.dmrDst, s = emulator_state.dmrSrc;
        uint8_t lc[9] = { flco, 0, 0, (uint8_t)(d >> 16), (uint8_t)(d >> 8), (uint8_t)d,
                          (uint8_t)(s >> 16), (uint8_t)(s >> 8), (uint8_t)s };
        memcpy(simLc, lc, sizeof(lc));
        simInCall = true;
        simR51    = (DMRBB_DT_VOICE_LC << 4) | 0x01;
        simNext   = now + 60;
        return DMRBB_IRQ_RX_CTRL;
    }

    if (simInCall && !emulator_state.dmrActive) {
        simInCall = false;
        simR51    = (DMRBB_DT_TERMINATOR << 4) | 0x01;
        simNext   = now + 60;
        return DMRBB_IRQ_RX_CTRL;
    }

    if (simInCall) {
        simR51  = 0x00;                 // EMB eines Sprach-Bursts
        simNext = now + 60;
        return DMRBB_IRQ_RX_CTRL;
    }

    return 0;
}

uint8_t dmrbb_readReg(uint8_t reg)
{
    switch (reg) {
        case 0x51: return simR51;
        case 0x52: return (uint8_t)(simCC << 4);
        default:   return 0;
    }
}

void dmrbb_writeReg(uint8_t reg, uint8_t value)
{
    (void) reg;
    (void) value;
}

void dmrbb_readRxRam(uint8_t addr, uint8_t *buf, size_t len)
{
    memset(buf, 0, len);
    if (addr == 0x00)
        memcpy(buf, simLc, (len < sizeof(simLc)) ? len : sizeof(simLc));
}

void dmrbb_readVoice(uint8_t *buf27)
{
    // Drei Rahmen mit wechselndem Inhalt, damit sie nicht als Wiederholung gelten
    static uint8_t cnt;
    uint8_t bits[N8V_BITS];
    for (int f = 0; f < 3; f++) {
        memset(bits, 0, sizeof(bits));
        cnt++;
        for (int i = 0; i < 8; i++)
            bits[40 + i] = (cnt >> i) & 1;
        n8v_pack(bits, buf27 + (f * N8V_FRAME_BYTES));
    }
}
#endif
