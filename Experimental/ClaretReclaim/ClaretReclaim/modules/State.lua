-- Imported by the reclaim hook before UserSync caches the stock handlers.
-- No sim callback, army lookup, orders, selection changes or source mutation.
local Index = import('/mods/ClaretReclaim/modules/Index.lua')
local Settings = import('/mods/ClaretReclaim/modules/Settings.lua')
local index=Index.New()
local owner,pinned,graph,lastTick=nil,false,false,nil

local function epoch()
    local tick=GameTick()
    if lastTick and tick<lastTick then
        index=Index.New()
        index.rewound=true
        if owner then
            for i=1,2 do local slot=owner.views[i]; if slot then slot.version=-1 end end
        end
    end
    lastTick=tick
end
function Receive(points)
    epoch()
    Index.Apply(index,points)
end
function Area(rect)
    epoch()
    Index.SetArea(index,rect)
end

local function wake()
    if owner and not IsDestroyed(owner.driver) then owner.driver:SetNeedsFrameUpdate(true) end
end
function Show(show) pinned=show==true; wake() end
function Toggle() pinned=not pinned; wake() end
function Graph(show) graph=show==true; wake() end

local function frame(o,dt)
    local mode=o.command.GetCommandMode()
    local reclaim=o.opts.claret_exact_command==1 and mode[1]=='order' and mode[2] and mode[2].name=='RULEUCC_Reclaim'
    local active=pinned or (graph and IsKeyDown('Control')) or reclaim
    epoch()
    for i=1,2 do
        local view
        if i==1 then view=o.world.viewLeft else view=o.world.viewRight end
        local slot=o.views[i]
        if slot and (slot.view~=view or IsDestroyed(slot.layer)) then
            o.paint.Destroy(slot); o.views[i]=nil; slot=nil
        end
        if view and not IsDestroyed(view) then
            view.ShowingReclaim=active==true
            if active and not o.game.gameUIHidden and not view:IsHidden() then
                if not slot then slot=o.paint.Create(view);o.views[i]=slot end
                o.paint.Frame(slot,index,o.opts,dt)
            elseif slot then o.paint.Hide(slot) end
        end
    end
    -- While Shift is down, Ctrl can change even in a paused replay.
    if not pinned and not graph and not reclaim then o.driver:SetNeedsFrameUpdate(false) end
end

function Start()
    if owner and not IsDestroyed(owner.driver) then return end
    local game=import('/lua/ui/game/gamemain.lua')
    local parent=game.GetGameParent()
    if not parent then return end
    local driver=import('/lua/maui/group.lua').Group(parent)
    local layout=import('/lua/maui/layouthelpers.lua')
    layout.SetDimensions(driver,1,1); layout.AtLeftTopIn(driver,parent)
    driver:DisableHitTest()
    local o={driver=driver,game=game,world=import('/lua/ui/game/worldview.lua'),views={},
        command=import('/lua/ui/game/commandmode.lua'),paint=import('/mods/ClaretReclaim/modules/View.lua'),
        opts=Settings.Read()}
    owner=o
    Settings.Listen(wake)
    o.command.AddStartBehavior(wake,'ClaretExactReclaim')
    o.command.AddEndBehavior(wake,'ClaretExactReclaim')
    driver.OnFrame=function(_,dt) frame(o,dt) end
    local previous=driver.OnDestroy
    driver.OnDestroy=function(self)
        if owner==o then
            Settings.Listen(nil)
            for i=1,2 do o.paint.Destroy(o.views[i]) end
            owner,pinned,graph,lastTick=nil,false,false,nil
            index=Index.New()
        end
        if previous then previous(self) end
    end
    wake()
end
