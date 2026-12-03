/*
 * N8-DMR-RTX – Test der Freifunk-Sperre (Host-Programm)
 * Aufruf: firmware/build-n8-dmr-rtx.sh test
 *
 * SPDX-FileCopyrightText: Copyright 2026 N8schicht
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#include <stdio.h>
#include <assert.h>
#include "n8/freifunk.h"
#include "rtx/rtx.h"
int main(void){
 assert(n8_freifunkTxAllowed(446006250u,OPMODE_FM,false,true));
 assert(n8_freifunkTxAllowed(446193750u,OPMODE_DMR,false,true));   /* Kanal 16 */
 assert(!n8_freifunkTxAllowed(446206250u,OPMODE_FM,false,true));
 assert(!n8_freifunkTxAllowed(446010000u,OPMODE_FM,false,false));  /* zwischen Kanaelen */
 assert(!n8_freifunkTxAllowed(446006250u,OPMODE_FM,true,false));   /* 25 kHz */
 assert(n8_freifunkTxAllowed(149025000u,OPMODE_FM,false,true));
 assert(!n8_freifunkTxAllowed(149025000u,OPMODE_DMR,false,true));
 assert(!n8_freifunkTxAllowed(430000000u,OPMODE_FM,false,true));
 assert(n8_freifunkTxAllowed(430000000u,OPMODE_FM,false,false));
 assert(n8_freifunkClampPower(446006250u,5000)==500);
 assert(n8_freifunkClampPower(430000000u,5000)==5000);
 puts("Freifunk-Tests ok"); return 0; }
