#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 The RadioFoundry Authors
# Copyright (c) 2026 Die N8schicht
"""Erzeugt cps-dart/packages/n8gd77/lib/src/rfcodec_data.g.dart aus N8-GD-88/RadioFoundry (MIT):
die Codec-Profile (Spenderdateien, Adressen, Hashes) und Codec-Karten fuer DM-1701 und RT3S/MD-UV380.
Nur Adressen, Laengen und Hashes - nie Codec-Bytes.

  python3 tools/gen_rfcodec.py <n8-gd-88-checkout>                 Daten schreiben
  python3 tools/gen_rfcodec.py <n8-gd-88-checkout> --vectors DIR   synthetische Testdateien fuer test/rfcodec_test.dart
"""
import json
import os
import random
import sys

BOARDS = ("dm1701", "mduv380")
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "cps-dart", "packages", "n8gd77", "lib", "src",
                   "rfcodec_data.g.dart")


def slim_map(m):
    def refs(rs, keys):
        return [{k: r[k] for k in keys if k in r} for r in rs]
    tw = (m["table_windows"] or [{}])[0]
    return {
        "profile": m["profile"],
        "code": {"run": m["code"]["run"], "len": m["code"]["len"], "sha256": m["code"].get("sha256"),
                 "align": m["code"].get("move_alignment", 4)},
        "self_refs": refs(m["self_refs"], ("kind", "off", "off2", "value")),
        "island_ptrs": refs(m["island_ptrs"], ("kind", "off", "off2", "target")),
        "table_refs": refs(m["table_refs"], ("kind", "off", "off2", "target")),
        "island_refs": refs(m["island_refs"], ("at", "target")),
        "branches": refs(m["branches"], ("at", "target")),
        "table_window": {k: tw[k] for k in ("min_start", "min_len", "run") if k in tw},
        "inside": [r["target"] for r in m["table_refs"] + m["island_ptrs"] + m["island_refs"]]
        + [r["at"] for r in m["island_refs"]] + [b["at"] for b in m["branches"]]
        + [x for i in m["islands"] for x in (i["start"], i["start"] + i["len"] - 1)],
    }


def slim_profile(sha, p, m):
    pl = p["placement"]
    return {
        "sha256": sha.split("@")[0], "name": p["name"], "version": p["version"], "board": p["board"],
        "file_radio": p.get("file_radio"), "key_sha256": p["key_sha256"], "size": p["size"],
        "segments": [list(s) for s in p["segments"]],
        "code": list(p["code"]), "tables": list(p["tables"]),
        "placement": pl, "placed": {k: list(v) for k, v in p["placed"].items()},
        "map": m["profile"],
    }


def collect(stockfw, codecmap, profiles=None):
    profiles = profiles if profiles is not None else stockfw.PROFILES
    out, maps = [], {}
    for sha, p in profiles.items():
        if p["board"] not in BOARDS or not p.get("placement"):
            continue
        if p.get("extra") or "extra" in p["placement"]:
            continue
        m = stockfw.code_map(p)
        if m is None:
            continue
        maps[m["profile"]] = slim_map(m)
        out.append(slim_profile(sha, p, m))
    return {"desc": {"addr": stockfw.DESC_ADDR, "len": stockfw.DESC_LEN, "magic": stockfw.DESC_MAGIC,
                     "version": stockfw.DESC_VERSION, "windows": stockfw.DESC_WINDOWS},
            "profiles": out, "maps": maps}


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    sys.path.insert(0, os.path.join(sys.argv[1], "tools", "rfoundry"))
    from rfoundry import stockfw, codecmap
    if len(sys.argv) >= 4 and sys.argv[2] == "--vectors":
        return vectors(stockfw, codecmap, sys.argv[3])
    data = collect(stockfw, codecmap)
    with open(OUT, "w") as f:
        f.write("// SPDX-License-Identifier: MIT\n// Copyright (c) 2026 The RadioFoundry Authors\n"
                "// Copyright (c) 2026 Die N8schicht\n"
                "// GENERIERT von tools/gen_rfcodec.py aus N8-GD-88 (RadioFoundry, MIT): nur Adressen und Hashes,"
                " keine Codec-Bytes.\n// ignore_for_file: type=lint\n\n"
                "const rfCodecJson = r'''")
        f.write(json.dumps(data, separators=(",", ":")))
        f.write("''';\n")
    print("%d Profile, %d Karten -> %s" % (len(data["profiles"]), len(data["maps"]), os.path.normpath(OUT)))
    return 0


def vectors(stockfw, codecmap, d):
    """Synthetische Spenderdateien (Zufallsinhalt mit dem Aufbau echter Profile) und das erwartete Ergebnis."""
    os.makedirs(d, exist_ok=True)
    rng = random.Random(1701)
    image = bytes(rng.getrandbits(8) for _ in range(0x1000))
    cases = [("dm1701", "d8a653307222e576ee416ab6d4704d14758fa71c1b0e826ffd840f26266cf11f"),
             ("dm1701", stockfw.profile_for_board("dm1701")),
             ("mduv380", stockfw.profile_for_board("mduv380"))]
    index = []
    for i, (board, psha) in enumerate(cases):
        key = bytes(rng.getrandbits(8) for _ in range(1024))
        stock, profs, _, _ = stockfw.build_synthetic_stock(key, rng, psha)
        sha = next(iter(profs))
        data = collect(stockfw, codecmap, profs)
        prof, segs = stockfw.extract(stock, key, profiles=profs, board=board)
        merged = stockfw.merge(image, prof, segs)
        for name, blob in (("stock%d.bin" % i, stock), ("key%d.bin" % i, key), ("merged%d.bin" % i, merged)):
            with open(os.path.join(d, name), "wb") as f:
                f.write(blob)
        index.append({"board": board, "sha": sha, "data": data})
    with open(os.path.join(d, "image.bin"), "wb") as f:
        f.write(image)
    with open(os.path.join(d, "index.json"), "w") as f:
        json.dump(index, f)
    print("%d Faelle -> %s" % (len(cases), d))
    return 0


if __name__ == "__main__":
    sys.exit(main())
