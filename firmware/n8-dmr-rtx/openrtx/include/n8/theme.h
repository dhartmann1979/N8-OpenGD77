/*
 * N8-DMR-RTX – N8-Design (Farben)
 *
 * Auf Farbdisplays (MD-UV380/RT3S, MD-380, DM-1701 ...): dunkler N8-Nachthimmel als
 * Verlauf, "Glas"-Leiste oben, Akzentfarbe #5ac8fa fuer Auswahl und Linien.
 * Auf Schwarz-Weiss-Displays (GD-77, DM-1801) bleibt es bei Weiss auf Schwarz.
 *
 * SPDX-FileCopyrightText: Copyright 2026 N8schicht
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#ifndef N8_THEME_H
#define N8_THEME_H

#include "core/graphics.h"

#ifdef CONFIG_PIX_FMT_RGB565
#define N8_COLOR_DISPLAY 1
#endif

/* Akzentfarbe (Linien, Auswahl, Logo) */
static const color_t n8_accent      = { 0x5a, 0xc8, 0xfa, 255 };
/* Text auf der Akzentfarbe: auf Farbe dunkles Navy, sonst Schwarz */
#ifdef N8_COLOR_DISPLAY
static const color_t n8_onAccent    = { 0x07, 0x0b, 0x17, 255 };
static const color_t n8_line        = { 0x5a, 0xc8, 0xfa, 120 };
static const color_t n8_muted       = { 0x9f, 0xb3, 0xc8, 255 };
static const color_t n8_glass       = { 255, 255, 255, 22 };
#else
static const color_t n8_onAccent    = { 0, 0, 0, 255 };
static const color_t n8_line        = { 60, 60, 60, 255 };
static const color_t n8_muted       = { 255, 255, 255, 255 };
static const color_t n8_glass       = { 0, 0, 0, 255 };
#endif

/* Hoehe der Glas-Leiste oben (entspricht der Statuszeile) */
#if CONFIG_SCREEN_HEIGHT > 127
#define N8_TOPBAR_H 16
#else
#define N8_TOPBAR_H 11
#endif

/* Spalten des Icon-Hauptmenues */
#ifdef N8_COLOR_DISPLAY
#define N8_MENU_COLS 3
#define N8_MENU_ROWS 2
#else
#define N8_MENU_COLS 4
#define N8_MENU_ROWS 1
#endif

#endif /* N8_THEME_H */
