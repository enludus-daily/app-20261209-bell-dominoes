"""鐘の塔ドミノのアイコン：夕方の空のアーチ窓に真鍮の鐘、手前に倒れかけた象牙のドミノ。"""
from PIL import Image, ImageDraw, ImageFilter
import math, sys
S = 1024
img = Image.new("RGB", (S, S))
d = ImageDraw.Draw(img)
top, mid, low = (0x2F, 0x3B, 0x63), (0x8C, 0x5A, 0x6E), (0xE5, 0x9A, 0x5C)
for y in range(S):
    t = y / S
    c = [int(top[i] + (mid[i] - top[i]) * t / 0.55) if t < 0.55 else int(mid[i] + (low[i] - mid[i]) * (t - 0.55) / 0.45) for i in range(3)]
    d.line([(0, y), (S, y)], fill=tuple(c))
# 石の枠（アーチ）
stone, shade = (0xC4, 0xA9, 0x7E), (0x9A, 0x81, 0x60)
mask = Image.new("L", (S, S), 0)
m = ImageDraw.Draw(mask)
m.rectangle([200, 380, 824, 1024], fill=255)
m.ellipse([200, 68, 824, 692], fill=255)
frame = Image.new("RGB", (S, S), stone)
fd = ImageDraw.Draw(frame)
for row in range(0, S, 96):
    fd.line([(0, row), (S, row)], fill=shade, width=6)
    off = 0 if (row // 96) % 2 == 0 else 96
    for x in range(off, S, 192):
        fd.line([(x, row), (x, row + 96)], fill=shade, width=6)
inv = Image.eval(mask, lambda v: 255 - v)
img.paste(frame, (0, 0), inv)
# 沈む日
d = ImageDraw.Draw(img)
d.ellipse([560, 560, 760, 760], fill=(0xFF, 0xD9, 0x9A))
# 鐘
bx, by, bw = 512, 300, 360
pts = []
for i in range(0, 101):
    t = i / 100
    x = bx - bw * 0.18 - (bw * 0.32) * (t ** 1.6)
    y = by + 330 * t
    pts.append((x, y))
right = [(2 * bx - x, y) for (x, y) in reversed(pts)]
d.polygon(pts + [(bx - bw * 0.55, by + 360), (bx + bw * 0.55, by + 360)] + right, fill=(0xD3, 0xA2, 0x4A))
d.rectangle([bx - bw * 0.55, by + 330, bx + bw * 0.55, by + 365], fill=(0x8A, 0x5F, 0x1E))
d.ellipse([bx - 40, by + 345, bx + 40, by + 425], fill=(0x8A, 0x5F, 0x1E))
d.ellipse([bx - 120, by + 40, bx - 60, by + 200], fill=(0xF4, 0xD9, 0x8C))
d.line([(bx, 60), (bx, by)], fill=(0xA7, 0x7A, 0x4F), width=14)
# 床と倒れかけたドミノ
d.rectangle([0, 900, S, S], fill=(0x5C, 0x4A, 0x38))
def domino(cx, base, ang, color=(0xF5, 0xED, 0xDC)):
    w, h = 90, 260
    a = math.radians(ang)
    px, py = cx + w / 2, base
    corners = [(-w, 0), (0, 0), (0, -h), (-w, -h)]
    poly = [(px + x * math.cos(a) - y * math.sin(a), py + x * math.sin(a) + y * math.cos(a)) for x, y in corners]
    d.polygon(poly, fill=color, outline=(0xD9, 0xCC, 0xB0))
    for fy in (0.22, 0.38, 0.7):
        x, y = -w / 2, -h * fy
        cxp, cyp = px + x * math.cos(a) - y * math.sin(a), py + x * math.sin(a) + y * math.cos(a)
        d.ellipse([cxp - 12, cyp - 12, cxp + 12, cyp + 12], fill=(0x2B, 0x23, 0x1D))
domino(250, 900, 0)
domino(400, 900, 0)
domino(560, 900, 28)
img.save(sys.argv[1] if len(sys.argv) > 1 else "App/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png")
