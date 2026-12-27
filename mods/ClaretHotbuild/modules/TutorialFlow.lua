-- Animated examples only. The drawings and the assignment lessons share the
-- same sample data; neither needs a game selection, a profile or a key hook.
Power={
    {id='ueb1101',tier='T1',size=2},
    {id='ueb1201',tier='T2',size=6},
    {id='ueb1301',tier='T3',size=8},
}
Air={
    {context='empty',action='select_fighters'},
    {context='fighter',action='patrol',mode='own'},
    {context='acu',action='overcharge',mode='own'},
}

-- UEF power has an 8x8 skirt at T3. Four 2x2 stores fit against each
-- edge. Keep the corners empty, as they do not touch the generator.
function PowerTemplate()
    local data={12,12,{Power[3].id,0,0,0}}
    for offset=-3,3,2 do
        table.insert(data,{'ueb1105',0,offset,-5})
        table.insert(data,{'ueb1105',0,5,offset})
        table.insert(data,{'ueb1105',0,-offset,5})
        table.insert(data,{'ueb1105',0,-5,-offset})
    end
    return data
end

local function Smooth(x)
    if x<=0 then return 0 end
    if x>=1 then return 1 end
    return x*x*(3-2*x)
end

local function Unit(id) return '/icons/units/'..id..'_icon.dds' end

-- All coordinates below are logical units in a 984 x 604 stage.
local function Drawing(ui,stage)
    local L,C,M=ui.layout,ui.theme.Colors,ui.theme.Metrics
    local function Shape(parent,x,y,w,h,color,depth)
        local b=ui.panel(parent,x,y,w,h,color,depth)
        b:DisableHitTest()
        return b
    end
    local function Icon(parent,path,x,y,size,depth)
        local b=Shape(parent,x-size/2,y-size/2,size,size,C.transparent,depth)
        b:SetTexture(ui.files(path,true))
        return b
    end
    local function Label(parent,title,x,y,size,color)
        local anchor=Shape(parent,x-1,y-1,2,2,C.transparent,5)
        local text=ui.text(anchor,title,0,0,size,color,true)
        L(text):AtCenterIn(anchor)
        return text
    end
    local function Assembly(parent,x,y,unit)
        local data=PowerTemplate()
        for i=3,table.getn(data) do
            local tile=data[i]
            local cx,cy=x+tile[3]*unit,y+tile[4]*unit
            local size=unit*(i==3 and 8 or 2)
            Shape(parent,cx-size/2,cy-size/2,size-1,size-1,C.keyBuilding,2)
            Icon(parent,Unit(tile[1]),cx,cy,size-2,3)
        end
    end
    -- Keep every icon visible. A short underline marks the current node
    -- independently of the colour used for the path.
    local function Node(x,y,size,title,path)
        local half=size/2
        local face=Shape(stage,x-half,y-half,size,size,C.canvas,3)
        local edge=ui.theme.Outline(face,L,size,size,C.border,2)
        local caption=Label(stage,title,x,y+half+26,M.heading,C.muted)
        local mark=Shape(face,half-18,size-4,36,4,C.accentText,5)
        local icon
        if path=='template' then
            Assembly(face,half,half,6)
        elseif path then
            icon=Icon(face,path,half,half,math.min(80,size-16),3)
        else
            -- Empty selection box.
            for _,dx in ipairs({-1,1}) do
                for _,dy in ipairs({-1,1}) do
                    local left,top=half+dx*28,half+dy*28
                    Shape(face,left-(dx>0 and 14 or 0),top,16,2,C.muted,2)
                    Shape(face,left,top-(dy>0 and 14 or 0),2,16,C.muted,2)
                end
            end
            Shape(face,half-9,half,18,2,C.muted,2)
        end
        local previous
        return function(active,visited)
            local state=active and 2 or visited and 1 or 0
            if previous==state then return end
            previous=state
            face:SetSolidColor(active and C.selected or C.canvas)
            edge(active and C.accentText or visited and C.selectedBorder or C.border)
            caption:SetColor(active and C.accentText or visited and C.text or C.muted)
            if icon then icon:SetAlpha(state==0 and 0.65 or 1) end
            if active then mark:Show() else mark:Hide() end
        end
    end
    local function Arrow(x,y,finish)
        local width=finish-x-6
        Shape(stage,x,y-1,width,2,C.border,2)
        local line=Shape(stage,x,y-1,1,2,C.accentText,3)
        local pulse=Shape(stage,x,y-3,6,6,C.text,4)
        local head=Label(stage,'›',finish-5,y-2,32,C.muted)
        local last
        return function(fraction)
            local pixels=math.floor(width*fraction)
            if pixels==last then return end
            if pixels>0 and pixels<width then
                L(pulse):AtLeftTopIn(stage,x+pixels-3,y-3)
                if not last or last==0 or last==width then pulse:Show() end
            else pulse:Hide() end
            if pixels==0 then line:Hide()
            else
                L(line):Width(pixels)
                if not last or last==0 then line:Show() end
            end
            if not last or pixels==width or last==width then
                head:SetColor(pixels==width and C.accentText or C.muted)
            end
            last=pixels
        end
    end
    local function Key(x,y,title,size)
        local half=size/2
        local base=Shape(stage,x-half,y-half+1,size,size-2,C.selectedBorder,10)
        local face=Shape(base,0,0,size,size-10,C.accent,1)
        ui.theme.Outline(face,L,size,size-10,C.accentText,2)
        local letter=Label(face,title,half,half-6,32,C.text)
        local lastOffset
        return function(t)
            local depth=Smooth((t-0.38)/0.14)-Smooth((t-0.72)/0.19)
            local offset=math.floor(7*depth+0.5)
            if offset==lastOffset then return end
            lastOffset=offset
            L(face):AtLeftTopIn(base,0,offset)
            local down=offset>=4
            face:SetSolidColor(down and C.accentText or C.accent)
            letter:SetColor(down and C.canvas or C.text)
        end
    end
    return {shape=Shape,icon=Icon,label=Label,node=Node,arrow=Arrow,key=Key,assembly=Assembly}
