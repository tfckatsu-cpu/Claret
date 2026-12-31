-- Verify raw binary string IDs at the real product entry points. No simulated
-- prop is modified, and no captured label is passed to native font rendering.
local fixture=dofile('Experimental/ClaretReclaim/tests/fixture.lua')
local f=fixture(false)
f.world.viewLeft.Width:Set(1050);f.create(true);f.native.ToggleReclaim();f.mouse={260,190}
local ids={string.char(255),string.char(195,169,0,34,92,127),
    '01'}
local labels={'["\\255"]: 27.5 M','["\\195\\169\\000\\"\\\\\\127"]: 27.5 M','["01"]: 27.5 M'}
for i,id in ipairs(ids) do
    f.source({[id]={mass=27.5,position={100,0,100}}});f.frame(15)
    local dots,text=f.read()
    assert(table.getn and table.getn(dots)==1 or dots[1] and not dots[2], 'one actual entity')
    assert(string.find(text,labels[i],1,true),text)
    assert(not string.find(text,string.char(255),1,true),'raw 0xff reached font')
    f.source({[id]=false});f.frame(12)
    dots=f.read();assert(not dots[1],'raw ID deletion failed')
end
print('PASS: 3 real-entry binary/opaque ID render-and-tombstone cases (mocked UI).')
