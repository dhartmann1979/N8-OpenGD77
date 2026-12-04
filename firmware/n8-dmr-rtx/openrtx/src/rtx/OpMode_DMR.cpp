/*
 * N8-DMR-RTX: Betriebsart DMR (Empfang) mit dem N8-Vocoder.
 * Eigene Umsetzung nach dem HR_C6000-Handbuch (Kapitel 5.1 und 5.4).
 * GPL-3.0-or-later.
 *
 * Ablauf (Layer 2, passiver Empfang):
 *  - Der HR_C6000 sucht Sync und Farbcode selbst und meldet fertige Rahmen
 *    ueber Register 0x82 (Bit 3: Steuerrahmen bzw. EMB, Typ in 0x51).
 *  - Voice-LC-Header (Datentyp 1): LC aus dem RX-RAM ab 0x00 lesen, FLCO,
 *    Ziel und Quelle anzeigen, Sprachausgabe einschalten.
 *  - Sprach-Bursts: drei 72-Bit-Rahmen (27 Byte) lesen, mit der FEC des
 *    N8-Vocoders pruefen und in den Dekoder geben.
 *  - Terminator (Datentyp 2) oder 360 ms ohne Sprache: Ruf beendet.
 *
 * Diese erste Fassung ist eine Testfirmware: Woher die Sprachrahmen kommen
 * (Vocoder-Schnittstelle oder RX-RAM ab 0x30), entscheidet sie selbst anhand
 * der FEC-Fehler. Alle Register und Zaehler stehen zur Diagnose in rtxStatus.
 */
#include "interfaces/platform.h"
#include "interfaces/delays.h"
#include "interfaces/radio.h"
#include "rtx/OpMode_DMR.hpp"
#include "rtx/rtx.h"
#include "n8/dmr_bb.h"
#include "n8/dmr_codec.h"
#include "n8vocoder.h"
#include <cstring>

#define POLL_MS        4      // Abfrage des HR_C6000
#define BURST_MS       60     // gleicher Zeitschlitz kommt alle 60 ms wieder
#define CALL_TIMEOUT   360    // ms ohne Sprache: Ruf zu Ende
#define GOOD_ERRORS    6      // hoechstens so viele FEC-Fehler je Burst
#define VOICE_RAM_ADDR 0x30   // Sprachrahmen im RX-RAM (wie TX-RAM, Tab. 5.2)

static inline uint32_t be24(const uint8_t *p)
{
    return ((uint32_t) p[0] << 16) | ((uint32_t) p[1] << 8) | p[2];
}

/* FEC-Fehler der drei Rahmen eines Bursts, -1 wenn nicht dekodierbar */
static int burstErrors(const uint8_t *burst)
{
    int sum = 0;
    for (int i = 0; i < 3; i++) {
        uint8_t bits[N8V_BITS];
        int e = n8v_unpack(burst + (i * N8V_FRAME_BYTES), bits);
        if (e < 0)
            return -1;
        sum += e;
    }
    return sum;
}

static bool allSame(const uint8_t *p, size_t len)
{
    for (size_t i = 1; i < len; i++) {
        if (p[i] != p[0])
            return false;
    }
    return true;
}

OpMode_DMR::OpMode_DMR() : startRx(false), callActive(false), voiceOut(false),
    goodBursts(0), voiceSrc(0), lastVoice(0), nextTimedRead(0)
{
    memset(lastBurst, 0, sizeof(lastBurst));
}

OpMode_DMR::~OpMode_DMR()
{
    disable();
}

void OpMode_DMR::enable()
{
    startRx    = true;
    callActive = false;
    voiceOut   = false;
    goodBursts = 0;
    voiceSrc   = 0;
}

void OpMode_DMR::disable()
{
    startRx = false;
    if (callActive || voiceOut) {
        dmrbb_voiceOut(false);
        voiceOut = false;
    }
    callActive = false;
    dmrcodec_stop();
    audioPath_release(rxAudioPath);
    dmrbb_stop();
    radio_disableRtx();
    platform_ledOff(GREEN);
    platform_ledOff(RED);
}

void OpMode_DMR::update(rtxStatus_t *const status, const bool newCfg)
{
    switch (status->opStatus) {
        case OFF:
            offState(status);
            break;

        case RX:
            rxState(status, newCfg);
            break;

        default:
            // Senden in DMR folgt in der naechsten Etappe
            status->opStatus = OFF;
            break;
    }

    if ((status->opStatus == RX) && callActive)
        platform_ledOn(GREEN);
    else
        platform_ledOff(GREEN);

    sleepFor(0u, POLL_MS);
}

void OpMode_DMR::offState(rtxStatus_t *const status)
{
    radio_disableRtx();

    if (startRx) {
        radio_enableRx();
        dmrbb_rxStart(status->dmrColorCode);
        status->opStatus = RX;
        startRx = false;
    }
}

