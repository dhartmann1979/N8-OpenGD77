/*
 * N8-DMR-RTX – Zeichenbausteine im N8-Design
 *
 * SPDX-FileCopyrightText: Copyright 2026 N8schicht
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#include <stdio.h>
#include <string.h>
#include "n8/gfx_n8.h"
#include "n8/theme.h"

#ifndef N8_COLOR_DISPLAY
static const color_t n8_white = { 255, 255, 255, 255 };
static const color_t n8_black = { 0, 0, 0, 255 };
#endif

/* Inset of a rounded corner row: 0 at the straight part */
static uint8_t cornerInset(uint8_t r, uint16_t row, uint16_t h)
{
    uint16_t dy;

    if (row < r)
        dy = r - row;
    else if (row >= h - r)
        dy = row - (h - r) + 1;
    else
        return 0;

    /* smallest dx so that (r - dx)^2 + dy^2 <= r^2, measured at pixel centres */
    int32_t r2 = (int32_t)(2 * r) * (2 * r);
    for (uint8_t dx = 0; dx < r; dx++) {
        int32_t ex = 2 * (r - dx) - 1;
        int32_t ey = 2 * dy - 1;
        if ((ex * ex + ey * ey) <= r2)
            return dx;
    }
    return r;
}

void n8_fillRoundRect(int16_t x, int16_t y, uint16_t w, uint16_t h, uint8_t r,
                      color_t color)
{
    if ((w == 0) || (h == 0))
        return;
    if (r > (h / 2))
        r = h / 2;
    if (r > (w / 2))
        r = w / 2;

    for (uint16_t row = 0; row < h; row++) {
        uint8_t in = cornerInset(r, row, h);
        for (uint16_t col = in; col < (w - in); col++) {
            point_t p = { (int16_t)(x + col), (int16_t)(y + row) };
            gfx_setPixel(p, color);
        }
    }
}

void n8_drawRoundRect(int16_t x, int16_t y, uint16_t w, uint16_t h, uint8_t r,
                      color_t color)
{
    if ((w < 2) || (h < 2))
        return;
    if (r > (h / 2))
        r = h / 2;
    if (r > (w / 2))
        r = w / 2;

    uint8_t prev = cornerInset(r, 0, h);
    for (uint16_t row = 0; row < h; row++) {
        uint8_t in = cornerInset(r, row, h);
        uint8_t nxt = (row + 1 < h) ? cornerInset(r, row + 1, h) : in;
        bool edge = (row == 0) || (row == h - 1);

        if (edge) {
            for (uint16_t col = in; col < (w - in); col++) {
                point_t p = { (int16_t)(x + col), (int16_t)(y + row) };
                gfx_setPixel(p, color);
            }
            prev = in;
            continue;
        }

        /* left and right edge, bridging the steps of the corner curve */
        uint8_t span = in;
        if (prev > span)
            span = prev;
        if (nxt > span)
            span = nxt;
        uint8_t from = in;
        uint8_t to = (span > in) ? (uint8_t)(span - 1) : in;
        for (uint8_t c = from; c <= to; c++) {
            point_t l = { (int16_t)(x + c), (int16_t)(y + row) };
            point_t rr = { (int16_t)(x + w - 1 - c), (int16_t)(y + row) };
            gfx_setPixel(l, color);
            gfx_setPixel(rr, color);
        }
        prev = in;
    }
}

void n8_glassCard(int16_t x, int16_t y, uint16_t w, uint16_t h, uint8_t r)
{
#ifdef N8_COLOR_DISPLAY
    static const color_t fill = { 0x8c, 0xb4, 0xff, 22 };
    static const color_t border = { 255, 255, 255, 40 };
    static const color_t hilite = { 255, 255, 255, 70 };

    n8_fillRoundRect(x, y, w, h, r, fill);
    n8_drawRoundRect(x, y, w, h, r, border);
    /* light falls in from the top, like the CPS glass */
    point_t a = { (int16_t)(x + r), (int16_t)(y + 1) };
    point_t b = { (int16_t)(x + w - 1 - r), (int16_t)(y + 1) };
    gfx_drawLine(a, b, hilite);
#else
    n8_drawRoundRect(x, y, w, h, r, n8_white);
#endif
}

