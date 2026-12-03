/*
 * SPDX-FileCopyrightText: Copyright 2020-2026 OpenRTX Contributors
 * 
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#include <stdint.h>
#include <string.h>
#include "ui/ui_strings.h"
#include "ui/EnglishStrings.h"
#include "ui/SpanishStrings.h"
#include "ui/GermanStrings.h"

const stringsTable_t languages[NUM_LANGUAGES] = {germanStrings,englishStrings,spanishStrings};
const stringsTable_t* currentLanguage = &languages[0];

int GetEnglishStringTableOffset(const char* text)
{
    if ((text == NULL) || (*text == '\0'))
        return -1;

    uint8_t stringCount = sizeof(stringsTable_t) / sizeof(char *);

    for (uint8_t i = 0; i < stringCount; ++i)
    {
        const char* strPtr = ((const char **)&englishStrings)[i];
        const char* trPtr  = ((const char **)currentLanguage)[i];

        // N8: Menues zeigen uebersetzte Texte, Sprachansagen sollen sie trotzdem finden
        if ((strcmp(text, strPtr) == 0) || (strcmp(text, trPtr) == 0))
        {
            return i;
        }
    }

    return -1;
}

// N8: englischen Bedientext in die aktuelle Sprache uebersetzen, sonst unveraendert zurueckgeben
const char *ui_tr(const char *text)
{
    if ((text == NULL) || (*text == '\0'))
        return text;

    uint8_t stringCount = sizeof(stringsTable_t) / sizeof(char *);

    for (uint8_t i = 0; i < stringCount; ++i)
    {
        if (strcmp(text, ((const char **)&englishStrings)[i]) == 0)
            return ((const char **)currentLanguage)[i];
    }

    return text;
}
