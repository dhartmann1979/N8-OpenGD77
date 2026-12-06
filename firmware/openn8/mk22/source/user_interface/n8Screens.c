/*
 * OpenN8: the N8-GD-88 look on OpenGD77's screens (status strip, Home in channel and VFO mode, a call heard,
 * transmitting, menus). OpenGD77 keeps every function; this file only gathers the data and hands it to n8ui
 * (source/n8ui, MIT, after N8-GD-88 core/ui). Copyright (C) 2026 Die N8schicht. Licence as OpenGD77 (LICENCE.txt).
 */
#include <stdio.h>
#include <string.h>
#include "n8ui.h"
#include "main.h"
#include "hardware/UC1701.h"
#include "hardware/HR-C6000.h"
#include "functions/settings.h"
#include "functions/sound.h"
#include "functions/trx.h"
#include "functions/codeplug.h"
#include "user_interface/menuSystem.h"
#include "user_interface/uiUtilities.h"
#include "user_interface/uiLocalisation.h"
#include "functions/ticks.h"
#include "user_interface/n8Screens.h"
#include "functions/freifunk.h"

static bool n8Ready = false;

// n8ui draws through these into OpenGD77's frame buffer: 8 rows per byte, bit 0 at the top
void n8be_span(int x0, int x1, int y, n8c_t c)
{
	if (y < 0 || y >= DISPLAY_SIZE_Y)
	{
		return;
	}
	uint8_t *buf = displayGetScreenBuffer();
	uint8_t bit = (uint8_t)(1u << (y & 7));
	uint8_t *row = buf + ((y >> 3) << 7);
	if (x0 < 0)
	{
		x0 = 0;
	}
	if (x1 > DISPLAY_SIZE_X)
	{
		x1 = DISPLAY_SIZE_X;
	}
	for (int x = x0; x < x1; x++)
	{
		if (c)
		{
			row[x] |= bit;
		}
		else
		{
			row[x] &= (uint8_t)~bit;
		}
	}
}

n8c_t n8be_get(int x, int y)
{
	if ((x < 0) || (x >= DISPLAY_SIZE_X) || (y < 0) || (y >= DISPLAY_SIZE_Y))
	{
		return 0;
	}
	return (displayGetScreenBuffer()[((y >> 3) << 7) + x] >> (y & 7)) & 1u;
}

static void n8Init(void)
{
	if (!n8Ready)
	{
		n8ui_begin(DISPLAY_SIZE_X, DISPLAY_SIZE_Y);
		n8Ready = true;
	}
}

// --- formatting --------------------------------------------------------------------------------------------------

// A frequency in OpenGD77's 10 Hz units: three decimals where the rest is zero, else five
static void n8Freq(char *out, size_t len, uint32_t f)
{
	uint32_t mhz = f / 100000u, rest = f % 100000u;
	if ((rest % 100u) == 0u)
	{
		snprintf(out, len, "%u.%03u", (unsigned)mhz, (unsigned)(rest / 100u));
	}
	else
	{
		snprintf(out, len, "%u.%05u", (unsigned)mhz, (unsigned)rest);
	}
}

// The repeater offset as N8-GD-88 shows it: +600k, -7.6M
static void n8Split(char *out, size_t len, uint32_t rx, uint32_t tx)
{
	int32_t d = (int32_t)tx - (int32_t)rx;
	char sign = (d < 0) ? '-' : '+';
	uint32_t khz = (uint32_t)((d < 0) ? -d : d) / 100u;
	if (khz >= 1000u)
	{
		if ((khz % 1000u) == 0u)
		{
			snprintf(out, len, "%c%uM", sign, (unsigned)(khz / 1000u));
		}
		else
		{
			snprintf(out, len, "%c%u.%uM", sign, (unsigned)(khz / 1000u), (unsigned)((khz % 1000u) / 100u));
		}
	}
	else
	{
		snprintf(out, len, "%c%uk", sign, (unsigned)khz);
	}
}

static void n8Tone(char *out, size_t len, uint16_t tone, char prefix)
{
	CodeplugCSSTypes_t type = codeplugGetCSSType(tone);
	if (type == CSS_TYPE_CTCSS)
	{
		snprintf(out, len, "%c%u.%u", prefix, tone / 10u, tone % 10u);
	}
	else if (type & CSS_TYPE_DCS)
	{
		char p[2] = { (prefix == 'T') ? 0 : prefix, 0 };
		dcsPrintf(out, len, p, tone);
	}
	else
	{
		out[0] = 0;
	}
}

