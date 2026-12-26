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
dark = (8, 12, 10, 238)
ink = (255, 255, 255, 255)

def mask(kind):
    # Original angular instrument glyphs. Neutral pixels deliberately
    # preserve the Claret domain/command tint on both runtime paths.
    from math import cos,sin,pi
    im=Image.new('RGBA',(192,192))
    d=ImageDraw.Draw(im)
    center=96
    def octagon(radius):
        return [(center+cos((i+.5)*pi/4)*radius,center+sin((i+.5)*pi/4)*radius) for i in range(8)]
    def shape(radius,fill):
        d.polygon(octagon(radius),fill=fill)
    def diamond(radius,fill):
        d.polygon([(96,96-radius),(96+radius,96),(96,96+radius),(96-radius,96)],fill=fill)
    shape(91,(255,255,255,27))
    shape(84,dark)
    if kind=='origin':
        shape(72,(198,198,198,205));shape(51,dark)
        diamond(20,(255,255,255,200))
    elif kind=='step':
        # Beveled, open-centered waypoint, less visual weight than the end.
        shape(74,(160,160,160,245));shape(63,(255,255,255,239));shape(48,dark)
        diamond(28,(255,255,255,230));diamond(12,dark)
    else:
        # Split outer docking brackets + nested bright directional diamond.
        # These are original geometric masks, not extracted FAF artwork.
        shape(73,(125,125,125,238));shape(66,(245,245,245,255));shape(49,dark)
        for i in range(4):
            angle=i*pi/2
            def pt(r,t): return (96+cos(angle)*r-sin(angle)*t,96+sin(angle)*r+cos(angle)*t)
            d.polygon([pt(58,-26),pt(78,-26),pt(90,-12),pt(90,12),pt(78,26),pt(58,26),
                       pt(58,16),pt(74,16),pt(80,8),pt(80,-8),pt(74,-16),pt(58,-16)],fill=dark)
            d.polygon([pt(63,-21),pt(77,-21),pt(86,-9),pt(86,9),pt(77,21),pt(63,21),
                       pt(63,12),pt(76,12),pt(79,6),pt(79,-6),pt(76,-12),pt(63,-12)],fill=ink)
        diamond(35,(255,255,255,255));diamond(19,dark);diamond(8,ink)
    return im.resize((64,64),Image.Resampling.LANCZOS)

for kind in ('origin','step','terminal'):
    mask(kind).save(out/(kind+'.png'),optimize=True)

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
def profile(distance,tier):
    # Translucent ribbon with feathered perimeter, softly luminous rails.
    # No extra bitmap for an inner stripe or outline.
    import math
    x=abs(distance)
    envelope=max(0,min(1,(1-x)/.27))
    envelope=envelope*envelope*(3-2*envelope)
    centers=({1:(0,),2:(-.45,.45),3:(-.65,0,.65)})[tier]
    sigma=({1:.43,2:.19,3:.14})[tier]
    rail=max(math.exp(-((distance-c)/sigma)**2) for c in centers)
    body=.57 if tier==1 else .36
    return round(255*envelope*(body+(1-body)*rail)), round(255*(.86+.14*rail))

tier_names=[]
for tier in (1,2,3):
    diagonal=Image.new('RGBA',(line_size,line_size),(255,255,255,0))
    for y in range(line_size):
        for x in range(max(0,y-4),min(line_size,y+5)):
            alpha,v=profile((x-y)/4,tier)
            diagonal.putpixel((x,y),(v,v,v,alpha))
    name=f'line-tier{tier}-diagonal';diagonal.save(out/(name+'.png'),optimize=True);tier_names.append(name)
    horizontal=Image.new('RGBA',(16,64),(255,255,255,0))
    for y in range(64):
        alpha,v=profile((y+.5)/32-1,tier)
        for x in range(16):horizontal.putpixel((x,y),(v,v,v,alpha))
    name=f'line-tier{tier}-horizontal';horizontal.save(out/(name+'.png'),optimize=True);tier_names.append(name)
    name=f'line-tier{tier}-vertical';horizontal.transpose(Image.Transpose.TRANSPOSE).save(out/(name+'.png'),optimize=True);tier_names.append(name)

# One neutral soft-flow atlas. 17 orientations incl. horizontal/vertical,
# four aspect ratios. Each tile is a smooth rotated ellipse in its tight
# AABB and has a transparent 2px gutter to prevent neighboring samples.
# Runtime chooses the nearest orientation/aspect and clips its signed UV.
# Alpha has no rectangular cutoff on either axis. One texture for all
# pulses; camera movement never entails a new texture or larger pool.
from math import cos,sin,sqrt,pi
atlas=Image.new('RGBA',(2048,256),(255,255,255,0))
for row,aspect in enumerate((1,2,4,8)):
    for col in range(17):
        angle=col*pi/32
        ca,sa=cos(angle),sin(angle)
        ex=sqrt((aspect*ca)**2+sa**2)
        ey=sqrt((aspect*sa)**2+ca**2)
        for y in range(2,62):
            for x in range(2,62):
                u=(x+.5-32)/30*ex;v=(y+.5-32)/30*ey
                a=(u*ca+v*sa)/aspect;b=-u*sa+v*ca
                r2=a*a+b*b
                alpha=round(255*max(0,1-r2)**2.4)
                atlas.putpixel((col*64+x,row*64+y),(255,255,255,alpha))
atlas.save(out/'line-glow.png',optimize=True)

# Optional binary SetColorMask fallback: bake exactly Core .46/.49 role RGB
# into the same existing masks, preserving every alpha sample. These assets
# are never selected on clients whose native tint binder works.
from PIL import ImageChops
role_colors = {'muted': (146,147,148), 'accent': (229,161,176), 'shadow': (8,12,10), 'air': (100,181,246), 'naval': (77,182,172),
               'attack': (255,16,16), 'aggressive': (223,24,24), 'patrol': (199,146,234)}
role_masks = {'muted': ['origin','step','terminal','line-diagonal','line-solid'],
              'accent': ['origin','step','terminal','line-diagonal','line-solid'],
              'shadow': ['line-diagonal','line-solid'],
              'air': ['origin','step','terminal','line-diagonal','line-solid'],
              'naval': ['origin','step','terminal','line-diagonal','line-solid'],
              'attack': ['step','terminal','line-diagonal','line-solid'],
              'aggressive': ['step','terminal','line-diagonal','line-solid'],
              'patrol': ['step','terminal','line-diagonal','line-solid']}
for role, names in role_masks.items():
    if role=='shadow': names=names+[n for n in tier_names if 'tier1-' in n]
    else: names=names+tier_names
    dest=out / 'fallback' / role
    dest.mkdir(parents=True, exist_ok=True)
    for name in names:
        source=Image.open(out / (name+'.png')).convert('RGBA')
        rgb=ImageChops.multiply(source.convert('RGB'), Image.new('RGB',source.size,role_colors[role]))
        rgb.putalpha(source.getchannel('A'))
        rgb.save(dest / (name+'.png'),optimize=True)
