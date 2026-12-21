#!/usr/bin/env python3
"""Ambil satu file dari export templates Godot (.tpz ~1,3 GB) tanpa mengunduh semuanya (HTTP Range).

  python3 tools/godot_tpl_get.py 4.7-stable templates/ios.zip ~/Library/.../4.7.stable/ios.zip
"""
import os, ssl, struct, sys, urllib.request, zlib

ver, want, dest = sys.argv[1], sys.argv[2], os.path.expanduser(sys.argv[3])
URL = f"https://github.com/godotengine/godot/releases/download/{ver}/Godot_v{ver}_export_templates.tpz"
ca = os.path.expanduser("~/.ccr/ca-bundle.crt")
ctx = ssl.create_default_context(cafile=ca) if os.path.exists(ca) else None


def get(a, b):
    for i in range(5):
        try:
            r = urllib.request.Request(URL, headers={"Range": f"bytes={a}-{b}"})
            return urllib.request.urlopen(r, context=ctx, timeout=900).read()
        except Exception as e:
            print("ulang:", e)
    raise SystemExit("gagal mengunduh " + URL)


head = urllib.request.urlopen(urllib.request.Request(URL, method="HEAD"), context=ctx, timeout=120)
size = int(head.headers["Content-Length"])
tail = get(size - 70000, size - 1)
i = tail.rfind(b"PK\x05\x06")
cd_size, cd_off = struct.unpack("<II", tail[i + 12:i + 20])
cd = get(cd_off, cd_off + cd_size - 1)
p = 0
while p < len(cd) and cd[p:p + 4] == b"PK\x01\x02":
    comp = struct.unpack("<H", cd[p + 10:p + 12])[0]
    csize, usize = struct.unpack("<II", cd[p + 20:p + 28])
    nl, el, cl = struct.unpack("<HHH", cd[p + 28:p + 34])
    off = struct.unpack("<I", cd[p + 42:p + 46])[0]
    name = cd[p + 46:p + 46 + nl].decode()
    p += 46 + nl + el + cl
    if name != want:
        continue
    h = get(off, off + 29)
    n2, e2 = struct.unpack("<HH", h[26:30])
    data = get(off + 30 + n2 + e2, off + 30 + n2 + e2 + csize - 1)
    if comp == 8:
        data = zlib.decompressobj(-15).decompress(data)
    assert len(data) == usize, (len(data), usize)
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    open(dest, "wb").write(data)
    print(f"{want}: {usize} byte -> {dest}")
    break
else:
    raise SystemExit(f"{want} tidak ada di {URL}")
