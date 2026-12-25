"""Generate original monochrome Claret Rally point and stroke masks (development only).

Runtime tints masks with the Core theme. No external artwork or font assets.
Usage: python tools/generate_markers.py [output directory]
Requires Pillow; 64×64 points, 1024×1024 diagonal, and 16×16 solid PNGs are checked in.
"""
from pathlib import Path
from PIL import Image, ImageDraw
import sys

out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1] / 'ClaretRally' / 'textures'
out.mkdir(parents=True, exist_ok=True)
dark = (8, 12, 10, 255)
ink = (255, 255, 255, 255)

def mask(kind):
    im = Image.new('RGBA', (128, 128))
    d = ImageDraw.Draw(im)
    if kind == 'step':
        d.ellipse((9, 9, 118, 118), fill=dark)
        d.ellipse((27, 27, 100, 100), fill=ink)
    elif kind == 'origin':
        d.ellipse((5, 5, 122, 122), fill=dark)
        d.ellipse((17, 17, 110, 110), outline=ink, width=13)
    else:
        d.ellipse((3, 3, 124, 124), fill=dark)
        d.ellipse((12, 12, 115, 115), outline=ink, width=13)
        d.ellipse((41, 41, 86, 86), fill=ink)
    return im.resize((64,64), Image.Resampling.LANCZOS)

for kind in ('origin', 'step', 'terminal'):
    mask(kind).save(out / (kind + '.png'), optimize=True)

# Original one-texel-FWHM diagonal alpha stripe. Runtime stretches and maps
# signed UVs, not an engine rotation API. A solid tile handles exact axes.
line_size = 1024
line = Image.new('RGBA', (line_size, line_size), (255, 255, 255, 0))
for y in range(line_size):
    for x in range(max(0, y-1), min(line_size, y+2)):
        line.putpixel((x,y), (255,255,255,255 if x == y else 128))
line.save(out / 'line-diagonal.png', optimize=True)
Image.new('RGBA', (16,16), (255,255,255,255)).save(out / 'line-solid.png', optimize=True)

# Optional binary SetColorMask fallback: bake exactly Core .46/.49 role RGB
# into the same existing masks, preserving every alpha sample. These assets
# are never selected on clients whose native tint binder works.
from PIL import ImageChops
role_colors = {'muted': (146,147,148), 'accent': (229,161,176), 'shadow': (8,12,10)}
role_masks = {'muted': ['origin'], 'accent': ['step','terminal','line-diagonal','line-solid'],
              'shadow': ['line-diagonal','line-solid']}
for role, names in role_masks.items():
    dest=out / 'fallback' / role
    dest.mkdir(parents=True, exist_ok=True)
    for name in names:
        source=Image.open(out / (name+'.png')).convert('RGBA')
        rgb=ImageChops.multiply(source.convert('RGB'), Image.new('RGB',source.size,role_colors[role]))
        rgb.putalpha(source.getchannel('A'))
        rgb.save(dest / (name+'.png'),optimize=True)
