"""Verify actual shipped alpha/RGB data, not a drawing mock. Requires Pillow."""
from pathlib import Path
from PIL import Image, ImageChops
root=Path(__file__).resolve().parents[1]/'ClaretRally'/'textures'
atlas=Image.open(root/'line-glow.png').convert('RGBA')
assert atlas.size==(2048,256)
for y in range(4):
    for x in range(17):
        tile=atlas.crop((x*64,y*64,(x+1)*64,(y+1)*64)).getchannel('A')
        # Empty two-pixel gutter. Both screen axes feather to zero without
        # a rectangular edge; every used angle/aspect still has a bright peak.
        bbox=tile.getbbox()
        assert bbox and min(bbox[0],bbox[1],64-bbox[2],64-bbox[3])>=2
        assert tile.getextrema()[1]>=245
        assert sum(0<v<240 for v in tile.getdata())>=100
for n in (1,2,3):
    with Image.open(root/f'line-tier{n}-horizontal.png') as im:
        alpha=[im.getpixel((8,y))[3] for y in range(64)]
        assert alpha[0]<10 and alpha[-1]<10 and max(alpha)>220
        rails=sum(v>=210 and (i==0 or alpha[i-1]<210) for i,v in enumerate(alpha))
        assert rails==n,(n,rails)
colors={'muted':(146,147,148),'accent':(229,161,176),'shadow':(8,12,10),
        'air':(100,181,246),'naval':(77,182,172),'attack':(255,16,16),
        'aggressive':(223,24,24),'patrol':(199,146,234)}
n=0
for role,rgb in colors.items():
    for path in (root/'fallback'/role).glob('*.png'):
        with Image.open(path) as a, Image.open(root/path.name) as b:
            assert a.getchannel('A').tobytes()==b.getchannel('A').tobytes()
            expected=ImageChops.multiply(b.convert('RGB'),Image.new('RGB',b.size,rgb))
            assert a.convert('RGB').tobytes()==expected.tobytes()
        n+=1
print(f'PASS 68 feathered atlas cells, three tier envelopes, {n} exact baked RGB/alpha masks')

for tier in (1,2,3):
    with Image.open(root/f'line-ribbon-tier{tier}-horizontal.png') as im:
        alpha=[im.getpixel((8,y))[3] for y in range(96)]
        inner=alpha[18:78]
        assert min(inner)>=105 and max(inner)<200, (tier,min(inner),max(inner))
        assert alpha[0]<5 and alpha[-1]<5
        if tier==1:
            assert max(inner)-min(inner)<60
            assert 172<=alpha[48]<=176
        else:
            assert max(inner)-min(inner)>25,'tier has no distinct ridge'
            # Center of filled ribbon retains color rather than empty gap.
            assert alpha[48]>=105
print('PASS 3 distinct filled native-inspired ribbon profiles (no empty interior, soft edge)')

# Moving stock-like types use a quieter continuous center. Body color is
# still present, with lit seams and a real smooth veil of the same role.
for tier in (1,2,3):
    with Image.open(root/f'line-ribbon-scroll-tier{tier}-horizontal.png') as im:
        alpha=[im.getpixel((8,y))[3] for y in range(96)]
        assert min(alpha[24:72])>=70 and alpha[0]==0 and alpha[-1]==0
        assert alpha[27]>alpha[48] or alpha[69]>alpha[48]
veil=Image.open(root/'line-ribbon-sheen.png').convert('RGBA')
assert veil.size==(2048,256)
for y in range(4):
    for x in range(17):
        tile=veil.crop((x*64,y*64,(x+1)*64,(y+1)*64)).getchannel('A')
        bbox=tile.getbbox()
        assert bbox and min(bbox[0],bbox[1],64-bbox[2],64-bbox[3])>=2
        assert tile.getextrema()[1]>=245
        assert sum(0<v<240 for v in tile.tobytes())>=100
horizontal=veil.crop((0,2*64,64,3*64)).getchannel('A')
assert horizontal.getpixel((48,32))>horizontal.getpixel((16,32))*2,'directed longer feathered tail lost'
print('PASS scroll profiles and 68 directional veil cells, no atlas bleed, tinted role masks')
