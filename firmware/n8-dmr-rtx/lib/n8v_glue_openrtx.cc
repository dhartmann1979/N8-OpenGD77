/*
 * N8-DMR-RTX: N8-Vocoder fuer STM32F405 (RT3S/MD-UV380, DM-1701).
 * GPL-3.0-or-later.
 *
 * Zustand und Encoder-Historie (zusammen etwa 36 KB) liegen im 64-KB-CCM-RAM
 * (normales .bss), der eigene 12-KB-Stack des Vocoders im grossen RAM (.bss2),
 * damit im CCM genug Reserve bleibt. Der Vocoder braucht kein DMA, CCM passt.
 */
#if defined(STM32F405xx)
#define N8V_STACK_SECTION __attribute__((section(".bss2")))
#endif

#include "n8-vocoder/src/n8v_glue.cc"
