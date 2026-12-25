"""Generate original monochrome Claret Rally point masks (development only).

Runtime tints masks with the Core theme. No external artwork or font assets.
Usage: python tools/generate_markers.py [output directory]
Requires Pillow; generated 64×64 RGBA PNGs are checked in.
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
