"""產生「星軌」的 app 圖示：三筆 SLIDE 箭頭拼成的星，每筆由亮到暗。

在 flutter_app/ 執行：python tool/icon/build_icon.py（需要 Pillow）
"""

import json
import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
RES = ROOT / 'android/app/src/main/res'
IOS = ROOT / 'ios/Runner/Assets.xcassets/AppIcon.appiconset'

BG = (20, 19, 42)
COLORS = [(239, 255, 252), (77, 240, 228), (90, 168, 255), (166, 121, 245), (224, 96, 159)]
HALF, THICK, PITCH, OUTLINE = 66, 60, 102, 16
# 圖案外接圓半徑佔圖示寬度的比例。圓形圖示的半徑是 0.5，留一點邊
RADIUS = 0.42


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def palette(t):
    t = min(0.9999, t) * (len(COLORS) - 1)
    return mix(COLORS[int(t)], COLORS[int(t) + 1], t - int(t))


def chevrons():
    """(頂點, 顏色)，依繪製順序：暗的先畫，亮的蓋在上面。"""
    tips = [
        (450 * math.cos(math.radians(-100 + 72 * k)), 450 * math.sin(math.radians(-100 + 72 * k)))
        for k in range(5)
    ]
    order = (3, 0, 2, 4)
    out = []
    for j in range(3):
        (px, py), (qx, qy) = tips[order[j]], tips[order[j + 1]]
        length = math.hypot(qx - px, qy - py)
        ux, uy = (qx - px) / length, (qy - py) / length
        # 尾端提早收，讓出下一筆亮的開頭
        end = 36 if j == 2 else 150
        n = round((length - 36 - end) / PITCH)
        for i in range(n + 1):
            t = i / n
            d = 36 + (length - 36 - end) * t
            light = 1 if t < 0.45 else 1 - 0.6 * (t - 0.45) / 0.55
            k, h = HALF * 0.62 / 2, THICK / 2
            shape = [(k + h, 0), (h - k, HALF), (-k - h, HALF), (k - h, 0), (-k - h, -HALF), (h - k, -HALF)]
            points = [(px + ux * (d + u) - uy * v, py + uy * (d + u) + ux * v) for u, v in shape]
            out.append((t, points, tuple(round(c) for c in mix(BG, palette(t), light))))
    out.sort(key=lambda c: -c[0])
    return [(points, color) for _, points, color in out]


def bounding_circle(points):
    x, y = 0.0, 0.0
    step = 0.5
    for _ in range(4000):  # 一直往最遠的點靠近，步伐漸小
        far = max(points, key=lambda p: math.hypot(p[0] - x, p[1] - y))
        x, y = x + (far[0] - x) * step, y + (far[1] - y) * step
        step *= 0.997
    return x, y, max(math.hypot(px - x, py - y) for px, py in points)


def render(size, visible=1.0):
    """visible：圖示可見範圍佔畫布的比例。Android 自適應圖示的前景是 72/108。"""
    big = max(size * 4, 2048)
    image = Image.new('RGB', (big, big), BG)
    draw = ImageDraw.Draw(image)
    shapes = chevrons()
    cx, cy, r = bounding_circle([p for points, _ in shapes for p in points])
    scale = big * visible * RADIUS / r
    w = OUTLINE / 2 * scale
    for points, color in shapes:
        q = [((x - cx) * scale + big / 2, (y - cy) * scale + big / 2) for x, y in points]
        draw.line([*q, q[0]], fill=BG, width=round(w * 2))
        for x, y in q:
            draw.ellipse((x - w, y - w, x + w, y + w), fill=BG)
        draw.polygon(q, fill=color)
    return image.resize((size, size), Image.LANCZOS)


def rounded(image, radius):
    size = image.width
    mask = Image.new('L', (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size * 4 - 1, size * 4 - 1), radius * size * 4, fill=255)
    image.putalpha(mask.resize((size, size), Image.LANCZOS))
    return image


def main():
    for name, density in {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}.items():
        folder = RES / f'mipmap-{name}'
        rounded(render(round(48 * density)), 0.22).save(folder / 'ic_launcher.png', optimize=True)
        render(round(108 * density), 72 / 108).save(folder / 'ic_launcher_foreground.png', optimize=True)
    for entry in json.loads((IOS / 'Contents.json').read_text('utf8'))['images']:
        size = round(float(entry['size'].split('x')[0]) * float(entry['scale'][:-1]))
        render(size).save(IOS / entry['filename'], optimize=True)


if __name__ == '__main__':
    main()