end

-- Close the four corners around the actual footprint as the choice arrives.
-- A template moves as a single piece, including all of its storage units.
local function Cursor(ui,grid,draw)
    local corners={}
    for _,dx in ipairs({-1,1}) do
        for _,dy in ipairs({-1,1}) do
            local corner=draw.shape(grid,0,0,14,14,ui.theme.Colors.transparent,8)
            draw.shape(corner,0,dy<0 and 0 or 12,14,2,ui.theme.Colors.accentText)
            draw.shape(corner,dx<0 and 0 or 12,0,2,14,ui.theme.Colors.accentText)
            table.insert(corners,{node=corner,dx=dx,dy=dy})
        end
    end
    local last
    return function(index,t)
        local item=Power[index]
        local half=index==0 and 12 or item and item.size*10 or 120
        local inset=half+4
        if t>=1.09 then inset=inset+math.floor(10*(1-Smooth((t-1.09)/0.28))) end
        if last==inset then return end
        last=inset
        for _,corner in ipairs(corners) do
            ui.layout(corner.node):AtLeftTopIn(grid,133+(inset-7)*corner.dx,133+(inset-7)*corner.dy)
        end
    end
end

local function Builders(ui,stage,draw)
    local C,M,T=ui.theme.Colors,ui.theme.Metrics,ui.t
    local engineer=draw.node(152,176,120,T('flow.engineer'),Unit('uel0309'))
    engineer(true)
    local key=draw.key(388,176,'F',72)
    local path=draw.arrow(228,176,552)
    -- The cursor preview and the template use the same world-to-grid scale.
    local grid=draw.shape(stage,568,32,280,280,C.canvas,2)
    for i=1,13 do
        draw.shape(grid,i*20,0,2,280,C.raised)
        draw.shape(grid,0,i*20,280,2,C.raised)
    end
    local cursor=Cursor(ui,grid,draw)
    local preview,tiles,links={},{},{}
    for i=1,4 do
        local x=144+(i-1)*232
        local item=Power[i]
        local title=item and T('flow.generator',item.tier) or T('flow.template')
        tiles[i]=draw.node(x,476,96,title,item and Unit(item.id) or 'template')
        if i>1 then links[i-1]=draw.arrow(x-168,476,x-64) end
        local layer=draw.shape(grid,0,0,280,280,C.transparent,3)
        if item then
            local size=20*item.size
            draw.shape(layer,140-size/2,140-size/2,size-1,size-1,C.keyBuilding,2)
            draw.icon(layer,Unit(item.id),140,140,size-2,3)
        else
            draw.assembly(layer,140,140,20)
        end
        layer:Hide()
        preview[i]=layer
    end
    draw.shape(stage,40,376,904,2,C.border)
    local caption=draw.label(stage,T('flow.cursor'),708,338,M.heading,C.text)
    local current=0
    return function(index,t,travel,looped)
        key(t)
        path(travel)
        local selected=travel==1 and index or index-1
        if selected==0 and looped then selected=4 end
        if current~=selected then
            if current>0 then preview[current]:Hide() end
            current=selected
            if current>0 then preview[current]:Show() end
            local item=Power[current]
            caption:SetText(current==0 and T('flow.cursor') or item and T('flow.generator',item.tier) or T('flow.full'))
        end
        for i,tile in ipairs(tiles) do tile(current==i,i<current) end
        cursor(current,t)
        for i,link in ipairs(links) do
            link(i<index-1 and 1 or i==index-1 and travel or 0)
        end
        return current==4 and 'together' or current==3 and 'tiers' or 'cycle'
    end
