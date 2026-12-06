// SPDX-License-Identifier: MIT
// Copyright (c) 2026 The RadioFoundry Authors
// Copyright (c) 2026 Die N8schicht
//
// OpenN8: the drawing layer of N8-GD-88 (RadioFoundry core/ui/gfx.c and font.h, MIT), cut down to what OpenN8's
// screens need, so that the status strip, Home and the menus look exactly like on the N8-GD-88. It draws through two
// functions the platform provides (n8be_span, n8be_get) into OpenN8's own frame buffer. See LICENSES/ in this folder.
#ifndef N8GFX_H
#define N8GFX_H

#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>

typedef uint16_t n8c_t;		// RGB565; 0 / 1 on a 1 bpp panel
#define N8RGB(r, g, b)	((n8c_t)((((r) & 0xF8u) << 8) | (((g) & 0xFCu) << 3) | ((b) >> 3)))

// Extra glyphs inside ordinary strings
#define N8_GLYPH_ELLIPSIS	"\x80"
#define N8_GLYPH_DOT		"\x81"
#define N8_GLYPH_ARROW		"\x82"
#define N8_GLYPH_DEGREE		"\x83"

typedef struct {
	uint8_t w, h, ascent, missing, bpp;
	bool latin1;
	const uint8_t *bits;
	const uint16_t *index;
} n8font_t;

extern const n8font_t n8font_5x8;
#if defined(N8UI_COLOUR)
extern const n8font_t n8font_6x12, n8font_8x16, n8font_12x24;	// JetBrains Mono Bold, anti-aliased
#else
extern const n8font_t n8font_6x12, n8font_8x16;			// Spleen, 1 bit
#endif

// The platform: one row segment x0..x1-1 in one color, and a pixel back (for anti-aliased edges)
void n8be_span(int x0, int x1, int y, n8c_t c);
n8c_t n8be_get(int x, int y);

void n8gfx_init(int w, int h, int bpp);
int n8gfx_width(void);
int n8gfx_height(void);
int n8gfx_bpp(void);

void n8gfx_fill(int x, int y, int w, int h, n8c_t c);
void n8gfx_pixel(int x, int y, n8c_t c);
void n8gfx_hline(int x, int y, int w, n8c_t c);
void n8gfx_vline(int x, int y, int h, n8c_t c);
void n8gfx_rect(int x, int y, int w, int h, n8c_t c);
void n8gfx_round_fill(int x, int y, int w, int h, n8c_t c);
int n8gfx_text(const n8font_t *f, int x, int y, const char *s, n8c_t fg);
int n8gfx_text_width(const n8font_t *f, const char *s);
void n8gfx_text_fit(const n8font_t *f, const char *s, int max_w, char *out, size_t out_len);
void n8gfx_icon_battery(int x, int y, int w, int h, uint8_t pct, n8c_t outline, n8c_t fill);
void n8gfx_icon_bars(int x, int y, int w, int h, uint8_t count, uint8_t lit, n8c_t on, n8c_t off);
int n8gfx_pill(const n8font_t *f, int x, int y, int h, const char *s, n8c_t fg, n8c_t bg);

#endif