static uint8_t n8RssiBars(int dbm)
{
	if (dbm >= -88) return 4;
	if (dbm >= -98) return 3;
	if (dbm >= -108) return 2;
	if (dbm >= -118) return 1;
	return 0;
}

static bool n8Receiving(void)
{
	return (trxTransmissionEnabled == false) && ((getAudioAmpStatus() & AUDIO_AMP_MODE_RF) != 0);
}

// --- dual watch --------------------------------------------------------------------------------------------------

// OpenGD77's dual watch (VFO A and B in turn): the N8-GD-88 dual Home, when each was last heard
static uint32_t n8HeardMs[2];
static bool n8HeardSeen[2];

static bool n8DualActive(void)
{
	return (menuSystemGetCurrentMenuNumber() == UI_VFO_MODE) && uiDataGlobal.Scan.active &&
			(uiDataGlobal.Scan.scanType == SCAN_TYPE_DUAL_WATCH);
}

// "8s her", "42m her", "3h her" (N8-GD-88 sb_age)
static void n8Age(char *out, size_t len, uint32_t ms)
{
	uint32_t s = ms / 1000u;
	if (s < 60u)
	{
		snprintf(out, len, "%us her", (unsigned)s);
	}
	else if (s < 3600u)
	{
		snprintf(out, len, "%um her", (unsigned)(s / 60u));
	}
	else
	{
		snprintf(out, len, "%uh her", (unsigned)(s / 3600u));
	}
}

static void n8DualPane(int i, n8ui_pane_t *p, char *name, char *info, char *note, size_t len)
{
	struct_codeplugChannel_t *ch = &settingsVFOChannel[i];
	bool cur = (nonVolatileSettings.currentVFONumber == i);
	bool rx = cur && n8Receiving();
	memset(p, 0, sizeof(*p));
	n8Freq(name, len, ch->rxFreq);
	p->name = name;
	if (ch->chMode == RADIO_MODE_DIGITAL)
	{
		snprintf(info, len, "TS%d CC%d", codeplugChannelIsFlagSet(ch, CHANNEL_FLAG_TIMESLOT_TWO) ? 2 : 1, ch->rxColor);
		p->info_right = "DMR";
	}
	else
	{
		char t[12];
		n8Tone(t, sizeof(t), (ch->txTone != CODEPLUG_CSS_TONE_NONE) ? ch->txTone : ch->rxTone, 'T');
		snprintf(info, len, "%s %s", t[0] ? t : "Kein Ton", codeplugChannelIsFlagSet(ch, CHANNEL_FLAG_BW_25K) ? "25k" : "12.5k");
		p->info_right = "FM";
	}
	p->info = info;
	if (rx && (ch->chMode == RADIO_MODE_DIGITAL) && (LinkHead != NULL) && (LinkHead->id != 0))
	{
		p->info = LinkHead->contact;	// the caller, as on the N8-GD-88
	}
	if (n8HeardSeen[i])
	{
		n8Age(note, len, ticksGetMillis() - n8HeardMs[i]);
		p->note = note;
	}
	p->selected = cur;
	p->rx = rx;
	p->pill = rx ? "RX" : (cur ? "PTT" : NULL);
}

static void n8RenderDual(void)
{
	n8ui_pane_t a, b;
	char an[16], ai[24], aa[12], bn[16], bi[24], ba[12];
	n8DualPane(0, &a, an, ai, aa, sizeof(an));
	n8DualPane(1, &b, bn, bi, ba, sizeof(bn));
	n8ui_dual(&a, &b, "Dual A+B", "Taste stopp");
}

// --- status strip ------------------------------------------------------------------------------------------------

