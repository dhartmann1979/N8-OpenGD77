/*
 * N8-DMR-RTX – animierte Startgrafik
 *
 * SPDX-FileCopyrightText: Copyright 2026 N8schicht
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#ifndef N8_SPLASH_H
#define N8_SPLASH_H

#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

/**
 * Startgrafik zeichnen. Mit animate=true laeuft die Animation direkt auf dem
 * Display (blockiert ca. 0,9 s), sonst wird nur das Endbild in den
 * Framebuffer gezeichnet.
 */
void n8_splashScreen(bool animate);

#ifdef __cplusplus
}
#endif

#endif /* N8_SPLASH_H */
