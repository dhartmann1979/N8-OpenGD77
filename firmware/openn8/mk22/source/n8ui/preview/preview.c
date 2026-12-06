// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Die N8schicht
//
// Host preview of the OpenN8 screens (n8ui) on the GD-77's 128x64 panel: writes one PBM per screen.
//   cc -I.. -o preview preview.c ../n8ui.c ../n8gfx.c ../n8fonts.c && ./preview out/
#include <stdio.h>
#include <string.h>
#include "n8ui.h"

static int W = 128, H = 64;
static unsigned char fb[64][128];

void n8be_span(int x0, int x1, int y, n8c_t c)
{
	if (y < 0 || y >= H) return;
	for (int x = x0 < 0 ? 0 : x0; x < x1 && x < W; x++) fb[y][x] = c ? 1 : 0;
}
n8c_t n8be_get(int x, int y) { return (x >= 0 && x < W && y >= 0 && y < H) ? fb[y][x] : 0; }

static void save(const char *dir, const char *name)
{
	char p[256];
	snprintf(p, sizeof p, "%s/%s.pbm", dir, name);
	FILE *f = fopen(p, "w");
	fprintf(f, "P1\n%d %d\n", W, H);
	for (int y = 0; y < H; y++) {
		for (int x = 0; x < W; x++) fputc(fb[y][x] ? '1' : '0', f);
		fputc('\n', f);
	}
	fclose(f);
}