void n8RenderHeader(bool isVFODualWatchScanning, bool isVFOSweepScanning)
{
	static bool blink = false;
	static uint32_t blinkTime = 0;
	n8Init();

	n8ui_strip_t s;
	memset(&s, 0, sizeof(s));
	s.state = trxTransmissionEnabled ? N8UI_TX : (n8Receiving() ? N8UI_RX : N8UI_IDLE);
	if (trxGetMode() == RADIO_MODE_DIGITAL)
	{
		s.mode = "DMR";
	}
	else
	{
		s.mode = trxGetBandwidthIs25kHz() ? "FM" : "FMN";
	}

	bool scanning = (uiDataGlobal.Scan.active || uiDataGlobal.Scan.toneActive);
	if (scanning || batteryIsLowWarning())
	{
		if ((ticksGetMillis() - blinkTime) > 500)
		{
			blinkTime = ticksGetMillis();
			blink = !blink;
		}
	}
	if (isVFODualWatchScanning || n8DualActive())
	{
		s.word = "DUAL";	// as on the N8-GD-88
		if (n8Receiving() && (nonVolatileSettings.currentVFONumber < 2))
		{
			n8HeardMs[nonVolatileSettings.currentVFONumber] = ticksGetMillis();
			n8HeardSeen[nonVolatileSettings.currentVFONumber] = true;
		}
	}
	else if (isVFOSweepScanning)
	{
		s.word = "SWEEP";
	}
	else if (scanning)
	{
		s.word = "SCAN";
		s.word_inverse = blink;
	}
	else if (monitorModeData.isEnabled)
	{
		s.word = "MON";
	}
	else if (settingsUsbMode == USB_MODE_HOTSPOT)
	{
		s.word = "HS";
	}
	else
	{
		// Betriebsart wie am N8-GD-88: FREI (nur PMR446/Freenet) oder AFU
		s.word = freifunkIsModeActive() ? "FREI" : "AFU";
	}

	s.bars = trxTransmissionEnabled ? -1 : (int8_t)n8RssiBars(trxGetRSSIdBm());
	s.battery = (int8_t)getBatteryPercentage();
	s.battery_low = batteryIsLowWarning() && blink;
	n8ui_strip(&s, NULL);
}

void n8RedrawHeader(bool isVFODualWatchScanning, bool isVFOSweepScanning)
{
	n8Init();
	n8ui_strip_clear();
	n8RenderHeader(isVFODualWatchScanning, isVFOSweepScanning);
	displayRenderRows(0, 2);
}

// --- Home -------------------------------------------------------------------------------------------------------

static void n8Chips(n8ui_home_t *h, char *chips, size_t clen, char *tail, size_t tlen, char *pw, size_t plen)
{
	int level = trxGetPowerLevel();
	if ((level < 0) || (level > 9))
	{
		level = 0;
	}
	snprintf(pw, plen, "%s%s", POWER_LEVELS[level], POWER_LEVEL_UNITS[level]);
	h->power = pw;
	h->power_level = (uint8_t)((level <= 3) ? 1 : ((level == 4) ? 2 : ((level <= 6) ? 3 : 4)));
	h->power_max = (level >= 8);

	if (trxGetMode() == RADIO_MODE_DIGITAL)
	{
		snprintf(chips, clen, "TS%d CC%d", trxGetDMRTimeSlot() + 1, trxGetDMRColourCode());
		h->chips_tail = NULL;
	}
	else
	{
		char t[12], r[12];
		n8Tone(t, sizeof(t), currentChannelData->txTone, 'T');
		n8Tone(r, sizeof(r), currentChannelData->rxTone, 'R');
		if ((t[0] == 0) && (r[0] == 0))
		{
			snprintf(chips, clen, "%s %s", "Kein Ton", trxGetBandwidthIs25kHz() ? "25k" : "12.5k");
		}
		else if ((currentChannelData->rxTone == currentChannelData->txTone) || (r[0] == 0))
		{
			snprintf(chips, clen, "%s %s", (t[0] ? t : r), trxGetBandwidthIs25kHz() ? "25k" : "12.5k");
		}
		else
		{
			snprintf(chips, clen, "%s %s", t[0] ? t : r, trxGetBandwidthIs25kHz() ? "25k" : "12.5k");
		}
		int sql = (currentChannelData->sql == 0) ? nonVolatileSettings.squelchDefaults[trxCurrentBand[TRX_RX_FREQ_BAND]] : currentChannelData->sql;
		snprintf(tail, tlen, "SQ%d", (sql > 0) ? (sql - 1) / 2 : 0);
		h->chips_tail = tail;
	}
	h->chips = chips;
}

// The talk line: DMR's talk group or contact, FM's frequency and the repeater offset
static void n8Talk(n8ui_home_t *h, char *buf, size_t len, bool vfo)
{
	if (trxGetMode() == RADIO_MODE_DIGITAL)
	{
		if (nonVolatileSettings.overrideTG != 0)
		{
			uiUtilityBuildTgOrPCDisplayName(buf, len);
			h->talk_framed = true;
		}
		else
		{
			codeplugUtilConvertBufToString(currentContactData.name, buf, 16);
		}
		h->talk_arrow = true;
	}
	else
	{
		char f[16], o[12];
		uint32_t rx = uiDataGlobal.reverseRepeaterChannel ? currentChannelData->txFreq : currentChannelData->rxFreq;
		uint32_t tx = uiDataGlobal.reverseRepeaterChannel ? currentChannelData->rxFreq : currentChannelData->txFreq;
		if (vfo)
		{
			n8Freq(f, sizeof(f), tx);
			snprintf(buf, len, "%s MHz", f);
			h->talk_arrow = true;
		}
		else
		{
			n8Freq(f, sizeof(f), rx);
			if (tx != rx)
			{
				n8Split(o, sizeof(o), rx, tx);
				snprintf(buf, len, "%s MHz %s", f, o);
			}
			else
			{
				snprintf(buf, len, "%s MHz", f);
			}
		}
	}
	h->talk = buf;
}