void OpMode_DMR::rxState(rtxStatus_t *const status, const bool newCfg)
{
    if (newCfg) {
        // Neue Frequenz oder neuer Farbcode: Empfang neu aufsetzen
        endCall(status);
        radio_enableRx();
        dmrbb_rxStart(status->dmrColorCode);
    }

    uint8_t irq = dmrbb_pollIrq();
    long long now = getTick();

    if (irq != 0) {
        status->dmrReg[0] = irq;

        if (irq & DMRBB_IRQ_RX_CTRL)
            handleControl(status);

        if ((irq & DMRBB_IRQ_VOICE_EXIT) && callActive)
            endCall(status);
    } else if (voiceOut && (nextTimedRead != 0) && (now >= nextTimedRead)) {
        // Burst A traegt Sync statt EMB und meldet sich nicht: nach 60 ms holen
        nextTimedRead = 0;
        readVoice(status);
    }

    if (callActive && ((now - lastVoice) > CALL_TIMEOUT))
        endCall(status);

    // Ruf vorbei und alles gespielt: Audiopfad freigeben
    if ((callActive == false) && dmrcodec_running() && dmrcodec_queueEmpty()) {
        dmrcodec_stop();
        audioPath_release(rxAudioPath);
    }
}

void OpMode_DMR::handleControl(rtxStatus_t *const status)
{
    uint8_t r51 = dmrbb_readReg(0x51);
    uint8_t r52 = dmrbb_readReg(0x52);
    uint8_t r50 = dmrbb_readReg(0x50);

    status->dmrReg[1] = r51;
    status->dmrReg[2] = r52;
    status->dmrReg[3] = r50;
    status->dmrEvents++;

    uint8_t dataType  = r51 >> 4;
    bool    crcError  = (r51 & 0x04) != 0;
    uint8_t syncClass = r51 & 0x03;

    if (syncClass == 0) {
        // EMB eines Sprach-Bursts (B bis F) ist fertig
        if (voiceOut == false) {
            // Spaeteinstieg: Sprachausgabe einschalten, ab dem zweiten
            // sauberen Burst gilt der Ruf als erkannt
            dmrbb_voiceOut(true);
            voiceOut = true;
        }
        readVoice(status);
        return;
    }

    if (crcError)
        return;

    if (dataType == DMRBB_DT_VOICE_LC) {
        uint8_t lc[9];
        dmrbb_readRxRam(0x00, lc, sizeof(lc));

        uint8_t flco = lc[0] & 0x3F;
        status->dmrPrivate = (flco == 0x03);
        status->dmrDst     = be24(&lc[3]);
        status->dmrSrc     = be24(&lc[6]);

        if (voiceOut == false) {
            dmrbb_voiceOut(true);
            voiceOut = true;
        }
        startCall(status);
    } else if (dataType == DMRBB_DT_TERMINATOR) {
        endCall(status);
    }
}

void OpMode_DMR::readVoice(rtxStatus_t *const status)
{
    uint8_t voc[27];
    uint8_t ram[27];

    dmrbb_readVoice(voc);
    dmrbb_readRxRam(VOICE_RAM_ADDR, ram, sizeof(ram));

    int eVoc = allSame(voc, sizeof(voc)) ? -1 : burstErrors(voc);
    int eRam = allSame(ram, sizeof(ram)) ? -1 : burstErrors(ram);

    // Quelle waehlen: die mit weniger FEC-Fehlern, einmal festgelegt bleibt sie
    const uint8_t *burst = nullptr;
    int err = -1;
    if (voiceSrc == 1 || (voiceSrc == 0 && eVoc >= 0 &&
                          (eRam < 0 || eVoc <= eRam))) {
        burst = voc;
        err   = eVoc;
    } else {
        burst = ram;
        err   = eRam;
    }

    status->dmrErr = static_cast< int8_t >((err > 127) ? 127 : err);
    status->dmrBursts++;

    if ((err < 0) || (memcmp(burst, lastBurst, sizeof(lastBurst)) == 0))
        return;

    memcpy(lastBurst, burst, sizeof(lastBurst));
    lastVoice     = getTick();
    nextTimedRead = lastVoice + BURST_MS + 2;

    if (err <= GOOD_ERRORS) {
        if ((voiceSrc == 0) && (goodBursts >= 2))
            voiceSrc = (burst == voc) ? 1 : 2;
        if (goodBursts < 255)
            goodBursts++;
    }
    status->dmrSrcSel = voiceSrc;

    if ((callActive == false) && (goodBursts >= 2))
        startCall(status);

    if (callActive) {
        for (int i = 0; i < 3; i++)
            dmrcodec_pushFrame(burst + (i * N8V_FRAME_BYTES));
    }
}

void OpMode_DMR::startCall(rtxStatus_t *const status)
{
    lastVoice = getTick();
    if (callActive)
        return;

    callActive      = true;
    status->dmrCall = true;

    if (audioPath_getStatus(rxAudioPath) != PATH_OPEN)
        rxAudioPath = audioPath_request(SOURCE_MCU, SINK_SPK, PRIO_RX);

    if (audioPath_getStatus(rxAudioPath) == PATH_OPEN)
        dmrcodec_startDecode(rxAudioPath);
}

void OpMode_DMR::endCall(rtxStatus_t *const status)
{
    if (voiceOut) {
        dmrbb_voiceOut(false);
        voiceOut = false;
    }

    callActive      = false;
    goodBursts      = 0;
    nextTimedRead   = 0;
    status->dmrCall = false;
    memset(lastBurst, 0, sizeof(lastBurst));
}
