/*
 * OpenN8: the N8-GD-88 look on OpenGD77's screens (source/user_interface/n8Screens.c, source/n8ui).
 * Copyright (C) 2026 Die N8schicht. Licence as OpenGD77 (LICENCE.txt).
 */
#ifndef _OPENN8_N8SCREENS_H_
#define _OPENN8_N8SCREENS_H_

#include <stdbool.h>

void n8RenderHeader(bool isVFODualWatchScanning, bool isVFOSweepScanning);
void n8RedrawHeader(bool isVFODualWatchScanning, bool isVFOSweepScanning);
void n8RenderChannelHome(int number, const char *name, const char *place, int txTimeSecs);
void n8RenderVFOHome(int txTimeSecs, int vfoNumber);
void n8RenderCall(void);

void n8MenuTitle(const char *title);
void n8MenuSetNumbered(bool numbered);
int n8MenuOffset(int maxMenuItems, int loopOffset);
void n8MenuEntry(int loopOffset, int item, const char *entryText);
void n8MenuSettingOption(const char *entryText, const char *valueText);

#endif
