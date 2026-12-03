/*
 * N8-DMR-RTX – eigene Menue-Icons im N8-Design
 *
 * SPDX-FileCopyrightText: Copyright 2026 N8schicht
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#include "n8/icons.h"
#include "n8/gfx_n8.h"

static void px(int16_t x, int16_t y, color_t c)
{
    point_t p = { x, y };
    gfx_setPixel(p, c);
}

static void line(int16_t x0, int16_t y0, int16_t x1, int16_t y1, color_t c)
{
    point_t a = { x0, y0 };
    point_t b = { x1, y1 };
    gfx_drawLine(a, b, c);
}

static void box(int16_t x, int16_t y, int16_t w, int16_t h, color_t c)
{
    for (int16_t j = 0; j < h; j++)
        for (int16_t i = 0; i < w; i++)
            px(x + i, y + j, c);
}

/* Ring between radii r0 and r1 (in half pixels, centre in half pixels) */
static void ring2(int16_t cx2, int16_t cy2, int16_t r0, int16_t r1,
                  int16_t ox, int16_t oy, int8_t sideX, color_t c)
{
    int16_t lim = (r1 / 2) + 2;
    for (int16_t j = -lim; j <= lim; j++) {
        for (int16_t i = -lim; i <= lim; i++) {
            int16_t x = (cx2 / 2) + i;
            int16_t y = (cy2 / 2) + j;
            int32_t dx = 2 * x + 1 - cx2;
            int32_t dy = 2 * y + 1 - cy2;
            int32_t d = dx * dx + dy * dy;
            if ((d < (int32_t)r0 * r0) || (d > (int32_t)r1 * r1))
                continue;
            if ((sideX > 0) && (dx <= 0))
                continue;
            if ((sideX > 0) && (dx < (dy < 0 ? -dy : dy)))
                continue;   /* only the right hand 90 degree wedge */
            px(ox + x, oy + y, c);
        }
    }
}

static void disc(int16_t ox, int16_t oy, int16_t cx2, int16_t cy2,
                 int16_t r2, color_t c)
{
    ring2(cx2, cy2, 0, r2, ox, oy, 0, c);
}

static void iconSquelch(int16_t x, int16_t y, color_t fg, color_t bg)
{
    (void) bg;
    /* Lautsprecher */
    box(x + 1, y + 6, 3, 5, fg);
    for (int16_t i = 0; i < 4; i++)
        line(x + 4 + i, y + 6 - i, x + 4 + i, y + 10 + i, fg);
    /* Schallwellen */
    ring2(2 * 7, 2 * 8 + 1, 7, 10, x, y, 1, fg);
    ring2(2 * 7, 2 * 8 + 1, 13, 16, x, y, 1, fg);
}

static void iconBanks(int16_t x, int16_t y, color_t fg, color_t bg)
{
    /* drei gestapelte Karten, schraeg versetzt */
    for (int16_t k = 0; k < 3; k++) {
        int16_t xx = x + 5 - 2 * k;
        int16_t yy = y + 1 + 3 * k;
        n8_fillRoundRect(xx, yy, 10, 9, 2, fg);
        if (k < 2)
            n8_fillRoundRect(xx + 1, yy + 1, 8, 7, 1, bg);
    }
}

static void iconChannels(int16_t x, int16_t y, color_t fg, color_t bg)
{
    (void) bg;
    for (int16_t k = 0; k < 4; k++) {
        int16_t yy = y + 2 + 4 * k;
        box(x + 1, yy, 2, 2, fg);
        box(x + 5, yy, (k == 1) ? 10 : 8, 2, fg);
    }
}

static void iconContacts(int16_t x, int16_t y, color_t fg, color_t bg)
{
    (void) bg;
    disc(x, y, 16, 10, 7, fg);                 /* Kopf */
    for (int16_t j = 0; j < 6; j++) {          /* Schultern */
        int16_t w = (j < 2) ? 8 + 2 * j : 12;
        box(x + 8 - w / 2, y + 10 + j, w, 1, fg);
    }
}