int main(int argc, char **argv)
{
	const char *dir = argc > 1 ? argv[1] : ".";
	n8ui_strip_t s = { N8UI_IDLE, "DMR", "AFU", false, 2, 84, false, false };

	n8ui_begin(W, H);
	n8ui_clear();
	n8ui_strip(&s, NULL);
	n8ui_home_t h = { 3, "N8 Relais", false, false, "Zone Hannover", "TG 262 Deutschland", true, false, "TS1 CC1", 1, "1W",
		false, NULL, "Noch keine Rufe geh\xf6rt", false, -1, "Gr\xfcn Men\xfc", "Rot VFO" };
	n8ui_home(&h);
	save(dir, "home_dmr");

	s.mode = "FM";
	n8ui_strip(&s, NULL);
	n8ui_home_t f = { 2, "DB0HAN", false, false, NULL, "439.100 MHz -7.6M", false, false, "T88.5 12.5k", 2, "5W", true,
		"SQ5", "Empfang", false, -1, "Gr\xfcn Men\xfc", "Rot VFO" };
	n8ui_home(&f);
	save(dir, "home_fm");

	s.state = N8UI_RX;
	s.bars = 4;
	f.activity = "Empfang";
	n8ui_strip(&s, NULL);
	n8ui_home(&f);
	save(dir, "home_fm_rx");

	s.state = N8UI_IDLE;
	s.mode = "FM";
	s.bars = 0;
	n8ui_strip(&s, NULL);
	n8ui_home_t v = { 0, "145.500", true, false, NULL, "145.500 MHz", true, false, "Kein Ton 25k", 1, "1W", false,
		"SQ5", "VFO A", false, -1, "Gr\xfcn Men\xfc", "Rot Kanal" };
	n8ui_home(&v);
	save(dir, "home_vfo");

	s.state = N8UI_RX;
	s.mode = "DMR";
	n8ui_begin(W, H);
	n8ui_clear();
	n8ui_strip(&s, "TG 262 Deutschl.");
	n8ui_call("DL1ABC Jan", "2621234 TS1", "\"DL1ABC Jan - Hannover\"", "TG 262 Deutschland", "PTT antwortet");
	save(dir, "rx_group");

	s.state = N8UI_TX;
	n8ui_begin(W, H);
	n8ui_clear();
	n8ui_strip(&s, "TG 262");
	n8ui_tx("SPRICHT", "TG 262 Deutschland", "TS1 CC1 Gruppe", "0:07 von 3:00", "PTT loslassen zum Beenden");
	save(dir, "tx");

	s.state = N8UI_IDLE;
	n8ui_begin(W, H);
	n8ui_clear();
	n8ui_strip(&s, "Men\xfc");
	const char *items[] = { "Zonen", "Kontakte", "Kanaldetails", "Zuletzt geh\xf6rt", "Optionen", "Ger\xe4teinfo" };
	for (int r = 0; r < n8ui_list_rows() && r < 6; r++)
		n8ui_list_row(r, r == 0, r + 1, items[r], NULL);
	n8ui_list_marks(false, true);
	n8ui_hint("Gr\xfcn OK", "Rot Zur\xfc" "ck");
	save(dir, "menu");

	n8ui_begin(W, H);
	n8ui_clear();
	n8ui_strip(&s, "Ton");
	char e0[] = "Timeout-Ton:Aus", e1[] = "Lautst. Piep:100%", e2[] = "Tastenpiep:An", e3[] = "DMR Mik.:0dB", e4[] = "FM Mik.:0dB";
	char *es[] = { e0, e1, e2, e3, e4 };
	for (int r = 0; r < 5; r++) {
		const char *val = n8ui_split_entry(es[r]);
		n8ui_list_row(r, r == 2, 0, es[r], val);
	}
	n8ui_list_marks(true, true);
	n8ui_hint("Gr\xfcn OK", "Rot Zur\xfc" "ck");
	save(dir, "menu_options");

	// Betriebsart umschalten (Optionen > Radio Optionen)
	n8ui_begin(W, H);
	n8ui_clear();
	n8ui_strip(&s, "Radio Optionen");
	char o0[] = "Betriebsart:Freifunk", o1[] = "Bandgrenzen:An", o2[] = "DMR Filterzeit:10s", o3[] = "Scan Pause:5s", o4[] = "Scan Schritt:30ms";
	char *os[] = { o0, o1, o2, o3, o4 };
	for (int r = 0; r < 5; r++) {
		const char *val = n8ui_split_entry(os[r]);
		n8ui_list_row(r, r == 0, 0, os[r], val);
	}
	n8ui_list_marks(false, true);
	n8ui_hint("Gr\xfcn OK", "Rot Zur\xfc" "ck");
	save(dir, "menu_opmode");

	// Freifunk-Modus auf einem PMR446-Kanal
	n8ui_begin(W, H);
	n8ui_clear();
	s.mode = "FMN";
	s.word = "FREI";
	n8ui_strip(&s, NULL);
	n8ui_home_t p = { 1, "PMR 1", false, false, NULL, "446.00625 MHz", false, false, "Kein Ton 12.5k", 2, "0.5W", true,
		"SQ5", "Noch keine Aktivit\xe4t", false, -1, "Gr\xfcn Men\xfc", "Rot VFO" };
	n8ui_home(&p);
	save(dir, "home_frei");
	s.word = "AFU";

	// Dual watch (VFO A and B)
	n8ui_begin(W, H);
	n8ui_clear();
	s.mode = "FM";
	s.word = "DUAL";
	n8ui_strip(&s, NULL);
	n8ui_pane_t da = { NULL, "149.025", "PTT", "3h her", "Kein Ton 12.5k", NULL, true, false };
	n8ui_pane_t db = { NULL, "446.19375", NULL, "42m her", "TS2 CC1", "DMR", false, false };
	n8ui_dual(&da, &db, "Dual A+B", "Taste stopp");
	save(dir, "home_dual");
	s.state = N8UI_RX;
	s.mode = "DMR";
	s.bars = 4;
	n8ui_strip(&s, NULL);
	da.pill = NULL;
	da.selected = false;
	db.pill = "RX";
	db.rx = true;
	db.selected = true;
	db.info = "DL1ABC TG 262";
	n8ui_dual(&da, &db, "Dual A+B", "Taste stopp");
	save(dir, "home_dual_rx");
	s.state = N8UI_IDLE;
	s.bars = 2;
	s.word = "AFU";

	H = 48;
	n8ui_begin(W, H);
	n8ui_clear();
	s.mode = "DMR";
	n8ui_strip(&s, NULL);
	n8ui_home(&h);
	save(dir, "rd5r_home");
	return 0;
}
