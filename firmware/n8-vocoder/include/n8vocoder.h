/*
 * N8-Vocoder: AMBE+2 half-rate (DMR) encoder and decoder for small microcontrollers (Cortex-M4F, ~100 KB flash,
 * ~48 KB RAM, no heap). Copyright (C) the DroidStar/halfrate authors and N8schicht contributors.
 *
 * This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public
 * License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any
 * later version. This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without
 * even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public
 * License for more details. You should have received a copy of the GNU General Public License along with this
 * program (LICENSE). If not, see <https://www.gnu.org/licenses/>.
 *
 * Licence note: GPL-3.0-or-later. Do not link it into firmware under an incompatible licence (for example OpenGD77
 * with its non-commercial clause) and pass that image on.
 *
 * Interface (plain C; the implementation is C++17 without exceptions, RTTI or heap):
 *   - Audio: 8 kHz, 16-bit signed mono, 160 samples (20 ms) per frame.
 *   - frame9: the 72-bit on-air AMBE+2 frame as DMR carries it (FEC and interleave included), 9 bytes, first dibit
 *     in the top two bits of byte 0. Identical to what the HR-C6000 (GD-77 & co.) sends and receives.
 *   - bits49: the 49 voice bits, one bit per byte (0/1), on-air order (the donor codec's "bitbufferDecode" order).
 *   - The encoder looks ahead: the frame it returns belongs to the audio two calls (40 ms) earlier.
 *   - Encoder and decoder share one state buffer; initialising one discards the other (a radio never sends and
 *     receives at once). Every call runs on the library's own stack (N8V_STACK_BYTES). A call that arrives while
 *     another is running (another task) is refused: it returns -1 and writes silence / a zero frame.
 *   - Not thread-safe beyond that refusal; call from one task.
 *
 * Memory placement (compile-time macros, all optional): N8V_STATE_SECTION, N8V_HISTORY_SECTION, N8V_STACK_SECTION
 * (attributes such as __attribute__((section(".bss.$RAM2")))), N8V_STACK_BYTES (default 12288). N8V_MK22 puts the
 * encoder history in the MK22's lower RAM block (OpenGD77 linker scripts).
 */
#ifndef N8VOCODER_H
#define N8VOCODER_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

#define N8V_SAMPLES 160
#define N8V_FRAME_BYTES 9
#define N8V_BITS 49
#define N8V_ENCODER_DELAY 2

/* Results of the decode calls */
#define N8V_VOICE 0  /* speech or silence frame */
#define N8V_ERASED 1 /* not decodable: concealed (repeat, then mute, then comfort noise) */
#define N8V_TONE 3   /* tone frame (single, DTMF, call progress) */

/* Starts a fresh decoder (also done by the first decode after an encoder call). */
void n8v_decoder_init(void);
/* frame9 -> pcm[160]. N8V_VOICE, N8V_ERASED, N8V_TONE, or -1 (busy: pcm is zeros). */
int n8v_decode(const uint8_t *frame9, int16_t *pcm);
/* bits49 -> pcm[160], the same without the FEC. */
int n8v_decode_bits(const uint8_t *bits49, int16_t *pcm);

/* Starts a fresh encoder (also done by the first encode after a decoder call). */
void n8v_encoder_init(void);
/* pcm[160] -> frame9. 0, or -1 (busy: frame is zeros). */
int n8v_encode(const int16_t *pcm, uint8_t *frame9);
/* pcm[160] -> bits49, the same without the FEC. */
int n8v_encode_bits(const int16_t *pcm, uint8_t *bits49);

/* frame9 <-> bits49 (FEC, interleave and scrambling only). unpack returns the corrected bit errors, or -1 when the
 * first code word had more than the FEC can correct (the bits are still written). */
void n8v_pack(const uint8_t *bits49, uint8_t *frame9);
int n8v_unpack(const uint8_t *frame9, uint8_t *bits49);

/* Forgets encoder and decoder state; the next call starts fresh. */
void n8v_reset(void);

/* Diagnostics: bytes of the codec stack never touched since the last repaint (painted at the first call). */
uint32_t n8v_stack_unused(void);
void n8v_stack_repaint(void);
/* RAM the library uses: state + history + stack, in bytes. */
uint32_t n8v_ram_bytes(void);
/* Version text, e.g. "N8-Vocoder MCU 1.0.0". */
const char *n8v_version(void);

#ifdef __cplusplus
}
#endif
#endif