static void iconGps(int16_t x, int16_t y, color_t fg, color_t bg)
{
    disc(x, y, 16, 12, 11, fg);
    for (int16_t j = 0; j < 7; j++) {
        int16_t w = 9 - j * 9 / 6;
        if (w < 1)
            w = 1;
        box(x + 8 - w / 2, y + 8 + j, w, 1, fg);
    }
    disc(x, y, 16, 12, 4, bg);
}

static void iconMessages(int16_t x, int16_t y, color_t fg, color_t bg)
{
    n8_fillRoundRect(x + 1, y + 3, 14, 11, 2, fg);
    n8_fillRoundRect(x + 2, y + 4, 12, 9, 1, bg);
    line(x + 2, y + 4, x + 8, y + 9, fg);
    line(x + 13, y + 4, x + 7, y + 9, fg);
}

static void iconSettings(int16_t x, int16_t y, color_t fg, color_t bg)
{
    /* Zahnrad: Ring, 8 Zaehne, Loch */
    disc(x, y, 16, 16, 11, fg);
    box(x + 7, y + 1, 2, 3, fg);
    box(x + 7, y + 12, 2, 3, fg);
    box(x + 1, y + 7, 3, 2, fg);
    box(x + 12, y + 7, 3, 2, fg);
    box(x + 3, y + 3, 2, 2, fg);
    box(x + 11, y + 3, 2, 2, fg);
    box(x + 3, y + 11, 2, 2, fg);
    box(x + 11, y + 11, 2, 2, fg);
    disc(x, y, 16, 16, 4, bg);
}

static void iconInfo(int16_t x, int16_t y, color_t fg, color_t bg)
{
    disc(x, y, 16, 16, 15, fg);
    disc(x, y, 16, 16, 12, bg);
    box(x + 7, y + 4, 2, 2, fg);
    box(x + 7, y + 7, 2, 5, fg);
}

static void iconAbout(int16_t x, int16_t y, color_t fg, color_t bg)
{
    (void) bg;
    n8_drawMoon(x + 7, y + 8, 6, fg);
    px(x + 13, y + 2, fg);
    px(x + 12, y + 3, fg);
    px(x + 14, y + 3, fg);
    px(x + 13, y + 4, fg);
    px(x + 14, y + 7, fg);
}

void n8_drawIcon(enum n8Icon icon, int16_t x, int16_t y, color_t fg,
                 color_t bg)
{
    switch (icon) {
        case N8_ICON_SQUELCH:
            iconSquelch(x, y, fg, bg);
            break;
        case N8_ICON_BANKS:
            iconBanks(x, y, fg, bg);
            break;
        case N8_ICON_CHANNELS:
            iconChannels(x, y, fg, bg);
            break;
        case N8_ICON_CONTACTS:
            iconContacts(x, y, fg, bg);
            break;
        case N8_ICON_GPS:
            iconGps(x, y, fg, bg);
            break;
        case N8_ICON_MESSAGES:
            iconMessages(x, y, fg, bg);
            break;
        case N8_ICON_SETTINGS:
            iconSettings(x, y, fg, bg);
            break;
        case N8_ICON_INFO:
            iconInfo(x, y, fg, bg);
            break;
        default:
            iconAbout(x, y, fg, bg);
            break;
    }
}

color_t n8_iconColor(enum n8Icon icon)
{
    static const color_t pal[N8_ICON_NUM] = {
        { 0xff, 0xd6, 0x0a, 255 },  /* Squelch:       Bernstein */
        { 0xbf, 0x5a, 0xf2, 255 },  /* Baenke:        Violett   */
        { 0x0a, 0x84, 0xff, 255 },  /* Kanaele:       Blau      */
        { 0x30, 0xd1, 0x58, 255 },  /* Kontakte:      Gruen     */
        { 0xff, 0x45, 0x3a, 255 },  /* GPS:           Rot       */
        { 0x5a, 0xc8, 0xfa, 255 },  /* Nachrichten:   N8-Blau   */
        { 0x8e, 0x8e, 0x93, 255 },  /* Einstellungen: Grau      */
        { 0x64, 0xd2, 0xff, 255 },  /* Info:          Hellblau  */
        { 0x1c, 0x2a, 0x4a, 255 },  /* Ueber N8:      Nachtblau */
    };
    return pal[icon];
}
