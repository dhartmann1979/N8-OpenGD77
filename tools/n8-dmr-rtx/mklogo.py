from PIL import Image, ImageDraw, ImageFont
W,H=96,38
img=Image.new('1',(W,H),0); d=ImageDraw.Draw(img)
# Mondsichel (N8 = Nacht)
cx,cy,r=18,19,16
d.ellipse((cx-r,cy-r,cx+r,cy+r),fill=1)
d.ellipse((cx-r+9,cy-r-4,cx+r+9,cy+r-4),fill=0)
# kleine Sterne
for (x,y) in [(30,6),(34,13),(27,30)]:
    d.point((x,y),1); d.point((x-1,y),1); d.point((x+1,y),1); d.point((x,y-1),1); d.point((x,y+1),1)
f=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',40)
bb=d.textbbox((0,0),"N8",font=f)
d.text((39-bb[0], (H-(bb[3]-bb[1]))//2-bb[1]),"N8",font=f,fill=1)


# als C-Array, zeilenweise, MSB links
rows=[]
for y in range(H):
    bs=[]
    for xb in range(0,W,8):
        v=0
        for b in range(8):
            if img.getpixel((xb+b,y)): v|=0x80>>b
        bs.append(v)
    rows.append(bs)
out=["/*"," * N8-DMR-RTX – Startlogo (Mondsichel + N8), 1 Bit je Pixel, MSB links"," * Erzeugt mit tools/n8-dmr-rtx/mklogo.py"," *"," * SPDX-FileCopyrightText: Copyright 2026 N8schicht"," * SPDX-License-Identifier: GPL-3.0-or-later"," */","","#ifndef N8_LOGO_INCLUDED","#define N8_LOGO_INCLUDED","","#include <stdint.h>","",f"#define N8_LOGO_W {W}",f"#define N8_LOGO_H {H}","","static const uint8_t n8_logo[N8_LOGO_H][N8_LOGO_W / 8] = {"]
for r in rows: out.append("    {"+", ".join("0x%02X"%v for v in r)+"},")
out+=["};","","#endif /* N8_LOGO_INCLUDED */",""]
open(__import__('sys').argv[1] if len(__import__('sys').argv)>1 else 'logo.h','w').write("\n".join(out))
