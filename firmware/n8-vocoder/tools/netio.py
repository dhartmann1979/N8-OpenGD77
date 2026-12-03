import re, numpy as np
import os
SRC = os.environ.get('N8V_PITCH_NET_SRC', 'enc_pitch_net.cc')  # upstream src/enc_pitch_net.cc
def load():
    t=open(SRC).read()
    out={}
    for m in re.finditer(r'const (float|int8_t) (\w+)\[[^\]]*\]\s*=\s*\{(.*?)\};',t,re.S):
        typ,name,body=m.groups()
        vals=[v.strip() for v in body.replace('\n',' ').split(',') if v.strip()]
        if typ=='float': arr=np.array([float.fromhex(v.rstrip('f')) if 'p' in v else float(v.rstrip('f')) for v in vals],np.float64)
        else: arr=np.array([int(v) for v in vals],np.int64)
        out[name]=(typ,arr)
    return out
def fmt(v,typ):
    if typ=='float': return float(np.float32(v)).hex()+'f'
    return str(int(v))
def save(path,d,extra=''):
    with open(path,'w') as f:
        f.write('#include <cstdint>\n#include "enc_tables.h"\nnamespace halfrate::tables {\n')
        for name,(typ,arr) in d.items():
            f.write(f'extern const {typ} {name}[{len(arr)}] = {{\n'+','.join(fmt(v,typ) for v in arr)+'};\n')
        f.write(extra+'}\n')