static void n8Activity(n8ui_home_t *h, const char *idleText)
{
	if (n8Receiving())
	{
		h->activity = "Empfang";	// the signal bars in the strip follow the level
	}
	else if ((trxGetMode() == RADIO_MODE_DIGITAL) && (LinkHead != NULL) && (LinkHead->id != 0))
	{
		h->activity = LinkHead->contact;
	}
	else
	{
		h->activity = idleText;
	}
}

// Transmitting: what PTT reaches, large
static void n8Tx(int txTimeSecs, bool vfo)
{
	char target[24], l1[24], l2[24];
	int tot = currentChannelData->tot * 15;
	if (trxGetMode() == RADIO_MODE_DIGITAL)
	{
		if (nonVolatileSettings.overrideTG != 0)
		{
			uiUtilityBuildTgOrPCDisplayName(target, sizeof(target));
		}
		else
		{
			codeplugUtilConvertBufToString(currentContactData.name, target, 16);
		}
		snprintf(l1, sizeof(l1), "TS%d CC%d %s", trxGetDMRTimeSlot() + 1, trxGetDMRColourCode(),
				((trxTalkGroupOrPcId >> 24) == PC_CALL_FLAG) ? "Privat" : "Gruppe");
	}
	else
	{
		char f[16];
		n8Freq(f, sizeof(f), uiDataGlobal.reverseRepeaterChannel ? currentChannelData->rxFreq : currentChannelData->txFreq);
		snprintf(target, sizeof(target), "%s MHz", f);
		n8Tone(l1, sizeof(l1), currentChannelData->txTone, 'T');
	}
	if (tot > 0)
	{
		snprintf(l2, sizeof(l2), "%d:%02d von %d:%02d", txTimeSecs / 60, txTimeSecs % 60, tot / 60, tot % 60);
	}
	else
	{
		snprintf(l2, sizeof(l2), "%d:%02d", txTimeSecs / 60, txTimeSecs % 60);
	}
	(void)vfo;
	n8ui_tx("SPRICHT", target, l1, l2, "PTT loslassen zum Beenden");
}

void n8RenderChannelHome(int number, const char *name, const char *place, int txTimeSecs)
{
	n8Init();
	if (trxTransmissionEnabled)
	{
		n8Tx(txTimeSecs, false);
		return;
	}
	n8ui_home_t h;
	char talk[32], chips[24], tail[8], pw[8];
	memset(&h, 0, sizeof(h));
	h.meter = -1;
	h.number = number;
	h.name = name;
	h.place = place;
	h.name_inverse = uiDataGlobal.reverseRepeaterChannel;
	n8Talk(&h, talk, sizeof(talk), false);
	n8Chips(&h, chips, sizeof(chips), tail, sizeof(tail), pw, sizeof(pw));
	n8Activity(&h, (trxGetMode() == RADIO_MODE_DIGITAL) ? "Noch keine Rufe geh\xf6rt" : "Noch keine Aktivit\xe4t");
	h.hint_left = "Gr\xfcn Men\xfc";
	h.hint_right = "Rot VFO";
	n8ui_home(&h);
}

void n8RenderVFOHome(int txTimeSecs, int vfoNumber)
{
	n8Init();
	if (trxTransmissionEnabled)
	{
		n8Tx(txTimeSecs, true);
		return;
	}
	if (n8DualActive())
	{
		n8RenderDual();
		return;
	}
	n8ui_home_t h;
	char freq[16], talk[32], chips[24], tail[8], pw[8], act[12];
	memset(&h, 0, sizeof(h));
	h.meter = -1;
	h.vfo = true;
	n8Freq(freq, sizeof(freq), uiDataGlobal.reverseRepeaterVFO ? currentChannelData->txFreq : currentChannelData->rxFreq);
	h.name = freq;
	n8Talk(&h, talk, sizeof(talk), true);
	n8Chips(&h, chips, sizeof(chips), tail, sizeof(tail), pw, sizeof(pw));
	snprintf(act, sizeof(act), "VFO %c", (vfoNumber == 0) ? 'A' : 'B');
	n8Activity(&h, act);
	h.hint_left = "Gr\xfcn Men\xfc";
	h.hint_right = "Rot Kanal";
	n8ui_home(&h);
}

