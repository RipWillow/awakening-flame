#!/usr/bin/env python3
"""Copy a .glb while downscaling/compressing its embedded textures to WebP. Source glb is never modified.
usage: shrink_glb.py in.glb out.glb [max_px=1024] [skin_px=2048]; normal/orm maps get max_px/2 (min 256)"""
import json, struct, sys, io
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
mx = int(sys.argv[3]) if len(sys.argv) > 3 else 1024
mxf = int(sys.argv[4]) if len(sys.argv) > 4 else 2048
d = open(src, "rb").read()
jl, _ = struct.unpack("<II", d[12:20])
j = json.loads(d[20:20+jl])
bl = struct.unpack("<I", d[20+jl:24+jl])[0]
binc = d[28+jl:28+jl+bl]
bvs = j["bufferViews"]
img_bv = {im["bufferView"]: im for im in j.get("images", [])}
out = bytearray()
newoff = {}
for i, bv in enumerate(bvs):
    while len(out) % 4:
        out.append(0)
    raw = binc[bv.get("byteOffset", 0): bv.get("byteOffset", 0) + bv["byteLength"]]
    if i in img_bv:
        im = Image.open(io.BytesIO(raw))
        w, h = im.size
        name = img_bv[i].get("name", "")
        nl = name.lower()
        is_nrm = any(k in nl for k in ("_nrm", "_nor", "normal", "_orm"))
        if name.startswith("skin_"):
            lim = mxf
        elif is_nrm:
            lim = max(256, mx // 2)
        else:
            lim = mx
        mime = img_bv[i].get("mimeType", "")
        if max(w, h) > lim or mime != "image/webp" or len(raw) > 220_000:
            if max(w, h) > lim:
                s = lim / max(w, h)
                im = im.resize((max(1, round(w * s)), max(1, round(h * s))), Image.LANCZOS)
            b = io.BytesIO()
            im.save(b, "WEBP", quality=80 if is_nrm else 84, method=6)
            raw = b.getvalue()
            img_bv[i]["mimeType"] = "image/webp"
        print("  ", name, (w, h), "->", im.size, img_bv[i].get("mimeType"), len(raw))
    newoff[i] = (len(out), len(raw))
    out += raw
for i, bv in enumerate(bvs):
    bv["byteOffset"], bv["byteLength"] = newoff[i]
while len(out) % 4:
    out.append(0)
j["buffers"][0]["byteLength"] = len(out)
jb = json.dumps(j, separators=(",", ":")).encode()
while len(jb) % 4:
    jb += b" "
total = 12 + 8 + len(jb) + 8 + len(out)
open(dst, "wb").write(
    struct.pack("<4sII", b"glTF", 2, total)
    + struct.pack("<II", len(jb), 0x4E4F534A)
    + jb
    + struct.pack("<II", len(out), 0x004E4942)
    + bytes(out)
)
print(src, "->", dst, len(d), "->", total)
