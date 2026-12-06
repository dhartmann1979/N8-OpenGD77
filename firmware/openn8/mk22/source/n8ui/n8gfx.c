// SPDX-License-Identifier: MIT
// Copyright (c) 2026 The RadioFoundry Authors
// Copyright (c) 2026 Die N8schicht
//
// OpenN8: drawing primitives and text after N8-GD-88 / RadioFoundry core/ui/gfx.c (MIT). Clipped to the screen.
#include <string.h>
#include "n8gfx.h"

static int width, height, bpp;

void n8gfx_init(int w, int h, int b)
{
	width = w;
	height = h;
	bpp = b;
}

int n8gfx_width(void) { return width; }
int n8gfx_height(void) { return height; }
int n8gfx_bpp(void) { return bpp; }

void n8gfx_fill(int x, int y, int w, int h, n8c_t c)
{
	int x1 = x + w, y1 = y + h;
	if (x < 0) x = 0;
	if (y < 0) y = 0;
	if (x1 > width) x1 = width;
	if (y1 > height) y1 = height;
	if (x >= x1)
		return;
	for (; y < y1; y++)
		n8be_span(x, x1, y, c);
}

void n8gfx_pixel(int x, int y, n8c_t c)
{
	if (x >= 0 && y >= 0 && x < width && y < height)
		n8be_span(x, x + 1, y, c);
}

void n8gfx_hline(int x, int y, int w, n8c_t c) { n8gfx_fill(x, y, w, 1, c); }
void n8gfx_vline(int x, int y, int h, n8c_t c) { n8gfx_fill(x, y, 1, h, c); }

void n8gfx_rect(int x, int y, int w, int h, n8c_t c)
{
	n8gfx_fill(x, y, w, 1, c);
	n8gfx_fill(x, y + h - 1, w, 1, c);
	n8gfx_fill(x, y + 1, 1, h - 2, c);
	n8gfx_fill(x + w - 1, y + 1, 1, h - 2, c);
}

void n8gfx_round_fill(int x, int y, int w, int h, n8c_t c)
{
	n8gfx_fill(x + 1, y, w - 2, h, c);
	n8gfx_vline(x, y + 1, h - 2, c);
	n8gfx_vline(x + w - 1, y + 1, h - 2, c);
}

#if defined(N8UI_COLOUR)
// a/3 of fg over bg, per channel
static n8c_t blend(n8c_t fg, n8c_t bg, unsigned a)
{
	unsigned r = ((fg >> 11) * a + (bg >> 11) * (3u - a) + 1u) / 3u;
	unsigned g = (((fg >> 5) & 0x3Fu) * a + ((bg >> 5) & 0x3Fu) * (3u - a) + 1u) / 3u;
	unsigned b = ((fg & 0x1Fu) * a + (bg & 0x1Fu) * (3u - a) + 1u) / 3u;
	return (n8c_t)(r << 11 | g << 5 | b);
}
#endif

// Latin-1 0xA0..0xFF as plain ASCII, for a font without those glyphs
static const char fold[] = " !cLoY|S ca<--r-o+23'uP.,1o>///?"
			   "AAAAAAACEEEEIIIIDNOOOOOxOUUUUYPB"
			   "aaaaaaaceeeeiiiidnooooo/ouuuuypy";

static const uint8_t *glyph(const n8font_t *f, uint8_t c, int *top, int *rows)
{
	unsigned slot;
	if (c >= 0x20 && c < 0x7F) {
		slot = c - 0x20u;
	} else if (c >= 0x80 && c < 0x84) {
		if (f->missing & (1u << (c - 0x80)))
			return NULL;
		slot = 95u + (c - 0x80u);
	} else if (c >= 0xA0 && f->latin1) {
		slot = 95u + 4u + (c - 0xA0u);
	} else if (c >= 0xA0) {
		slot = (unsigned)fold[c - 0xA0] - 0x20u;
	} else {
		return NULL;
	}
	const uint8_t *g = f->bits + f->index[slot];
	*top = g[0];
	*rows = g[1];
	return g + 2;
}

// Extra glyphs a font lacks, drawn from primitives inside the cell
static void fallback_glyph(const n8font_t *f, int x, int y, uint8_t c, n8c_t fg)
{
	int dot = f->w >= 10 ? 2 : 1;
	int base = y + f->ascent;
	switch (c) {
	case 0x80: {
		int gap = f->w / 3;
		for (int i = 0; i < 3; i++)
			n8gfx_fill(x + gap / 2 + i * gap, base - dot, dot, dot, fg);
		break;
	}
	case 0x81:
		n8gfx_fill(x + (f->w - dot * 2) / 2, y + f->ascent / 2 + 1, dot * 2, dot * 2, fg);
		break;
	case 0x82: {
		int mid = y + f->ascent / 2 + 1;
		int len = f->w - 1;
		n8gfx_hline(x, mid, len, fg);
		for (int i = 1; i <= f->w / 3; i++) {
			n8gfx_pixel(x + len - 1 - i, mid - i, fg);
			n8gfx_pixel(x + len - 1 - i, mid + i, fg);
		}
		break;
	}
	case 0x83:
		n8gfx_rect(x + 1, y + 1, dot + 2, dot + 2, fg);
		break;
	default:
		break;
	}
}

