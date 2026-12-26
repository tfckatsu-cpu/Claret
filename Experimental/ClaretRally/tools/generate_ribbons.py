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
def profile(x,tier,scroll=False):
    # A continuous neutral color field: stock screenshots show a shallow
    # shoulder around 45% of the half-width, a filled center and a wide
    # feather. The analytic shape is original, tuned against projected
    # pixel response rather than copying the discrete installed DDS.
    a=abs(x)
    envelope=smooth((.99-a)/.47)
    rim=.070*exp(-((a-.45)/.16)**2)
    if tier==1:
        interior=.681
    else:
        centers=(-.43,.43) if tier==2 else (-.56,0,.56)
        sigma=.15 if tier==2 else .12
        ridge=max(exp(-((x-c)/sigma)**2) for c in centers)
        interior=.57+.12*ridge
    if scroll:
        # A quieter filled center for the stock-style moving veil (Patrol
        # and AggressiveMove). Retain side seams and tier creases rather
        # than leaving a dark empty gap between visible highlights.
        blend=smooth((a-.30)/.20)
        interior=interior*(.76+.24*blend)
    return (255,255,255,round(255*envelope*(interior+rim)))

def bake(mask,name,selected):
    mask.save(out/name,optimize=True)
    for role in selected:
        dst=out/'fallback'/role
        dst.mkdir(parents=True,exist_ok=True)
        baked=ImageChops.multiply(mask.convert('RGB'),Image.new('RGB',mask.size,roles[role]))
        baked.putalpha(mask.getchannel('A'));baked.save(dst/name,optimize=True)

for scroll in (False,True):
    for tier in (1,2,3):
        prefix='line-ribbon-'+('scroll-' if scroll else '')+f'tier{tier}-'
        h=Image.new('RGBA',(16,96),(255,255,255,0))
        for y in range(96):
            color=profile((y+.5)/48-1,tier,scroll)
            for x in range(16): h.putpixel((x,y),color)
        diag=Image.new('RGBA',(1024,1024),(255,255,255,0))
        for y in range(1024):
            for x in range(max(0,y-6),min(1024,y+7)):
                diag.putpixel((x,y),profile((x-y)/6,tier,scroll))
        selected=[r for r in roles if (r in ('patrol','aggressive') if scroll else (r!='shadow' or tier==1))]
        for axis,mask in [('horizontal',h),('vertical',h.transpose(Image.Transpose.TRANSPOSE)),('diagonal',diag)]:
            bake(mask,prefix+axis+'.png',selected)

# A distinct 17-angle/4-aspect neutral atlas for the native-style moving
# ribbon veil. Long gentle rise from the tail, a shorter but soft head;
# the transverse profile covers most of the ribbon body. No opaque white
# sprite, game art, cross-section noise or manufactured terrain grain.
from math import cos,sin,sqrt,pi
veil=Image.new('RGBA',(2048,256),(255,255,255,0))
for row,aspect in enumerate((1,2,4,8)):
    for col in range(17):
        angle=col*pi/32
        ca,sa=cos(angle),sin(angle)
        ex=aspect*ca+sa;ey=aspect*sa+ca
        for y in range(2,62):
            for x in range(2,62):
                u=(x+.5-32)/30*ex;v=(y+.5-32)/30*ey
                a=(u*ca+v*sa)/aspect;b=-u*sa+v*ca
                long=smooth((a+1)/1.52)*smooth((1-a)/.48)
                trans=smooth((1-abs(b))/.38)
                alpha=round(255*long*trans)
                veil.putpixel((col*64+x,row*64+y),(255,255,255,alpha))
bake(veil,'line-ribbon-sheen.png',[r for r in roles if r!='shadow'])
