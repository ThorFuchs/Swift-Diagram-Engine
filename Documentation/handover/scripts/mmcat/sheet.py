# Usage: python3 sheet.py out.png img1 img2 ... ; tiles images (scaled to max 700 wide) in 2 columns with labels
import sys
from PIL import Image, ImageDraw
out, files = sys.argv[1], sys.argv[2:]
W = 720
tiles = []
for f in files:
    im = Image.open(f).convert('RGB')
    s = min(1.0, (W - 20) / im.width, 700 / im.height)
    im = im.resize((max(1, int(im.width * s)), max(1, int(im.height * s))))
    t = Image.new('RGB', (W, im.height + 30), (200, 200, 200))
    t.paste(im, (10, 25))
    ImageDraw.Draw(t).text((10, 5), f.split('/')[-1], fill=(0, 0, 0))
    tiles.append(t)
cols = 2
rows = [tiles[i:i + cols] for i in range(0, len(tiles), cols)]
H = sum(max(t.height for t in r) for r in rows)
sheet = Image.new('RGB', (W * cols, H), (255, 255, 255))
y = 0
for r in rows:
    for i, t in enumerate(r):
        sheet.paste(t, (i * W, y))
    y += max(t.height for t in r)
sheet.save(out)
