/*
 * N8-DMR-RTX – animierte Startgrafik im N8-Design
 *
 * Ablauf (ca. 0,9 s):
 *  1. Das Logo (Mondsichel + N8) wird von links mit einer hellen Abtastkante
 *     aufgedeckt.
 *  2. "DMR-RTX" erscheint, darunter laeuft ein S-Meter-artiger Balken bis
 *     zum Anschlag.
 *  3. Unten steht das eigene Rufzeichen.
 *
 * Auf Farbdisplays wird das Logo in N8-Blau (#5ac8fa) gezeichnet.
 *
 * SPDX-FileCopyrightText: Copyright 2026 N8schicht
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#include <string.h>
#include "core/graphics.h"
#include "core/state.h"
#include "interfaces/delays.h"
#include "n8/splash.h"
#include "n8/logo.h"
#include "n8/gfx_n8.h"
#include "n8/theme.h"

static const color_t n8_blue  = { 0x5a, 0xc8, 0xfa, 255 };
static const color_t n8_white = { 255, 255, 255, 255 };

#define FRAME_MS 28

static void drawLogo(int16_t ox, int16_t oy, int16_t upToCol)
{
    for (int16_t y = 0; y < N8_LOGO_H; y++)
    {
        for (int16_t x = 0; (x < N8_LOGO_W) && (x < upToCol); x++)
        {
            if (n8_logo[y][x >> 3] & (0x80 >> (x & 7)))
            {
                point_t p = { (int16_t)(ox + x), (int16_t)(oy + y) };
                gfx_setPixel(p, n8_blue);
            }
        }
    }
}

void n8_splashScreen(bool animate)
{
    const int16_t ox = (CONFIG_SCREEN_WIDTH - N8_LOGO_W) / 2;
    #if CONFIG_SCREEN_HEIGHT > 64
    const int16_t oy     = 24;
    const int16_t textY  = oy + N8_LOGO_H + 14;
    const int16_t barY   = textY + 6;
    #else
    const int16_t oy     = 2;
    const int16_t textY  = oy + N8_LOGO_H + 8;
    const int16_t barY   = textY + 2;
    #endif
    const int16_t barX   = 14;
    const int16_t barW   = CONFIG_SCREEN_WIDTH - 2 * barX;
    #if CONFIG_SCREEN_HEIGHT > 64
    const point_t callPos = { 0, CONFIG_SCREEN_HEIGHT - 8 };
    #else
    const point_t callPos = { 0, CONFIG_SCREEN_HEIGHT - 2 };
    #endif

    if (animate)
    {
        // 1. Logo aufdecken, Abtastkante 8 px je Bild
        for (int16_t col = 0; col <= N8_LOGO_W + 8; col += 8)
        {
            n8_background(false);
            drawLogo(ox, oy, col);
            if (col < N8_LOGO_W)
            {
                point_t a = { (int16_t)(ox + col), (int16_t)(oy - 1) };
                point_t b = { (int16_t)(ox + col), (int16_t)(oy + N8_LOGO_H) };
                gfx_drawLine(a, b, n8_white);
            }
            gfx_render();
            sleepFor(0u, FRAME_MS);
        }
    }

    // 2. Schriftzug und Balken
    const int16_t steps = animate ? 12 : 0;
    for (int16_t s = 0; s <= steps; s++)
    {
        n8_background(false);
        drawLogo(ox, oy, N8_LOGO_W);
        point_t tp = { 0, textY };
        #if CONFIG_SCREEN_HEIGHT > 64
        gfx_print(tp, FONT_SIZE_8PT, TEXT_ALIGN_CENTER, n8_white, "DMR-RTX");
        #else
        gfx_print(tp, FONT_SIZE_6PT, TEXT_ALIGN_CENTER, n8_white, "DMR-RTX");
        #endif

        uint16_t w = (steps == 0) ? barW : (uint16_t)((barW * s) / steps);
        #ifdef N8_COLOR_DISPLAY
        // Glas-Spur mit Farbverlauf wie das S-Meter
        static const color_t track = { 255, 255, 255, 28 };
        n8_fillRoundRect(barX, barY, barW, 6, 3, track);
        for (int16_t x = 0; x < (int16_t)w; x++)
        {
            uint8_t in = (x == 0 || x == (int16_t)w - 1) ? 1 : 0;
            point_t a = { (int16_t)(barX + x), (int16_t)(barY + in) };
            point_t b = { (int16_t)(barX + x), (int16_t)(barY + 5 - in) };
            gfx_drawLine(a, b, n8_meterColor((uint16_t)((x * 9) / 11), barW));
        }

        if (state.settings.callsign[0] != '\0')
        {
            static const color_t pill = { 0x5a, 0xc8, 0xfa, 50 };
            uint16_t pw = n8_pillWidth(13, FONT_SIZE_6PT,
                                       state.settings.callsign);
            n8_pill((CONFIG_SCREEN_WIDTH - pw) / 2, CONFIG_SCREEN_HEIGHT - 20,
                    13, FONT_SIZE_6PT, pill, n8_white,
                    state.settings.callsign);
        }
        (void) callPos;
        #else
        // Segmente wie beim S-Meter: 3 px Balken, 1 px Luecke
        for (int16_t x = 0; x < (int16_t)w; x += 4)
        {
            point_t r = { (int16_t)(barX + x), barY };
            gfx_drawRect(r, 3, 2, (x > (barW * 3) / 4) ? n8_blue : n8_white, true);
        }

        if (state.settings.callsign[0] != '\0')
            gfx_print(callPos, FONT_SIZE_6PT, TEXT_ALIGN_CENTER, n8_white,
                      state.settings.callsign);
        #endif

        if (animate)
        {
            gfx_render();
            sleepFor(0u, FRAME_MS);
        }
    }
}
