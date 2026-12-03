/*
 * N8-DMR-RTX – Zeichenbausteine im N8-Design
 *
 * Abgerundete Glas-Karten, Pillen fuer Betriebsart und Kanal, die N8-Mondsichel
 * und das farbige S-Meter. Auf Farbdisplays halbtransparent wie im N8-CPS,
 * auf Schwarz-Weiss-Displays als Umriss bzw. invertiert.
 *
 * SPDX-FileCopyrightText: Copyright 2026 N8schicht
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#ifndef N8_GFX_H
#define N8_GFX_H

#include <stdint.h>
#include "core/graphics.h"

#ifdef __cplusplus
extern "C" {
#endif

/**
 * Paint the N8 background (night gradient with soft lights on colour
 * displays, black otherwise), optionally with the glass top bar.
 */
void n8_background(bool topbar);

/**
 * Fill a rectangle with rounded corners, alpha of the colour is respected.
 *
 * @param x, y: top left corner.
 * @param w, h: size in pixels.
 * @param r: corner radius.
 * @param color: fill colour.
 */
void n8_fillRoundRect(int16_t x, int16_t y, uint16_t w, uint16_t h, uint8_t r,
                      color_t color);

/**
 * Draw the one pixel outline of a rectangle with rounded corners.
 */
void n8_drawRoundRect(int16_t x, int16_t y, uint16_t w, uint16_t h, uint8_t r,
                      color_t color);

/**
 * Draw an N8 glass card: translucent fill, light border, highlight on top.
 * On black and white displays only the rounded outline is drawn.
 */
void n8_glassCard(int16_t x, int16_t y, uint16_t w, uint16_t h, uint8_t r);

/**
 * Draw a pill shaped label, e.g. the operating mode.
 *
 * @param x, y: top left corner of the pill.
 * @param h: pill height.
 * @param font: text font.
 * @param fill: pill colour; on BW displays the pill is filled white.
 * @param text: label.
 * @return width of the pill in pixels.
 */
uint16_t n8_pill(int16_t x, int16_t y, uint16_t h, fontSize_t font,
                 color_t fill, color_t text_color, const char *text);

/**
 * Width a pill for the given text would take.
 */
uint16_t n8_pillWidth(uint16_t h, fontSize_t font, const char *text);

/**
 * Draw the N8 crescent moon.
 *
 * @param cx, cy: centre.
 * @param r: radius.
 */
void n8_drawMoon(int16_t cx, int16_t cy, uint8_t r, color_t color);

/**
 * Colour of the S-meter at a position: N8 blue up to S5, green up to S9,
 * amber and red above S9.
 *
 * @param pos: position from 0 to width - 1.
 */
color_t n8_meterColor(uint16_t pos, uint16_t width);

/**
 * Write the S-meter reading as text, e.g. "S7" or "S9+10".
 */
void n8_sText(char *buf, uint8_t len, int16_t dbm);

#ifdef __cplusplus
}
#endif

#endif /* N8_GFX_H */