end

local function Multifunction(ui,stage,draw)
    local C,M,T=ui.theme.Colors,ui.theme.Metrics,ui.t
    local top,middle,bottom=144,284,424
    local key=draw.key(96,middle,'C',104)
    -- One physical key feeds both starting selections. Only actions get
    -- arrowheads: the lower branch starts with an already selected ACU.
    draw.shape(stage,146,middle-2,68,4,C.accentText,2)
    draw.shape(stage,207,middle-5,10,10,C.accentText,3)
    local function Branch(y)
        local stem=draw.shape(stage,210,math.min(y,middle)-2,4,math.abs(y-middle)+4,C.selectedBorder,2)
        local arm=draw.shape(stage,210,y-2,68,4,C.selectedBorder,2)
        return function(active)
            local color=active and C.accentText or C.selectedBorder
            stem:SetSolidColor(color)
            arm:SetSolidColor(color)
        end
    end
    local air,commander=Branch(top),Branch(bottom)
    local empty=draw.node(336,top,120,T('flow.empty'))
    local fighters=draw.node(600,top,120,T('flow.fighters'),Unit('uea0303'))
    local patrol=draw.node(864,top,120,T('flow.patrol'),'/game/orders/patrol_btn_up.dds')
    local acu=draw.node(336,bottom,120,T('flow.already'),Unit('uel0001'))
    local overcharge=draw.node(864,bottom,120,'Overcharge','/game/orders/overcharge_btn_up.dds')
    local arrows={draw.arrow(408,top,528),draw.arrow(672,top,792),draw.arrow(408,bottom,792)}
    local labels={
        draw.label(stage,T('flow.first'),468,top-24,M.buttonText,C.muted),
        draw.label(stage,T('flow.second'),732,top-24,M.buttonText,C.muted),
        draw.label(stage,T('flow.once'),600,bottom-24,M.buttonText,C.muted),
    }
    local captions={'select','route','fire'}
    local previous
    return function(index,t,travel)
        key(t)
        if previous~=index then
            air(index~=3)
            commander(index==3)
            for i,label in ipairs(labels) do label:SetColor(i==index and C.accentText or C.muted) end
            previous=index
        end
        local arrived=travel==1
        for i,arrow in ipairs(arrows) do
            arrow(i==index and travel or index==2 and i==1 and 1 or 0)
        end
        empty(index==1 and not arrived,index~=3)
        fighters((index==1 and arrived) or (index==2 and not arrived),index==2)
        patrol(index==2 and arrived)
        acu(index==3 and not arrived,index==3)
        overcharge(index==3 and arrived)
        return captions[index]
    end
end

function Show(ui,page,playback)
    local view,C,M,T=ui.view,ui.theme.Colors,ui.theme.Metrics,ui.t
    local multi=page=='contexts'
    ui.panel(view,48,36,5,30,C.accent)
    ui.text(view,T(multi and 'flow.multi' or 'flow.build'),72,36,M.title,C.text,true)
    ui.text(view,T(multi and 'flow.multiHint' or 'flow.buildHint'),48,80,M.text,C.muted)
    local stage=ui.panel(view,48,124,984,604,C.surface)
    ui.theme.Outline(stage,ui.layout,984,604,C.border,2)
    local draw=Drawing(ui,stage)
    local animate=(multi and Multifunction or Builders)(ui,stage,draw)
    local status=draw.label(view,'',540,764,M.heading,C.text)
    local previous,settled
    local count=multi and 3 or 4
    local duration=multi and 3.6 or 2.8
    local function Paint()
        local index=math.floor(playback.time/duration)+1
        local t=playback.time-(index-1)*duration
        if settled==index and t>=1.4 then return end
        settled=t>=1.4 and index or nil
        local message=animate(index,t,Smooth((t-0.51)/0.58),playback.looped)
        if previous~=message then
            previous=message
            status:SetText(T('flow.'..message))
        end
    end
    -- One clock per mounted illustration. No controls are created on a tick.
    local cycle=count*duration
    view.OnFrame=function(self,delta)
        if playback.paused then return end
        playback.time=playback.time+delta
        if playback.time>=cycle then
            playback.time=playback.time-math.floor(playback.time/cycle)*cycle
            playback.looped=true
        end
        Paint()
    end
    local pause
    local function Refresh()
        pause:SetAction(T(playback.paused and 'flow.play' or 'flow.pause'),false)
        view:SetNeedsFrameUpdate(not playback.paused)
        Paint()
    end
    pause=ui.button(view,'',736,32,148,function()
        playback.paused=not playback.paused
        Refresh()
    end)
    ui.button(view,T('flow.replay'),896,32,136,function()
        playback.time,playback.paused,playback.looped=0,false,false
        Refresh()
    end)
    Refresh()
end