int n8gfx_text(const n8font_t *f, int x, int y, const char *s, n8c_t fg)
{
	int bytes = (f->w * f->bpp + 7) / 8;
	for (; *s; s++, x += f->w) {
		if (x >= width)
			break;
		if (x + f->w <= 0 || y >= height || y + f->h <= 0)
			continue;
		int top, rows;
		const uint8_t *g = glyph(f, (uint8_t)*s, &top, &rows);
		if (g == NULL) {
			fallback_glyph(f, x, y, (uint8_t)*s, fg);
			continue;
		}
		for (int r = 0; r < rows; r++, g += bytes) {
			int yy = y + top + r;
			if (yy < 0 || yy >= height)
				continue;
			for (int col = 0; col < f->w; col++) {
				unsigned a = f->bpp == 2 ? (g[col >> 2] >> (6 - 2 * (col & 3))) & 3u :
					     (g[col >> 3] & (0x80u >> (col & 7))) ? 3u : 0;
				int xx = x + col;
				if (a == 0 || xx < 0 || xx >= width)
					continue;
#if defined(N8UI_COLOUR)
				if (a != 3) {
					n8be_span(xx, xx + 1, yy, blend(fg, n8be_get(xx, yy), a));
					continue;
				}
#endif
				n8be_span(xx, xx + 1, yy, fg);
			}
		}
		// OpenN8: German umlauts on a font without Latin-1 (Spleen 5x8): the folded letter and two dots above it
		uint8_t u = (uint8_t)*s;
		if (!f->latin1 && (u == 0xC4 || u == 0xD6 || u == 0xDC || u == 0xE4 || u == 0xF6 || u == 0xFC)) {
			int dy = y + (top >= 2 ? top - 2 : 0);
			n8gfx_pixel(x + 1, dy, fg);
			n8gfx_pixel(x + f->w - 2, dy, fg);
		}
	}
	return x;
}

int n8gfx_text_width(const n8font_t *f, const char *s)
{
	return (int)strlen(s) * f->w;
}

// Shortened in the middle with an ellipsis when it does not fit
void n8gfx_text_fit(const n8font_t *f, const char *s, int max_w, char *out, size_t out_len)
{
	if (out_len == 0)
		return;
	size_t n = strlen(s);
	int fit = max_w / f->w;
	if (fit < 0)
		fit = 0;
	if ((int)n <= fit && n < out_len) {
		memcpy(out, s, n + 1);
		return;
	}
	if ((size_t)fit > out_len - 1)
		fit = (int)out_len - 1;
	if (fit <= 1) {
		if (fit == 1) {
			out[0] = s[0];
			out[1] = 0;
		} else {
			out[0] = 0;
		}
		return;
	}
	int keep = fit - 1;
	int head = (keep + 1) / 2, tail = keep - head;
	memcpy(out, s, (size_t)head);
	out[head] = N8_GLYPH_ELLIPSIS[0];
	memcpy(out + head + 1, s + n - (size_t)tail, (size_t)tail);
	out[head + 1 + tail] = 0;
}

void n8gfx_icon_battery(int x, int y, int w, int h, uint8_t pct, n8c_t outline, n8c_t fill)
{
	int nub = h >= 8 ? 2 : 1;
	int body = w - nub;
	n8gfx_rect(x, y, body, h, outline);
	n8gfx_fill(x + body, y + h / 4, nub, h - 2 * (h / 4), outline);
	int inner = body - 4;
	int lit = pct >= 100 ? inner : (inner * pct + 50) / 100;
	if (pct > 0 && lit == 0)
		lit = 1;
	n8gfx_fill(x + 2, y + 2, lit, h - 4, fill);
}

void n8gfx_icon_bars(int x, int y, int w, int h, uint8_t count, uint8_t lit, n8c_t on, n8c_t off)
{
	if (count == 0)
		return;
	int pitch = (w + 1) / count;
	int bw = pitch - 1 < 1 ? 1 : pitch - 1;
	for (int i = 0; i < count; i++) {
		int bh = h * (i + 1) / count;
		if (bh < 1)
			bh = 1;
		n8c_t c = i < lit ? on : off;
		if (i < lit || off != on)
			n8gfx_fill(x + i * pitch, y + h - bh, bw, bh, c);
	}
}

int n8gfx_pill(const n8font_t *f, int x, int y, int h, const char *s, n8c_t fg, n8c_t bg)
{
	int pad = f->w >= 8 ? 4 : 3;
	int w = n8gfx_text_width(f, s) + 2 * pad;
	n8gfx_round_fill(x, y, w, h, bg);
	n8gfx_text(f, x + pad, y + (h - f->h + 1) / 2, s, fg);
	return w;
}
