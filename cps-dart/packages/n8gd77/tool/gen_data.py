#!/usr/bin/env python3
"""Erzeugt lib/src/data.g.dart aus den Binärdateien des Rust-Kerns (Schlüsseltabellen, SGL-Header)."""
import base64, pathlib
root = pathlib.Path(__file__).resolve().parents[4] / 'cps/crates/n8gd77-core/src/data'
out = ['// GENERIERT von tool/gen_data.py – nicht von Hand ändern.', "import 'dart:convert';", "import 'dart:typed_data';", '']
def emit(name, path):
    b = base64.b64encode(path.read_bytes()).decode()
    chunks = [b[i:i+100] for i in range(0, len(b), 100)]
    out.append(f'final Uint8List {name} = base64Decode(')
    out.extend(f"    '{c}'" for c in chunks)
    out.append(');')
    out.append('')
emit('sglTable', root / 'sgl_table.bin')
for f in sorted(root.glob('header*.bin')):
    emit('sgl' + f.stem.split('_')[0].capitalize(), f)
for f in sorted((root / 'tyt').glob('*.bin')):
    emit('tytKey' + f.stem.capitalize(), f)
(pathlib.Path(__file__).resolve().parents[1] / 'lib/src/data.g.dart').write_text('\n'.join(out))

# Mitgelieferte Listen (Bandplan, Frequenzlisten, Talkgroups) aus dem Rust-Store,
# exportiert mit `cargo test -p n8gd77-store --test golden -- --ignored`
seed = pathlib.Path(__file__).resolve().parent / 'seed'
s = ['// GENERIERT von tool/gen_data.py – nicht von Hand ändern.', "import 'dart:convert';", '']
for name, f in [('seedJson', 'seed.json'), ('talkgroupsFreeRadioIdJson', 'talkgroups-freeradioid.json')]:
    b = base64.b64encode((seed / f).read_bytes()).decode()
    s.append(f'final String {name} = utf8.decode(base64Decode(')
    s.extend(f"    '{b[i:i+100]}'" for i in range(0, len(b), 100))
    s.append('));')
    s.append('')
(pathlib.Path(__file__).resolve().parents[1] / 'lib/src/seed.g.dart').write_text('\n'.join(s))