uint16_t n8_pillWidth(uint16_t h, fontSize_t font, const char *text)
{
    return gfx_getTextWidth(font, text) + h;
}

uint16_t n8_pill(int16_t x, int16_t y, uint16_t h, fontSize_t font,
                 color_t fill, color_t text_color, const char *text)
{
    uint16_t w = n8_pillWidth(h, font, text);
    uint8_t fh = gfx_getFontHeight(font);

#ifdef N8_COLOR_DISPLAY
    color_t edge = fill;
    edge.alpha = 255;
    n8_fillRoundRect(x, y, w, h, h / 2, fill);
    n8_drawRoundRect(x, y, w, h, h / 2, edge);
#else
    (void) fill;
    n8_fillRoundRect(x, y, w, h, h / 2, n8_white);
    text_color = n8_black;
#endif
    /* text baseline: vertically centred */
    point_t tp = { (int16_t)(x + h / 2), (int16_t)(y + (h + fh) / 2 - 1) };
    gfx_print(tp, font, TEXT_ALIGN_LEFT, text_color, "%s", text);
    return w;
}

void n8_drawMoon(int16_t cx, int16_t cy, uint8_t r, color_t color)
{
    /* crescent: inside the moon disc, outside a disc shifted to the right */
    int16_t sx = cx + (r * 2) / 3;
    int16_t sy = cy - r / 3;
    int32_t r2 = (int32_t)r * r;
    int32_t s2 = (int32_t)(r * 4 / 5) * (r * 4 / 5);

    for (int16_t dy = -r; dy <= r; dy++) {
        for (int16_t dx = -r; dx <= r; dx++) {
            int32_t d1 = (int32_t)dx * dx + (int32_t)dy * dy;
            int32_t ox = cx + dx - sx;
            int32_t oy = cy + dy - sy;
            int32_t d2 = ox * ox + oy * oy;
            if ((d1 <= r2) && (d2 > s2)) {
                point_t p = { (int16_t)(cx + dx), (int16_t)(cy + dy) };
                gfx_setPixel(p, color);
            }
        }
    }
}

color_t n8_meterColor(uint16_t pos, uint16_t width)
{
    /* scale: 11 units, S0..S9 then +10 and +20 dB */
    static const color_t stops[] = {
        { 0x0a, 0x84, 0xff, 255 }, /* S0  N8 blue, deep  */
        { 0x5a, 0xc8, 0xfa, 255 }, /* S5  N8 accent      */
        { 0x30, 0xd1, 0x58, 255 }, /* S9  green          */
        { 0xff, 0xd6, 0x0a, 255 }, /* +10 amber          */
        { 0xff, 0x45, 0x3a, 255 }, /* +20 red            */
    };
    static const uint8_t at[] = { 0, 5, 9, 10, 11 };

    if (width < 2)
        return stops[0];
    /* position in 1/16 S units */
    uint32_t u = ((uint32_t)pos * 11 * 16) / (width - 1);
    for (uint8_t i = 0; i < 4; i++) {
        uint32_t a = at[i] * 16u;
        uint32_t b = at[i + 1] * 16u;
        if (u <= b) {
            uint32_t t = ((u - a) * 255) / (b - a);
            color_t c;
            c.r = (uint8_t)(stops[i].r + ((int32_t)(stops[i + 1].r - stops[i].r) * (int32_t)t) / 255);
            c.g = (uint8_t)(stops[i].g + ((int32_t)(stops[i + 1].g - stops[i].g) * (int32_t)t) / 255);
            c.b = (uint8_t)(stops[i].b + ((int32_t)(stops[i + 1].b - stops[i].b) * (int32_t)t) / 255);
            c.alpha = 255;
            return c;
        }
    }
    return stops[4];
}

void n8_sText(char *buf, uint8_t len, int16_t dbm)
{
    /* S9 = -73 dBm, 6 dB per S unit below */
    if (dbm >= -72) {
        int16_t over = dbm + 73;
        snprintf(buf, len, "S9+%d", (int)((over + 5) / 10) * 10);
        if (over < 5)
            snprintf(buf, len, "S9");
        return;
    }
    int16_t s = (dbm + 127 + 3) / 6;
    if (s < 0)
        s = 0;
    if (s > 9)
        s = 9;
    snprintf(buf, len, "S%d", (int)s);
}
