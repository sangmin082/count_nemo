#!/usr/bin/env python3
"""앱 아이콘(1024×1024)을 그린다: 숫자가 적힌 3×3 판과, 두 칸을 묶은 주홍 네모."""
import pathlib
from PIL import Image, ImageDraw, ImageFont

S = 4  # 슈퍼샘플링
N = 1024 * S
PAPER = (244, 241, 230)
BOARD = (253, 252, 248)
INK = (27, 30, 38)
ACCENT = (198, 67, 43)

img = Image.new("RGB", (N, N), PAPER)
d = ImageDraw.Draw(img)

margin = 150 * S
cell = (N - 2 * margin) / 3
d.rectangle([margin, margin, N - margin, N - margin], fill=BOARD)

font = None
for path in ["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
             "/System/Library/Fonts/Supplemental/Arial Bold.ttf"]:
    if pathlib.Path(path).exists():
        font = ImageFont.truetype(path, int(cell * 0.52))
        break

# 가운데 줄의 3 + 4 = 7이 타깃
numbers = [[2, 0, 5],
           [3, 4, 0],
           [0, 1, 6]]
for row in range(3):
    for col in range(3):
        if numbers[row][col]:
            x, y = margin + (col + 0.5) * cell, margin + (row + 0.5) * cell
            d.text((x, y), str(numbers[row][col]), fill=INK, font=font, anchor="mm")

for i in range(1, 3):
    p = margin + i * cell
    d.line([(p, margin), (p, N - margin)], fill=(150, 150, 150), width=4 * S)
    d.line([(margin, p), (N - margin, p)], fill=(150, 150, 150), width=4 * S)
d.rectangle([margin, margin, N - margin, N - margin], outline=INK, width=10 * S)

pad = 4 * S
d.rounded_rectangle([margin - pad, margin + cell - pad, margin + 2 * cell + pad, margin + 2 * cell + pad],
                    radius=14 * S, outline=ACCENT, width=30 * S)

out = pathlib.Path(__file__).resolve().parent.parent / "CountNemo/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
img.resize((1024, 1024), Image.LANCZOS).save(out)
print(out)
