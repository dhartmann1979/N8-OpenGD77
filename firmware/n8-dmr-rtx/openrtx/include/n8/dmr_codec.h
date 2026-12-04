/*
 * N8-DMR-RTX: Sprachausgabe fuer DMR mit dem N8-Vocoder. GPL-3.0-or-later.
 *
 * Eigener Thread: holt 72-Bit-Luftrahmen (9 Byte) aus einer Warteschlange,
 * dekodiert sie mit n8v_decode zu je 20 ms Audio und gibt sie ueber den
 * Audiopfad aus. Ist die Schlange leer, kommt Stille.
 */
#ifndef N8_DMR_CODEC_H
#define N8_DMR_CODEC_H

#include <stdint.h>
#include <stdbool.h>
#include "core/audio_path.h"

#ifdef __cplusplus
extern "C" {
#endif

#define DMRCODEC_FRAME_BYTES 9

/** Dekodieren auf dem angegebenen (offenen) Audiopfad starten. */
bool dmrcodec_startDecode(const pathId path);

/** Thread anhalten. */
void dmrcodec_stop(void);

/** Laeuft der Dekoder? */
bool dmrcodec_running(void);

/** Einen Luftrahmen anhaengen, ohne zu warten. 0 oder -EAGAIN/-EPERM. */
int dmrcodec_pushFrame(const uint8_t *frame9);

/** Sind alle Rahmen ausgegeben? */
bool dmrcodec_queueEmpty(void);

#ifdef __cplusplus
}
#endif

#endif
