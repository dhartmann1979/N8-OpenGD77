/*
 * N8-DMR-RTX: schmale Schnittstelle zum DMR-Basisband (HR_C6000, Layer 2).
 * Eigene Umsetzung nach dem HR_C6000-Handbuch. GPL-3.0-or-later.
 *
 * Der HR_C6000 erledigt Sync, Zeitschlitze, FEC und Deframing selbst. Die
 * Firmware fragt die Ereignisse per SPI ab (Register 0x82), liest den LC aus
 * dem RX-RAM und die Sprachrahmen aus der Vocoder-Schnittstelle und dekodiert
 * sie mit dem N8-Vocoder.
 */
#ifndef N8_DMR_BB_H
#define N8_DMR_BB_H

#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Bits von Register 0x82 (System-Interrupt, Layer 2) */
#define DMRBB_IRQ_TX_DENIED  0x80
#define DMRBB_IRQ_TX_START   0x40
#define DMRBB_IRQ_TX_END     0x20
#define DMRBB_IRQ_ACCESS     0x10
#define DMRBB_IRQ_RX_CTRL    0x08  /* Steuerrahmen/EMB fertig, Typ in 0x51 */
#define DMRBB_IRQ_RX_DATA    0x04
#define DMRBB_IRQ_VOICE_EXIT 0x02
#define DMRBB_IRQ_PHY        0x01

/* Datentypen (Slot Type) */
#define DMRBB_DT_PI_HEADER   0x0
#define DMRBB_DT_VOICE_LC    0x1
#define DMRBB_DT_TERMINATOR  0x2
#define DMRBB_DT_CSBK        0x3
#define DMRBB_DT_DATA_HEADER 0x6
#define DMRBB_DT_IDLE        0x9

/** Baustein in den DMR-Empfang (Layer 2, passiver Empfang) schalten. */
void dmrbb_rxStart(uint8_t colorCode);

/** DMR-Empfang beenden. */
void dmrbb_stop(void);

/** Sprachausgabe des Bausteins an die Vocoder-Schnittstelle ein/aus. */
void dmrbb_voiceOut(bool on);

/** Ereignisregister 0x82 lesen und gelesene Bits loeschen. */
uint8_t dmrbb_pollIrq(void);

/** Konfigurationsregister lesen/schreiben (Diagnose). */
uint8_t dmrbb_readReg(uint8_t reg);
void    dmrbb_writeReg(uint8_t reg, uint8_t value);

/** Block aus dem RX-RAM lesen (LC ab 0x00). */
void dmrbb_readRxRam(uint8_t addr, uint8_t *buf, size_t len);

/** Drei Sprachrahmen (27 Byte) aus der Vocoder-Schnittstelle lesen. */
void dmrbb_readVoice(uint8_t *buf27);

#ifdef __cplusplus
}
#endif

#endif
