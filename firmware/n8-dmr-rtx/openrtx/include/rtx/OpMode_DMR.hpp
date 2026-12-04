/*
 * N8-DMR-RTX: Betriebsart DMR (Empfang) mit dem N8-Vocoder.
 * Eigene Umsetzung nach dem HR_C6000-Handbuch. GPL-3.0-or-later.
 */
#ifndef OPMODE_DMR_H
#define OPMODE_DMR_H

#include "core/audio_path.h"
#include "OpMode.hpp"

class OpMode_DMR : public OpMode
{
public:
    OpMode_DMR();
    ~OpMode_DMR();

    virtual void enable() override;
    virtual void disable() override;
    virtual void update(rtxStatus_t *const status, const bool newCfg) override;

    virtual opmode getID() override
    {
        return OPMODE_DMR;
    }

    virtual bool rxSquelchOpen() override
    {
        return callActive;
    }

private:
    void offState(rtxStatus_t *const status);
    void rxState(rtxStatus_t *const status, const bool newCfg);
    void handleControl(rtxStatus_t *const status);
    void readVoice(rtxStatus_t *const status);
    void startCall(rtxStatus_t *const status);
    void endCall(rtxStatus_t *const status);

    bool      startRx;
    bool      callActive;
    bool      voiceOut;
    uint8_t   goodBursts;       ///< Bursts with few FEC errors, for late entry
    uint8_t   voiceSrc;         ///< 0 = undecided, 1 = vocoder port, 2 = RX RAM
    long long lastVoice;        ///< Time of the last voice burst (ms)
    long long nextTimedRead;    ///< Read a burst without event (voice A)
    uint8_t   lastBurst[27];
    pathId    rxAudioPath;
};

#endif