// A call heard (DMR): the caller large, ID and timeslot, the talker alias, the talk group
void n8RenderCall(void)
{
	n8Init();
	char l1[24], l2[40], l3[24];
	const char *caller = LinkHead->contact;
	bool privateCall = ((LinkHead->talkGroupOrPcId >> 24) == PC_CALL_FLAG);

	snprintf(l1, sizeof(l1), "%u TS%d", (unsigned)LinkHead->id, (LinkHead->receivedTS & 1) + 1);
	l2[0] = 0;
	if (LinkHead->talkerAlias[0] != 0)
	{
		snprintf(l2, sizeof(l2), "\"%s\"", LinkHead->talkerAlias);
	}
	if (privateCall)
	{
		snprintf(l3, sizeof(l3), "%s", currentLanguage->private_call);
	}
	else
	{
		snprintf(l3, sizeof(l3), "%s", (((LinkHead->talkGroupOrPcId & 0x00FFFFFF) == ALL_CALL_VALUE) ? currentLanguage->all_call : LinkHead->talkgroup));
	}

	// The strip carries the talk group as the title, after the RX pill
	n8ui_strip_t s;
	memset(&s, 0, sizeof(s));
	s.state = N8UI_RX;
	n8ui_strip(&s, privateCall ? currentLanguage->private_call : LinkHead->talkgroup);
	n8ui_call(caller, l1, l2[0] ? l2 : NULL, l3, privateCall ? "PTT antwortet privat" : "PTT antwortet");
}

// --- menus ------------------------------------------------------------------------------------------------------

static int n8MenuTop = 0;
static int n8MenuCount = -1;
static bool n8MenuNumbered = false;

void n8MenuSetNumbered(bool numbered)
{
	n8MenuNumbered = numbered;
}

void n8MenuTitle(const char *title)
{
	n8Init();
	n8ui_strip_t s;
	memset(&s, 0, sizeof(s));
	s.state = N8UI_IDLE;
	n8ui_strip(&s, title);
	n8MenuNumbered = false;
}

// OpenGD77 asks for rows -N/2 .. N/2 around the focus; N8-GD-88 scrolls a window from the top and moves it only as far
// as the focus needs. The row of loopOffset is loopOffset + N/2
int n8MenuOffset(int maxMenuItems, int loopOffset)
{
	int rows = MENU_MAX_DISPLAYED_ENTRIES;
	int focus = menuDataGlobal.currentItemIndex;
	if (maxMenuItems != n8MenuCount)
	{
		n8MenuCount = maxMenuItems;
		n8MenuTop = 0;
	}
	if (focus < n8MenuTop)
	{
		n8MenuTop = focus;
	}
	if (focus >= (n8MenuTop + rows))
	{
		n8MenuTop = focus - rows + 1;
	}
	if ((n8MenuTop + rows) > maxMenuItems)
	{
		n8MenuTop = (maxMenuItems > rows) ? (maxMenuItems - rows) : 0;
	}
	int idx = n8MenuTop + loopOffset + ((rows - 1) / 2);
	if (idx < 0)
	{
		return MENU_OFFSET_BEFORE_FIRST_ENTRY;
	}
	if (idx >= maxMenuItems)
	{
		return MENU_OFFSET_AFTER_LAST_ENTRY;
	}
	return idx;
}

void n8MenuEntry(int loopOffset, int item, const char *entryText)
{
	n8Init();
	char text[SCREEN_LINE_BUFFER_SIZE + 8];
	int rows = MENU_MAX_DISPLAYED_ENTRIES;
	int row = loopOffset + ((rows - 1) / 2);
	bool focus = (item == menuDataGlobal.currentItemIndex);

	snprintf(text, sizeof(text), "%s", entryText);
	const char *value = n8ui_split_entry(text);
	n8ui_list_row(row, focus, n8MenuNumbered ? (item + 1) : 0, text, value);
	if (row == (rows - 1) || (item == (n8MenuCount - 1)))
	{
		n8ui_list_marks(n8MenuTop > 0, (n8MenuTop + rows) < n8MenuCount);
		n8ui_hint("Gr\xfcn OK", "Rot Zur\xfc" "ck");
	}
}

void n8MenuSettingOption(const char *entryText, const char *valueText)
{
	n8Init();
	n8ui_setting(entryText, valueText);
	n8ui_hint("Gr\xfcn OK", "Rot Zur\xfc" "ck");
}
