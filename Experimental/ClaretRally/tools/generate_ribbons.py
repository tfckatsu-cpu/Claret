"""Generate original neutral filled-ribbon profiles. Development only, Pillow.
Stock texture RGB/alpha data is not embedded; the dimensions and art profile
are original. Existing minimalist masks are never opened for writing.
"""
from pathlib import Path
from math import exp
from PIL import Image,ImageChops
import sys
out=Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parents[1]/'ClaretRally'/'textures'
out.mkdir(parents=True,exist_ok=True)
roles={'accent':(229,161,176),'air':(100,181,246),'naval':(77,182,172),
       'attack':(255,16,16),'aggressive':(223,24,24),'patrol':(199,146,234),
       'muted':(146,147,148),'shadow':(8,12,10)}
def smooth(t):
    t=max(0,min(1,t));return t*t*(3-2*t)
def profile(x,tier):
    # A continuous transparent color field. Narrow light side seams give
    # a fabric/energy ribbon profile; the interior must never split into
    # dark empty bands. Tier 2/3 are distinct natural light creases.
    a=abs(x)
    envelope=smooth((1-a)/.19)
    rim=exp(-((a-.72)/.115)**2)
    if tier==1:
        sheen=exp(-(x/.68)**2)
        alpha=.57+.045*sheen+.14*rim
        luminance=.94+.035*sheen+.025*rim
    else:
        centers=(-.43,.43) if tier==2 else (-.56,0,.56)
        sigma=.15 if tier==2 else .12
        ridge=max(exp(-((x-c)/sigma)**2) for c in centers)
        alpha=.45+.21*ridge+.10*rim
        luminance=.91+.065*ridge+.025*rim
    v=round(luminance*255)
    return (v,v,v,round(255*envelope*alpha))
for tier in (1,2,3):
    prefix=f'line-ribbon-tier{tier}-'
    h=Image.new('RGBA',(16,96),(255,255,255,0))
    for y in range(96):
        color=profile((y+.5)/48-1,tier)
        for x in range(16): h.putpixel((x,y),color)
    diag=Image.new('RGBA',(1024,1024),(255,255,255,0))
    for y in range(1024):
        for x in range(max(0,y-6),min(1024,y+7)):
            diag.putpixel((x,y),profile((x-y)/6,tier))
    for axis,mask in [('horizontal',h),('vertical',h.transpose(Image.Transpose.TRANSPOSE)),('diagonal',diag)]:
        name=prefix+axis+'.png'
        mask.save(out/name,optimize=True)
        for role,rgb in roles.items():
            if role=='shadow' and tier!=1: continue
            dst=out/'fallback'/role
            dst.mkdir(parents=True,exist_ok=True)
            baked=ImageChops.multiply(mask.convert('RGB'),Image.new('RGB',mask.size,rgb))
            baked.putalpha(mask.getchannel('A'));baked.save(dst/name,optimize=True)
