/*
 * N8-DMR-RTX – eigene Menue-Icons im N8-Design
 *
 * Alle Icons sind Vektorzeichnungen (Kreise, Linien, Rechtecke), damit sie auf
 * Farb- und Schwarz-Weiss-Displays in jeder Groesse sauber aussehen.
 *
 * SPDX-FileCopyrightText: Copyright 2026 N8schicht
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#ifndef N8_ICONS_H
#define N8_ICONS_H

#include <stdint.h>
#include "core/graphics.h"

enum n8Icon {
    N8_ICON_SQUELCH = 0,
    N8_ICON_BANKS,
    N8_ICON_CHANNELS,
    N8_ICON_CONTACTS,
    N8_ICON_GPS,
    N8_ICON_MESSAGES,
    N8_ICON_SETTINGS,
    N8_ICON_INFO,
    N8_ICON_ABOUT,
    N8_ICON_NUM,
};

/**
 * Draw a menu icon glyph.
 *
 * @param icon: which icon.
 * @param x, y: top left corner of the 16x16 glyph box.
 * @param fg: glyph colour.
 * @param bg: colour used to cut holes into filled shapes.
 */
void n8_drawIcon(enum n8Icon icon, int16_t x, int16_t y, color_t fg,
                 color_t bg);

/**
 * Tile colour of an icon on colour displays (N8 palette).
 */
color_t n8_iconColor(enum n8Icon icon);

#endif /* N8_ICONS_H */
