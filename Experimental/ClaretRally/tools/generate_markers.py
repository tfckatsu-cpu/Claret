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

# Tier profiles use one alpha-mask body per leg. The existing normalized
# diagonal band is widened to four texels for the dual/triple rail profile.
# Pure axes use equivalent transverse textures and clipped UV ranges.
def rail_alpha(distance, tier, smooth):
    centers = (-.52,.52) if tier == 2 else (-.66,0,.66)
    half = .27 if tier == 2 else .20
    d=min(abs(distance-c) for c in centers)
    return round(255*max(0,min(1,(half+smooth/2-d)/smooth)))
tier_names=[]
for tier in (2,3):
    diagonal=Image.new('RGBA',(line_size,line_size),(255,255,255,0))
    for y in range(line_size):
        for x in range(max(0,y-4),min(line_size,y+5)):
            diagonal.putpixel((x,y),(255,255,255,rail_alpha((x-y)/4,tier,.20)))
    name=f'line-tier{tier}-diagonal';diagonal.save(out/(name+'.png'),optimize=True);tier_names.append(name)
    horizontal=Image.new('RGBA',(16,64),(255,255,255,0))
    for y in range(64):
        alpha=rail_alpha((y+.5)/32-1,tier,.045)
        for x in range(16):horizontal.putpixel((x,y),(255,255,255,alpha))
    name=f'line-tier{tier}-horizontal';horizontal.save(out/(name+'.png'),optimize=True);tier_names.append(name)
    name=f'line-tier{tier}-vertical';horizontal.transpose(Image.Transpose.TRANSPOSE).save(out/(name+'.png'),optimize=True);tier_names.append(name)

# Optional binary SetColorMask fallback: bake exactly Core .46/.49 role RGB
# into the same existing masks, preserving every alpha sample. These assets
# are never selected on clients whose native tint binder works.
from PIL import ImageChops
role_colors = {'muted': (146,147,148), 'accent': (229,161,176), 'shadow': (8,12,10), 'air': (100,181,246), 'naval': (77,182,172),
               'attack': (255,103,109), 'aggressive': (255,155,99), 'patrol': (199,146,234)}
role_masks = {'muted': ['origin','step','terminal','line-diagonal','line-solid'],
              'accent': ['origin','step','terminal','line-diagonal','line-solid'],
              'shadow': ['line-diagonal','line-solid'],
              'air': ['origin','step','terminal','line-diagonal','line-solid'],
              'naval': ['origin','step','terminal','line-diagonal','line-solid'],
              'attack': ['step','terminal','line-diagonal','line-solid'],
              'aggressive': ['step','terminal','line-diagonal','line-solid'],
              'patrol': ['step','terminal','line-diagonal','line-solid']}
for role, names in role_masks.items():
    if role!='shadow': names=names+tier_names
    dest=out / 'fallback' / role
    dest.mkdir(parents=True, exist_ok=True)
    for name in names:
        source=Image.open(out / (name+'.png')).convert('RGBA')
        rgb=ImageChops.multiply(source.convert('RGB'), Image.new('RGB',source.size,role_colors[role]))
        rgb.putalpha(source.getchannel('A'))
        rgb.save(dest / (name+'.png'),optimize=True)
