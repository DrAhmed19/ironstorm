#!/usr/bin/env python3
"""يجمع صور المختبر (<حركة>_<لحظة>_<زاوية>.png) بلوحة وحدة لكل حركة: الصفوف لحظات، الأعمدة زوايا."""
import sys, os, re, collections
from PIL import Image, ImageDraw
src, out = sys.argv[1], sys.argv[2]
scale = float(sys.argv[3]) if len(sys.argv) > 3 else 0.4
os.makedirs(out, exist_ok=True)
groups = collections.defaultdict(dict)
for f in os.listdir(src):
    m = re.match(r"(.+)_(\d+)_(\d+)\.png$", f)
    if m:
        groups[m[1]][(int(m[2]), int(m[3]))] = os.path.join(src, f)
for name, items in sorted(groups.items()):
    rows = sorted({k[0] for k in items}); cols = sorted({k[1] for k in items})
    w0, h0 = Image.open(next(iter(items.values()))).size
    w, h = int(w0 * scale), int(h0 * scale)
    sheet = Image.new("RGB", (w * len(cols), h * len(rows) + 24), (20, 20, 20))
    d = ImageDraw.Draw(sheet)
    d.text((6, 5), name, fill=(255, 220, 90))
    for r, fi in enumerate(rows):
        for c, vi in enumerate(cols):
            if (fi, vi) in items:
                sheet.paste(Image.open(items[(fi, vi)]).convert("RGB").resize((w, h)), (c * w, 24 + r * h))
    sheet.save(os.path.join(out, name + ".png"))
    print(os.path.join(out, name + ".png"))
