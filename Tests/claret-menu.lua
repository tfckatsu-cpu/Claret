-- Settings lifetime and data integration; this does not emulate FAF rendering.
local testLocalization = dofile('Tests/localization-test-helper.lua')
table.getn=function(t) return #t end
local controls, escapes, saved = dofile('Tests/ui-controls-helper.lua'), {}, 0
local scrollbarTarget,scrollbarWidget
local focused
local pixelScale,lastLayoutScale,simulateFloor=1,nil,false
local responsiveLayout
local postedDrag
local measurementMode,measurementCalls=nil,0
local function var(value)
    return setmetatable({value=value,Set=function(self,v) self.value=v end},
        {__call=function(self)
            if type(self.value)=='function' then return self.value() end
            return self.value
        end})
end
local function control(parent,text)
    local c={parent=parent,text=text,Width=var(1920),Height=var(1080),Depth=var(0),Left=var(0),Top=var(0)}
    function c:OnDestroy() end
    function c:Destroy()
        if self.destroyed then return end
        controls:MarkDestroyed(self)
        self:OnDestroy()
        for _,child in ipairs(self.children or {}) do child:Destroy() end
    end
    function c:SetSolidColor(value) self.color=value end
    function c:SetTexture(value) self.texture=value end
    function c:SetColor(value) self.textColor=value end
    function c:DisableHitTest() self.hitTestDisabled=true end
    function c:EnableHitTest() self.hitTestDisabled=false end
    function c:AcquireKeyboardFocus(blocksKeyDown)
        assert(not self.hitTestDisabled and blocksKeyDown,'capture must block game key actions')
        focused=self
    end
    function c:AbandonKeyboardFocus() if focused==self then focused=nil end end
    function c:SetText(value) self.text=value end
    function c:SetFont(font,size) self.font=font; self.fontSize=size end
    function c:GetStringAdvance(value)
        assert(type(value)=='string', 'native text measurement requires a string')
        if measurementMode then assert(value~='', 'launcher must not measure an empty string') end
        measurementCalls=measurementCalls+1
        if measurementMode=='throw' then error('string expected but got nil') end
        if measurementMode=='ellipsis' and string.find(value,'…',1,true) then error('ellipsis measurement failed') end
        if measurementMode=='wideThenFail' then
            if string.find(value,'…',1,true) then error('ellipsis measurement failed') end
            return 100000
        end
        if measurementMode=='invalid' then return 'invalid' end
        if measurementMode=='negative' then return -1 end
        if measurementMode=='nan' then return 0/0 end
        if measurementMode=='infinite' then return math.huge end
        if measurementMode=='zero' then return 0 end
        if measurementMode=='large' then return 100000 end
        -- Approximate fixed glyph width, counting UTF-8 leading bytes.
        local _,count=string.gsub(value,'[^\128-\191]','')
        return count*8
    end
    if measurementMode=='missing' then c.GetStringAdvance=nil end
    function c:SetAlpha(value) self.alpha=value end
    function c:SetNeedsFrameUpdate(value) self.needsFrameUpdate=value end
    function c:Hide() self.hidden=true end
    function c:Show() self.hidden=false end
    function c:GetTopmostDepth() return 400 end
    function c:GetRootFrame() return root end
    controls:Add(c)
    return c
end
local root=control()
local function scaleNumber(_,value)
    return simulateFloor and math.floor(value*lastLayoutScale) or value
end
local layout=setmetatable({ScaleNumber=scaleNumber}, {__call=function(_,c)
    local l={}
    function l:Fill(parent)
        if responsiveLayout then
            c.Width:Set(function() return parent.Width() end); c.Height:Set(function() return parent.Height() end)
            c.Left:Set(function() return parent.Left() end); c.Top:Set(function() return parent.Top() end)
        end
        return self
    end
    function l:AtLeftTopIn(parent,x,y)
        c.x,c.y=scaleNumber(nil,x or 0),scaleNumber(nil,y or 0)
        c.Left:Set(function() return parent.Left()+(responsiveLayout and scaleNumber(nil,x or 0) or c.x) end)
        c.Top:Set(function() return parent.Top()+(responsiveLayout and scaleNumber(nil,y or 0) or c.y) end)
        return self
    end
    function l:AtCenterIn(parent,top,left)
        c.centerX=left or 0; c.centerY=top or 0
        if responsiveLayout then
            c.Left:Set(function() return parent.Left()+math.floor((parent.Width()-c.Width())/2)+scaleNumber(nil,c.centerX) end)
            c.Top:Set(function() return parent.Top()+math.floor((parent.Height()-c.Height())/2)+scaleNumber(nil,c.centerY) end)
        end
        return self
    end
    function l:Width(v) c.Width:Set(responsiveLayout and function() return scaleNumber(nil,v) end or scaleNumber(nil,v)); return self end
    function l:Height(v) c.Height:Set(responsiveLayout and function() return scaleNumber(nil,v) end or scaleNumber(nil,v)); return self end
    return l
end,__newindex=function(t,k,v)
    if k=='Scale' then lastLayoutScale=v else rawset(t,k,v) end
end})
local callbacks={}
local option={value=true,OnChanged={
    Add=function(self,fn) callbacks[fn]=true end,
    Remove=function(self,fn) callbacks[fn]=nil end,
}}
function option:Get() return self.value end
function option:Set(value) self.value=value; for fn in pairs(callbacks) do fn(self,value) end end
function option:Save() self.saved=self.value end
local imports={
    ['/mods/ClaretCore/modules/Localization.lua']={Localization=testLocalization},
    ['/lua/maui/group.lua']={Group=control},
    ['/lua/maui/bitmap.lua']={Bitmap=control},
    ['/lua/maui/dragger.lua']={Dragger=function() return {Destroy=function(self) self.destroyed=true end} end},
    ['/lua/maui/layouthelpers.lua']={GetPixelScaleFactor=function() return pixelScale end},
    ['/lua/ui/game/tooltip.lua']={AddControlTooltip=function(target,definition)
        target.tooltip=definition.text
    end},
    ['/lua/ui/uiutil.lua']={CreateText=control,bodyFont='Arial',
        CreateVertScrollbarFor=function(target) scrollbarTarget=target; scrollbarWidget=control(target); return scrollbarWidget end},
    ['/lua/ui/dialogs/eschandler.lua']={
        PushEscapeHandler=function(fn) escapes[#escapes+1]=fn end,
        PopEscapeHandler=function() assert(#escapes>0); table.remove(escapes) end,
        HandleEsc=function(quitGame) assert(not quitGame); local handler=escapes[#escapes]; if handler then handler() end end,
    },
}
local env=setmetatable({ReUI={UI={FloorLayouter=function(scale) lastLayoutScale=scale; return layout end}},
    -- Keep window handoff independent of protected-call return forwarding.
    pcall=function(fn)
        local ok,err=pcall(fn)
        if not ok then return false,err end
        return true
    end,
    IsDestroyed=function(c) return c.destroyed or false end, GetFrame=function() return root end, SavePreferences=function() saved=saved+1 end,
    PostDragger=function(frame,key,drag) postedDrag=drag end,
    WARN=function(err) error(err) end,
    import=function(path) return assert(imports[path],path) end},{__index=_G})
local inputLogs={}
env.LOG=function(line) inputLogs[#inputLogs+1]=line end
env.ReUI.Options={Mods={ClaretCore={probeEnabled={Get=function() return true end}}}}
local theme=setmetatable({},{__index=env})
assert(loadfile('../mods/ClaretCore/modules/Theme.lua','t',theme))()
imports['/mods/ClaretCore/modules/Theme.lua']=theme
local moduleRegistry=setmetatable({},{__index=env})
assert(loadfile('../mods/ClaretCore/modules/ModuleRegistry.lua','t',moduleRegistry))()
imports['/mods/ClaretCore/modules/ModuleRegistry.lua']=moduleRegistry
assert(loadfile('../mods/ClaretCore/modules/Menu.lua','t',env))()
local menu=env.Create()
local function launcherControl()
    for _,c in ipairs(controls) do
        if not c.destroyed and c.texture==theme.Logos.wordmark then return c.parent end
    end
end
local child, closeAttempts, closedCount
closedCount=0
assert(menu:Register({id='core',title='Core',toggles={{label='Probe',option=option}},
    onMenuClosed=function() assert(not menu:IsOpen() and not focused,'close callback follows focus release'); closedCount=closedCount+1 end,
    actions={{label='Editor',open=function(parent)
        child=control(parent); closeAttempts=0
        -- Separate windows own their Escape handling above the menu (menu-rules.md).
        local handler=function() child.RequestClose() end
        escapes[#escapes+1]=handler
        child.RequestClose=function()
            closeAttempts=closeAttempts+1
            if closeAttempts==2 then
                for index=#escapes,1,-1 do if escapes[index]==handler then table.remove(escapes,index) end end
                child:Destroy()
            end
        end
        return child
    end}}}))
assert(not menu:Register({id='core',title='Duplicate'}))
assert(#controls==1,'registration must not create UI')
local function button(label)
    for _,c in controls:Live() do
        if c.text==label then return c.parent end
    end
    error('missing button '..label..'\n'..debug.traceback())
end
local function click(label) button(label):HandleEvent({Type='ButtonPress'}) end
local function textControl(value)
    for _,c in controls:Live() do
        if c.text==value then return c end
    end
end
local function advanceTransitions()
    for _,c in ipairs(controls) do
        if not c.destroyed and c.needsFrameUpdate and c.OnFrame and c.parent and c.parent.parent==root then
            c:OnFrame(0.2)
        end
    end
end
local function key(code,modifiers,testKey)
    assert(focused and not focused.destroyed,'keyboard input requires a live focus receiver')
    focused:HandleEvent({Type='KeyDown',RawKeyCode=code,Modifiers=modifiers or {},testKey=testKey})
end
menu:Open(); assert(#escapes==1 and not focused,'launcher leaves game keyboard focus alone')
local launcher=launcherControl()
assert(launcher,'launcher displays the Core wordmark')
local group=launcher.parent
local header
for _,c in ipairs(controls) do if c.parent==launcher and c.Width()==188 and c.Height()==96 then header=c end end
assert(header, 'launcher drag header exists')
header:HandleEvent({Type='ButtonPress',MouseX=100,MouseY=100,KeyCode=1,Modifiers={Left=true}})
assert(postedDrag, 'left press starts a drag')
postedDrag:OnMove(140,105)
assert(math.abs(launcher.x-40/lastLayoutScale)<0.01 and math.abs(launcher.y-5/lastLayoutScale)<0.01,
    'drag uses screen coordinates and converts to layout scale')
postedDrag:OnRelease(); assert(postedDrag.destroyed, 'release destroys dragger')
advanceTransitions()
assert(math.abs(launcher.x-40/lastLayoutScale)<0.01, 'opening transition preserves drag offset')
local count=#controls
menu:Open(); assert(#controls==count,'one menu instance')
assert(not textControl('Probe'),'launcher opens without module settings')
click('Core'); assert(not focused,'section leaves game keyboard focus alone')
local panel=textControl('Core')
-- Core uses the compact panel (Menu.lua Render -> SetPanelSize(corePanelWidth,corePanelHeight)).
for _,c in ipairs(controls) do
    if c.parent==group and c~=launcher and c.Width()==theme.Metrics.corePanelWidth then panel=c end
end
local panelHeader
-- Drag header is created at width-72 then resized to panelWidth-72 by SetPanelSize (Menu.lua:357).
for _,c in ipairs(controls) do if c.parent==panel and c.Width()==theme.Metrics.corePanelWidth-72 and c.Height()==72 then panelHeader=c end end
assert(panelHeader, 'settings drag header exists')
panelHeader:HandleEvent({Type='ButtonPress',MouseX=100,MouseY=100,KeyCode=1,Modifiers={Left=true}})
postedDrag:OnMove(80,105)
assert(math.abs(panel.x-(264-20/lastLayoutScale))<0.01 and math.abs(panel.y-5/lastLayoutScale)<0.01,
    'settings panel follows mouse independently')
assert(math.abs(launcher.x-40/lastLayoutScale)<0.01, 'settings drag leaves launcher in place')
postedDrag:OnRelease()
click('Probe')
assert(option.value==false and option.saved==false and saved==1)
assert(textControl('○'),'off state must have a visible state marker')
-- Toggles save silently; the brief status is emitted by key capture (Menu.lua:700).
click('Probe'); assert(option.value and option.saved and saved==2)
assert(textControl('●'),'on state must have a visible state marker')
click('Editor')
-- Dialogs mount in the panel content above the chrome; depth is relative (Menu.lua:432), not absolute.
assert(child.parent and child.parent.parent==panel and child.parent.Width()==384,'action dialog mounts in the resized panel content')
assert(#escapes==2,'dialog joins the Escape stack above the menu')
local topHandler=#escapes
escapes[topHandler](); assert(closeAttempts==1 and not child.destroyed and #escapes==2)
escapes[topHandler](); assert(child.destroyed and #escapes==1,'return to menu after editor confirmation')
-- Launch clears the remembered section (Menu.lua:428), so re-enter it before the close/reopen check.
click('Core'); assert(textControl('Probe'),'returning to the section drops the action window')
local bindings=0; for fn in pairs(callbacks) do bindings=bindings+1 end
assert(bindings==1,'return must not duplicate option bindings')
click('×'); assert(#escapes==1,'close waits for transition')
local fading
for _,c in ipairs(controls) do
    if not c.destroyed and c.needsFrameUpdate and c.OnFrame and c.parent and c.parent.parent==root then fading=c end
end
assert(fading,'close starts transition'); fading:OnFrame(0.08)
assert(fading.alpha and math.abs(fading.alpha-0.5)<0.001 and #escapes==1,'menu fades before destruction')
advanceTransitions(); assert(#escapes==0 and next(callbacks)==nil)
assert(closedCount==1,'menu close callback runs once after destruction')
menu:Open(); assert(#escapes==1)
assert(textControl('Probe'),'reopening restores the selected section')
local reopenedLauncher=launcherControl()
local reopenedGroup=reopenedLauncher.parent
local reopenedPanel
for _,c in ipairs(controls) do
    if c.parent==reopenedGroup and c~=reopenedLauncher and c.Width()==theme.Metrics.corePanelWidth then reopenedPanel=c end
end
assert(math.abs(reopenedLauncher.x-40/lastLayoutScale)<0.01 and math.abs(reopenedLauncher.y-5/lastLayoutScale)<0.01,
    'launcher position survives closing')
assert(reopenedPanel and math.abs(reopenedPanel.x-(264-20/lastLayoutScale))<0.01 and math.abs(reopenedPanel.y-5/lastLayoutScale)<0.01,
    'settings position survives closing independently')
local panelClose
for _,c in ipairs(controls) do
    if not c.destroyed and c.text=='×' and c.parent and c.parent.parent and c.parent.parent.Width()==theme.Metrics.corePanelWidth then panelClose=c.parent end
end
assert(panelClose,'settings close button exists')
panelClose:HandleEvent({Type='ButtonPress'})
assert(not textControl('Probe') and not focused,'closing settings returns to launcher without keyboard capture')
escapes[1](); advanceTransitions(); assert(#escapes==0 and next(callbacks)==nil)
menu:Open(); assert(not textControl('Probe'),'reopening preserves launcher-only state'); menu:Destroy()
assert(#escapes==0 and next(callbacks)==nil)
assert(not menu:Register({id='late',title='Late'}))
count=#controls; menu:Open(); assert(#controls==count)
local factory=moduleRegistry.Create
moduleRegistry.Create=function(localization,report,publicLocalization)
    local registry=factory(localization,report,publicLocalization)
    local title=registry.Title
    function registry:Title(id)
        if id=='case.nil' then return nil end
        if id=='case.bad' then return 42 end
        if id=='case.throw' then error('title lookup failed') end
        return title(self,id)
    end
    return registry
end
for _,id in ipairs({'case.nil','case.bad','case.throw'}) do
    local fallbackMenu=env.Create()
    measurementMode='throw'
    assert(fallbackMenu:RegisterModule({id=id,title='Fallback',inline=function(host)
        return control(host,'Fallback page')
    end}))
    fallbackMenu:Open(id)
    assert(fallbackMenu:IsOpen() and textControl('Fallback') and textControl('Fallback page'),
        'invalid registry title and native measurement failure preserve the selected page')
    click('×'); advanceTransitions()
    fallbackMenu:Open()
    assert(textControl('Fallback page'), 'selected page reopens while title measurement still fails')
    fallbackMenu:Destroy()
end
moduleRegistry.Create=factory
local longTitle='Очень длинное название расширения для проверки'
for _,mode in ipairs({'throw','ellipsis','missing','invalid','negative','nan','infinite','large'}) do
    measurementMode=mode
    measurementCalls=0
    pixelScale=1.5
    local fallbackMenu=env.Create()
    assert(fallbackMenu:RegisterModule({id='sample.long',title=longTitle,
        accessory={open=function(parent) return control(parent) end}}))
    fallbackMenu:Open()
    local tooltipTarget
    for _,item in ipairs(controls) do
        if not item.destroyed and item.tooltip==longTitle then tooltipTarget=item end
    end
    assert(tooltipTarget, 'full title remains accessible after '..mode..' measurement')
    local shortened
    for _,item in ipairs(controls) do
        if not item.destroyed and item.parent==tooltipTarget and item.text then shortened=item.text end
    end
    assert(shortened and shortened~=longTitle and utf8.len(shortened),
        'fallback title stays valid UTF-8 after '..mode..' measurement')
    assert(measurementCalls<=50, 'measurement retries stay bounded during launcher creation')
    fallbackMenu:Destroy()
end
measurementMode='zero'
local zeroMenu=env.Create()
assert(zeroMenu:RegisterModule({id='sample.zero',title=longTitle}))
zeroMenu:Open()
assert(textControl(longTitle), 'zero text advance is a valid native result')
zeroMenu:Destroy()
measurementMode='wideThenFail'
local narrowMenu=env.Create()
assert(narrowMenu:RegisterModule({id='sample.wide',title='WWWWWW',
    accessory={open=function(parent) return control(parent) end}}))
narrowMenu:Open()
local wideTooltip
for _,item in ipairs(controls) do
    if not item.destroyed and item.tooltip=='WWWWWW' then wideTooltip=item end
end
assert(wideTooltip, 'a title known to overflow keeps a full tooltip when ellipsis measurement fails')
local wideLabel
for _,item in ipairs(controls) do
    if not item.destroyed and item.parent==wideTooltip and item.text then wideLabel=item.text end
end
assert(wideLabel and wideLabel~='WWWWWW', 'known overflow is abbreviated even below the fallback character budget')
narrowMenu:Destroy()
measurementMode=nil; pixelScale=1
local originalRegistryFactory=moduleRegistry.Create
local excluded={}
moduleRegistry.Create=function(localization,report,publicLocalization)
    local registry=originalRegistryFactory(localization,report,publicLocalization)
    local list=registry.List
    function registry:List()
        local original,count=list(self)
        local injected={[1]={definition={}},[3]={definition={id='not.registered',title='Ghost'}}}
        local cursor=3
        for index=1,count do
            local entry=original[index]
            if not excluded[entry.definition.id] then
                cursor=cursor+1; injected[cursor]=entry
                if index==1 then cursor=cursor+1; injected[cursor]=entry end
            end
        end
        return injected,cursor
    end
    return registry
end
local ghostMenu=env.Create()
moduleRegistry.Create=originalRegistryFactory
local ghostDraft,ghostOpens
ghostOpens=0
assert(ghostMenu:Register({id='core',title='Core'}))
assert(ghostMenu:RegisterOfficial({id='claret.hotbuild',title='Hotbuild'}))
assert(ghostMenu:RegisterOfficial({id='claret.ui',title='UI',inline=function(host)
    ghostOpens=ghostOpens+1
    ghostDraft=control(host,'Preserved draft')
    ghostDraft.CanLeave=function() return true end
    return ghostDraft
end}))
assert(ghostMenu:RegisterOfficial({id='claret.cinema',title='Cinema'}))
assert(ghostMenu:RegisterModule({id='ext.a',title='Alpha'}))
assert(ghostMenu:RegisterModule({id='ext.b',title='Beta'}))
local snapshots=ghostMenu:ListModules()
assert(#snapshots==6 and snapshots[1].id=='core' and snapshots[2].id=='claret.hotbuild'
    and snapshots[3].id=='claret.ui' and snapshots[4].id=='claret.cinema'
    and snapshots[5].id=='ext.a' and snapshots[6].id=='ext.b',
    'only registered unique entries are exposed in sorted order despite malformed records and holes')
scrollbarTarget=nil; scrollbarWidget=nil
ghostMenu:Open()
assert(not textControl('?') and not textControl('Ghost') and not scrollbarTarget,
    'invalid, duplicate and missing entries do not create phantom rows or a scrollbar')
assert(button('Core').y==0 and button('Hotbuild').y==48 and button('UI').y==96
    and button('Cinema').y==144 and button('Alpha').y==192 and button('Beta').y==240,
    'filtered rows retain the intended official and extension order')
local function selectionCount()
    local count=0
    for _,item in ipairs(controls) do
        if not item.destroyed and item.Width()==4 and item.Height()==40 and item.color==theme.Colors.accent then
            for _,label in ipairs(controls) do
                if not label.destroyed and label.parent==item.parent
                    and (label.text=='Core' or label.text=='Hotbuild' or label.text=='UI'
                        or label.text=='Cinema' or label.text=='Alpha' or label.text=='Beta') then
                    count=count+1
                end
            end
        end
    end
    return count
end
assert(selectionCount()==0, 'no row is selected on initial open')
click('UI')
local selectedRows=selectionCount()
assert(selectedRows==1, 'exactly one row is selected after opening a section: '..selectedRows..', opens: '..ghostOpens)
local firstDraft=ghostDraft
scrollbarTarget=nil; scrollbarWidget=nil
assert(ghostMenu:RegisterModule({id='ext.c',title='Gamma'}))
local firstScrollbar=scrollbarWidget
assert(firstScrollbar and not firstScrollbar.destroyed and not firstDraft.destroyed,
    'a seventh valid module creates a scrollbar without remounting the draft')
excluded['ext.c']=true
ghostMenu:RefreshModules()
assert(firstScrollbar.destroyed and not firstDraft.destroyed, 'dropping to six valid rows removes the scrollbar and preserves the draft')
excluded['ext.c']=nil
ghostMenu:RefreshModules()
assert(scrollbarWidget and scrollbarWidget~=firstScrollbar and not scrollbarWidget.destroyed
    and not firstDraft.destroyed, 'returning to seven rows creates a fresh scrollbar')
click('×'); advanceTransitions()
assert(firstDraft.destroyed, 'closing the menu releases the original draft control')
scrollbarTarget=nil; scrollbarWidget=nil
ghostMenu:Open()
assert(ghostOpens==2 and ghostDraft and not ghostDraft.destroyed and scrollbarWidget,
    'reopen restores the selected page and live scrollbar using the latest snapshot')
ghostMenu:Destroy()
testLocalization.Register('sort-test',{
    en={sort_first='Alpha',sort_second='Zulu'},
    ru={sort_first='Zulu',sort_second='Alpha'},
})
testLocalization.SetLanguage('en')
local languageMenu=env.Create()
assert(languageMenu:Register({id='sort.first',title='First',titleKey='sort_first'}))
assert(languageMenu:Register({id='sort.second',title='Second',titleKey='sort_second'}))
local languageList=languageMenu:ListModules()
assert(languageList[1].id=='sort.first' and languageList[2].id=='sort.second')
testLocalization.SetLanguage('ru')
languageList=languageMenu:ListModules()
assert(languageList[1].id=='sort.second' and languageList[2].id=='sort.first',
    'language changes refresh extension order while the menu is closed')
languageMenu:Open()
assert(button('Alpha').y==0 and button('Zulu').y==48, 'reopened launcher uses the current language order')
click('×')
testLocalization.SetLanguage('en')
languageList=languageMenu:ListModules()
assert(languageList[1].id=='sort.first' and languageList[2].id=='sort.second',
    'language changes during close refresh extension order')
advanceTransitions()
languageMenu:Open()
assert(button('Alpha').y==0 and button('Zulu').y==48, 'launcher retains current order after closing')
languageMenu:Destroy()
testLocalization.SetLanguage('ru')
local many=env.Create()
for i=1,8 do assert(many:Register({id='s'..i,title='Section '..i})) end
many:Open()
assert(scrollbarTarget)
scrollbarTarget:ScrollSetTop('Vert',3)
local _,_,scrollTop=scrollbarTarget:GetScrollValues(); assert(scrollTop==3)
scrollbarTarget:ScrollSetTop('Vert',1000)
assert(button('Section 8'))
scrollbarTarget:ScrollPages('Vert',-1)
_,_,scrollTop=scrollbarTarget:GetScrollValues(); assert(scrollTop==1)
many:Destroy(); assert(#escapes==0)
local longMenu=env.Create()
local longToggles={}
for i=1,20 do longToggles[i]={label='Setting '..i,option=option} end
longMenu:Register({id='long',title='Long',toggles=longToggles})
longMenu:Open(); click('Long')
assert(textControl('Setting 1') and not textControl('Setting 20'),'long page initially renders only visible rows')
local pageScroll=scrollbarTarget
local originalScrollbar=scrollbarWidget
assert(pageScroll and pageScroll.IsScrollable and pageScroll:IsScrollable())
local seenSettings={}
for top=0,100 do
    pageScroll:ScrollSetTop('Vert',top)
    for i=1,20 do if textControl('Setting '..i) then seenSettings[i]=true end end
end
for i=1,20 do assert(seenSettings[i], 'every setting must be reachable: '..i) end
pageScroll:ScrollSetTop('Vert',0)
pageScroll:ScrollPages('Vert',1)
assert(not textControl('Setting 1'),'scroll removes rows above the viewport')
assert(scrollbarWidget==originalScrollbar and not originalScrollbar.destroyed,'scrollbar survives scrolling and can retain a drag')
pageScroll=scrollbarTarget; pageScroll:ScrollSetTop('Vert',1000)
assert(textControl('Setting 20'),'last setting is reachable through the scrollbar')
longMenu:Destroy(); assert(next(callbacks)==nil,'scrolling removes all option listeners')
local menuScale={value=125,Get=option.Get}
function menuScale:Set(value) self.value=value end
function menuScale:Save() self.saved=self.value end
local scaleMenu=env.Create(nil,menuScale)
scaleMenu:Register({id='core',title='Scale'})
local function assertBorder(owner,color,thickness)
    local top,bottom,left,right=false,false,false,false
    for _,part in ipairs(controls) do
        if part.parent==owner and part.color==color then
            local w,h=part.Width(),part.Height()
            if w>0 and h>0 then
                local x,y=part.Left()-owner.Left(),part.Top()-owner.Top()
                assert(x>=0 and y>=0 and x+w<=owner.Width() and y+h<=owner.Height(),
                    'border stays inside the scaled bounds')
                assert(part.hitTestDisabled,'borders must not intercept clicks')
                top=top or (y==0 and h==thickness and w>thickness)
                bottom=bottom or (y+h==owner.Height() and h==thickness and w>thickness)
                left=left or (x==0 and w==thickness and h>thickness)
                right=right or (x+w==owner.Width() and w==thickness and h>thickness)
            end
        end
    end
    assert(top and bottom and left and right,'all four outline edges must survive scaling')
end
simulateFloor=true
for _,case in ipairs({{1920,1080,1,125},{1920,1080,1.25,100},{2560,1440,1,100},
    {2560,1440,1,150},{1280,720,0.8,150},{1920,1080,1,110}}) do
    root.Width:Set(case[1]); root.Height:Set(case[2]); pixelScale=case[3]
    menuScale:Set(case[4])
    scaleMenu:Open()
    -- Fit group is launcher 248 + gap 16 + panel 1128 = 1392 wide (Menu.lua:86).
    local fit=math.min((case[1]-24)/1392,(case[2]-24)/1110)
    local factor=case[4]==100 and 0.8 or case[4]==150 and 1.2 or 1
    local expected=math.min(fit,math.min(case[3],fit)*factor)
    assert(math.abs(lastLayoutScale-expected)<0.00001,'group fits screen with UI scale applied once')
    assert(1392*lastLayoutScale<=case[1]-24 and 1110*lastLayoutScale<=case[2]-24,'both panels stay inside screen margins')
    local thickness=math.max(1,math.floor(expected))
    assertBorder(button('Scale'),theme.Colors.border,thickness)
    assertBorder(launcherControl(),theme.Colors.border,thickness)
    local probe=control(root)
    layout(probe):AtLeftTopIn(root,11,13):Width(47):Height(39)
    local paint,resize=theme.Outline(probe,layout,47,39)
    assertBorder(probe,theme.Colors.border,thickness)
    layout(probe):AtLeftTopIn(root,21,34):Width(41):Height(37)
    resize(41,37); paint(theme.Colors.selectedBorder)
    assertBorder(probe,theme.Colors.selectedBorder,thickness)
    probe:Destroy()
    escapes[#escapes]()
    advanceTransitions()
end
simulateFloor=false
scaleMenu:Destroy(); root.Width:Set(1920); root.Height:Set(1080); pixelScale=1
local longConflict='Сочетание уже используется действием «Очень длинное русское название игрового действия для проверки сокращения сообщения без повреждения символов».'
local binding={key='Ctrl-Alt-C',writes=0}
function binding:Get() return self.key end
function binding:FromEvent(event) return event.testKey end
function binding:Validate(key) return key~='Ctrl-X',longConflict end
function binding:Set(key)
    if not self:Validate(key) then return false,longConflict end
    self.key=key; self.writes=self.writes+1; return true
end
local keyed=env.Create(binding)
assert(keyed:Register({id='core',title='Core'}))
keyed:Open()
assert(not focused and not textControl('Применить'),'launcher does not capture keyboard')
click('Core')
assert(textControl('Ctrl') and textControl('Alt') and textControl('C'),'saved combination loads as key caps')
click('Изменить'); assert(focused and keyed:IsKeyCaptureActive())
local nested=false; escapes[#escapes+1]=function() nested=true; table.remove(escapes) end
key(27); assert(nested and focused and textControl('Нажмите сочетание…'),'Escape reaches the topmost nested handler before capture')
assert(textControl('Нажмите сочетание…'))
key(75,nil,'Ctrl-K')
assert(binding.key=='Ctrl-K' and not focused and not keyed:IsKeyCaptureActive() and not textControl('Нажмите сочетание…'),'capture saves immediately and restores navigation')
local notice=assert(textControl('Сохранено'))
assert(notice.needsFrameUpdate)
notice:OnFrame(1.6)
assert(notice.text=='' and not notice.needsFrameUpdate,'saved notice expires')
click('Изменить')
key(88,nil,'Ctrl-X')
assert(binding.key=='Ctrl-K' and focused and textControl('Нажмите сочетание…'),'conflict keeps old binding and allows retry')
local conflict
for _,c in ipairs(controls) do
    if not c.destroyed and c.tooltip==longConflict then conflict=c; break end
end
assert(conflict and conflict.text~=longConflict and string.sub(conflict.text,-3)=='…','long conflict is shortened and full text stays in tooltip')
assert(utf8.len(conflict.text),'shortened Cyrillic message must remain valid UTF-8')
key(27)
assert(not focused and not keyed:IsKeyCaptureActive() and not textControl('Нажмите сочетание…') and #escapes==1,'Escape cancels capture before menu close')
click('Изменить'); key(27); assert(not focused and #escapes==1,'first Escape cancels key capture')
escapes[#escapes](); advanceTransitions(); assert(not focused and #escapes==0,'next Escape closes menu through the UI Escape stack')
keyed:Open(); assert(not focused and #escapes==1); click('Core')
assert(button('Убрать').tooltip=='Убрать сочетание','the compact clear button keeps the full label in its tooltip')
click('Убрать'); assert(binding.key=='' and textControl('Не назначено'))
local writes=binding.writes
click('Убрать'); assert(binding.writes==writes,'disabled clear must not write again')
escapes[#escapes](); advanceTransitions(); assert(#escapes==0 and not focused)
keyed:Open(); click('Core')
click('Изменить'); key(27); click('×'); advanceTransitions(); assert(not focused and #escapes==0)
keyed:Open(); click('Core'); assert(not focused and textControl('Не назначено'),'cleared setting survives reopening')
click('Изменить'); assert(keyed:IsKeyCaptureActive()); keyed:Destroy()
assert(not keyed:IsKeyCaptureActive(),'destroy clears capture state')
assert(not focused and #escapes==0,'menu destruction releases keyboard focus')
local seenInput={}
for _,line in ipairs(inputLogs) do seenInput[line]=true end
assert(seenInput['[Claret][input] capture=on owner=menu_key_capture'] and seenInput['[Claret][input] capture=off owner=menu_key_capture'], 'probe logs explicit key capture lifecycle')
print('PASS: Claret menu deferred UI, singleton, section registration, option persistence, editor discard confirmation, return, Escape and cleanup')
print('PASS: immediate key persistence, capture/retry/Escape, loaded key caps, disabled clear, capture focus cleanup')

-- The separate Hotbuild entry point registers settings without opening its runtime/UI.
local inlineMenu=env.Create()
local embedded,mayLeave,inlineHost,pendingLeave,resizeInline,fitInline
inlineMenu:Register({id='core',title='Small'})
inlineMenu:Register({id='hotbuild',title='Large',inline=function(host,layout)
    inlineHost=host; resizeInline=layout.setHeight; assert(layout.scale>0)
    fitInline=layout.setSize
    embedded=control(host)
    embedded.CanLeave=function(intent,continuation)
        if mayLeave then return true end
        pendingLeave=continuation
        return false
    end
    return embedded
end})
inlineMenu:Open()
local launcher=button('×').parent
-- Only the two registered modules contribute rows.
assert(launcher.Width()==theme.Metrics.launcherWidth and launcher.Height()==112+2*48)
assert(not embedded, 'launcher opens alone')
click('Large')
local panel=inlineHost.parent
-- The wide Hotbuild section keeps the full panel metrics (Menu.lua:446-447).
assert(panel.Width()==theme.Metrics.panelWidth and panel.Height()==theme.Metrics.panelHeight and not panel.hidden)
resizeInline(626); assert(panel.Height()==750, 'inline editor can resize its own panel')
fitInline(224,44)
assert(panel.Width()==272 and panel.Height()==168 and inlineHost.Width()==224 and inlineHost.Height()==44,
    'compact window and inline host fit a single navigation row')
fitInline(624,300)
assert(panel.Width()==672 and panel.Height()==424 and inlineHost.Width()==624 and inlineHost.Height()==300,
    'window and inline host grow together for a taller settings page')
fitInline(624,300,{split=232,left=44,right=300})
local leftBody,rightBody
for _,item in ipairs(controls) do
    if item.parent==panel and item.y==100 and item.HandleEvent then
        if item.x==0 then leftBody=item end
        if item.x==256 then rightBody=item end
    end
end
assert(panel.hitTestDisabled and leftBody and rightBody and leftBody.Height()==68 and rightBody.Height()==324,
    'only the visible parts of independently sized columns catch input')
local decoratedFrames={}
for _,item in ipairs(controls) do
    if item.texture and item.texture:find('panel%-shadow') and item.parent.parent==panel and not item.parent.hidden then
        decoratedFrames[item.parent]=true
    end
end
local decoratedCount=0
for frame in pairs(decoratedFrames) do
    assert(frame.hitTestDisabled, 'column decoration must pass pointer input through')
    decoratedCount=decoratedCount+1
end
assert(decoratedCount==2, 'both columns retain themed shadows while expanded')
fitInline(224,44)
assert(leftBody.hidden and rightBody.hidden and not panel.hitTestDisabled,
    'collapsing restores the regular rectangular panel')
mayLeave=false; click('Small'); assert(not embedded.destroyed)
local cancelNavigation=pendingLeave; assert(cancelNavigation); cancelNavigation(false)
click('Small'); local saveNavigation=pendingLeave; assert(saveNavigation)
saveNavigation(true)
-- 'Small' is the core section, which uses the compact panel metrics (Menu.lua:446-447).
assert(embedded.destroyed and panel.Width()==theme.Metrics.corePanelWidth and panel.Height()==theme.Metrics.corePanelHeight)
fitInline(624,300)
assert(panel.Width()==theme.Metrics.corePanelWidth and panel.Height()==theme.Metrics.corePanelHeight,
    'a stale page layout callback cannot resize the new page')
click('Large'); assert(embedded and not embedded.destroyed)
mayLeave=false
local panelClose
for _,c in ipairs(controls) do
    if not c.destroyed and c.text=='×' and c.parent.parent==panel then panelClose=c.parent end
end
assert(panelClose); panelClose:HandleEvent({Type='ButtonPress'})
assert(not embedded.destroyed); pendingLeave(false)
panelClose:HandleEvent({Type='ButtonPress'}); pendingLeave(true)
assert(embedded.destroyed and panel.hidden and not launcher.hidden)
click('Large'); assert(embedded and not embedded.destroyed)
mayLeave=true; click('×'); advanceTransitions(); assert(embedded.destroyed)
inlineMenu:Destroy()
print('PASS: launcher, fixed panel and guarded navigation/independent close')
local mixedMenu=env.Create()
local mixedEditor,mixedHost,mixedOpens
mixedOpens=0
mixedMenu:Register({id='mixed',title='Mixed',toggles=longToggles,inline=function(host)
    mixedHost=host; mixedOpens=mixedOpens+1; mixedEditor=control(host)
    mixedEditor.CanLeave=function() assert(not mixedHost.hidden,'leave confirmation must be visible'); return true end
    return mixedEditor
end})
mixedMenu:Register({id='next',title='Next'})
mixedMenu:Open(); click('Mixed')
local mixedScroll=scrollbarTarget
assert(mixedHost.hidden and not mixedEditor.destroyed and mixedOpens==1,'offscreen inline editor is retained and hidden')
mixedScroll:ScrollSetTop('Vert',1000)
assert(not mixedHost.hidden and not mixedEditor.destroyed and mixedOpens==1,'scroll reveals the same inline editor')
mixedScroll:ScrollSetTop('Vert',0)
assert(mixedHost.hidden and not mixedEditor.destroyed and mixedOpens==1,'scrolling back preserves editor state')
click('Next'); assert(mixedEditor.destroyed,'switching section reveals and then destroys retained editor')
mixedMenu:Destroy()
print('PASS: mixed simple and inline content scroll without recreating editor')
local lateMenu=env.Create()
local lateEditor,lateContinuation,targetOpens,targetText
targetOpens=0
assert(lateMenu:Register({id='core',title='Core'}))
assert(lateMenu:RegisterOfficial({id='claret.ui',title='UI',inline=function(host)
    lateEditor=control(host)
    lateEditor.CanLeave=function(_,continuation) lateContinuation=continuation; return false end
    return lateEditor
end}))
assert(lateMenu:RegisterModule({id='sample.target',title='Zulu target',inline=function(host)
    targetOpens=targetOpens+1
    targetText=control(host,'Target page')
    return targetText
end}))
lateMenu:Open('missing.module')
assert(not textControl('Target page'), 'missing remembered module returns to the launcher')
click('UI'); assert(lateEditor and not lateEditor.destroyed, 'official module opens')
click('Zulu target'); assert(lateContinuation and targetOpens==0, 'navigation waits for the draft')
local previousEditor=lateEditor
local currentLauncher=launcherControl()
scrollbarTarget=nil
for i=1,5 do
    assert(lateMenu:RegisterModule({id='late.'..i,title='Alpha '..i}))
end
assert(not previousEditor.destroyed and targetOpens==0, 'late registration preserves the active draft')
assert(scrollbarTarget and scrollbarTarget.parent==currentLauncher,
    'late insertion creates a scrollbar owned by the current launcher')
local menuState
for index=1,32 do
    local name,value=debug.getupvalue(scrollbarTarget.ScrollSetTop,index)
    if name=='state' then menuState=value; break end
    if not name then break end
end
assert(menuState and menuState.Render, 'navigation closure exposes the active menu state')
local checked={}
local function checkUpvalues(fn)
    if type(fn)~='function' or checked[fn] then return end
    checked[fn]=true
    local count=0
    while true do
        local name,value=debug.getupvalue(fn,count+1)
        if not name then break end
        count=count+1
        if type(value)=='function' then checkUpvalues(value) end
    end
    assert(count<=32, 'menu closure exceeds the LuaPlus upvalue limit: '..count
        ..' at line '..tostring(debug.getinfo(fn,'S').linedefined))
end
checkUpvalues(menuState.Render)
checkUpvalues(menuState.RenderNavigation)
checkUpvalues(menuState.CheckGeometry)
lateContinuation(true)
assert(previousEditor.destroyed and targetOpens==1 and targetText and not targetText.destroyed,
    'pending navigation resolves the target by ID after reordering')
click('×'); advanceTransitions(); assert(targetText.destroyed, 'simple inline page closes without a custom RequestClose')
lateMenu:Open()
assert(targetOpens==2 and targetText and not targetText.destroyed, 'reopening restores the selected module ID')
lateMenu:Destroy()
print('PASS: missing selection, late registration, guarded ID navigation and reopen')
local duringMount=env.Create()
local mountOpens=0
assert(duringMount:RegisterModule({id='restore.page',title='Restore page',inline=function(host)
    mountOpens=mountOpens+1
    if mountOpens==2 then
        assert(duringMount:RegisterModule({id='restore.late',title='Registered during mount'}))
    end
    return control(host)
end}))
duringMount:Open(); click('Restore page'); click('×'); advanceTransitions()
duringMount:Open()
assert(mountOpens==2 and button('Registered during mount'),
    'registration during remembered page mount updates the launcher')
duringMount:Destroy()
local warnings={}
local previousWarn=env.WARN
env.WARN=function(message) warnings[#warnings+1]=message end
local faultMenu=env.Create()
local cleanupRuns,closeRuns=0,0
assert(faultMenu:RegisterModule({id='fault.mount',title='Broken page',inline=function(host,layout)
    layout.setSize(224,44)
    control(host)
    error('mount failure')
end,onMenuClosed=function() error('close failure') end}))
assert(faultMenu:RegisterModule({id='fault.cleanup',title='Cleanup page',inline=function(host)
    local child=control(host)
    child.OnDestroy=function() cleanupRuns=cleanupRuns+1; error('cleanup failure') end
    return child
end}))
assert(faultMenu:RegisterModule({id='fault.good',title='Working page',onMenuClosed=function()
    closeRuns=closeRuns+1
    faultMenu:RegisterModule({id='fault.added',title='Aardvark'})
end}))
faultMenu:Open(); click('Broken page')
assert(#warnings>0, 'failed page mount is reported')
click('Cleanup page'); click('Working page')
assert(cleanupRuns==1, 'cleanup exception is isolated while changing pages')
click('×'); advanceTransitions()
assert(closeRuns==1, 'one failing close callback must not prevent other callbacks')
faultMenu:Open(); assert(button('Working page'), 'menu reopens after component failures')
faultMenu:Destroy()
local syncMenu=env.Create()
local syncEditor,allowSync
assert(syncMenu:RegisterModule({id='sync.source',title='Draft page',inline=function(host)
    syncEditor=control(host)
    syncEditor.CanLeave=function(_,continuation)
        continuation(true)
        if not allowSync then error('failure after approval') end
    end
    return syncEditor
end}))
assert(syncMenu:RegisterModule({id='sync.target',title='Destination'}))
syncMenu:Open(); click('Draft page'); click('Destination')
assert(not syncEditor.destroyed, 'synchronous approval followed by an error must preserve the draft')
allowSync=true; click('Destination')
assert(syncEditor.destroyed, 'the same editor can recover and permit a later transition')
syncMenu:Destroy()
local draftMenu=env.Create()
local retainedDraft,allowDraft,failLabel
assert(draftMenu:RegisterModule({id='draft.source',title='Draft mixed',selectors={{
    label='Choice',option=option,values={{id=true,label='Yes'}},
    getLabel=function() if failLabel then error('label failure') end; return 'Yes' end,
}},inline=function(host)
    retainedDraft=control(host)
    retainedDraft.CanLeave=function(_,continuation) allowDraft=continuation; return false end
    return retainedDraft
end}))
assert(draftMenu:RegisterModule({id='draft.target',title='Draft destination'}))
draftMenu:Open(); click('Draft mixed')
failLabel=true; testLocalization.SetLanguage('en')
assert(retainedDraft and not retainedDraft.destroyed, 'render failure on language change preserves the existing draft')
failLabel=false; click('Draft destination')
assert(allowDraft and not retainedDraft.destroyed, 'preserved draft still guards navigation')
allowDraft(true); assert(retainedDraft.destroyed, 'approved navigation releases the preserved draft')
draftMenu:Destroy(); testLocalization.SetLanguage('ru')
local actionMenu=env.Create()
local actionChild
assert(actionMenu:RegisterModule({id='action.source',title='Action source',actions={{
    label='Open bad action',open=function(host)
        actionChild=control(host)
        error('action mount failure')
    end,
}}}))
assert(actionMenu:RegisterModule({id='action.target',title='Action target'}))
actionMenu:Open(); click('Action source'); click('Open bad action')
assert(actionChild and actionChild.destroyed, 'failed action mount destroys partially created children')
click('Action target'); actionMenu:Destroy()
local malformed=env.Create()
assert(malformed:Register({id='legacy.bad',title='Malformed legacy',toggles=true}))
assert(malformed:Register({id='legacy.good',title='Good legacy'}))
malformed:Open(); click('Malformed legacy')
click('×'); advanceTransitions()
malformed:Open()
assert(button('Good legacy'), 'failed legacy page does not poison the next menu open')
malformed:Destroy()
local brokenBinding=env.Create()
local unbound=0
local brokenOption={Get=function() return true end,Set=function() end,Save=function() end,
    OnChanged={Add=function() error('subscribe failed after side effect') end,
        Remove=function() unbound=unbound+1 end}}
assert(brokenBinding:RegisterModule({id='bad.binding',title='Broken binding',
    toggles={{label='Broken',option=brokenOption}}}))
brokenBinding:Open(); click('Broken binding')
assert(unbound==1, 'a failed option subscription is removed during page rollback')
brokenBinding:Destroy()
local failedPage=env.Create()
local failedAttempts=0
assert(failedPage:RegisterModule({id='failed.mount',title='Failed mount',inline=function()
    failedAttempts=failedAttempts+1
    error('mount failure')
end}))
failedPage:Open(); click('Failed mount'); click('×'); advanceTransitions()
failedPage:Open()
assert(failedAttempts==1, 'failed inline page is not automatically restored on reopen')
failedPage:Destroy()
local function actionFixture(settings)
    local actionMenu=env.Create()
    local state={attempts=0,destroys=0,mode='refuse',
        reenterMount=settings and settings.reenterMount,destroyDuringMount=settings and settings.destroyDuringMount,
        destroyAfterHandler=settings and settings.destroyAfterHandler,throwAfterHandler=settings and settings.throwAfterHandler}
    assert(actionMenu:RegisterModule({id='guard.source',title='Guard source',actions={{
        label='Guarded action',open=function(host)
            if state.reenterMount then
                actionMenu:Toggle()
                escapes[#escapes]()
                click('Guard target')
            end
            if state.destroyDuringMount then actionMenu:Destroy() end
            local child=control(host)
            state.child=child
            local handler=function() child.RequestClose() end
            escapes[#escapes+1]=handler
            child.OnDestroy=function(self)
                assert(self==child, 'chained destroy receives the child')
                state.destroys=state.destroys+1
                assert(escapes[#escapes]==handler, 'action Escape handler is unwound before the shell')
                table.remove(escapes)
                if state.reenter then actionMenu:Toggle() end
                if state.destroyThrows then error('action destroy failure') end
            end
            child.CanLeave=function() error('actions must use RequestClose') end
            child.RequestClose=function()
                state.attempts=state.attempts+1
                if state.reenterClose then actionMenu:Toggle() end
                if state.mode=='destroy' or state.mode=='destroyThenThrow' then child:Destroy() end
                if state.mode=='destroyThenThrow' then error('close failed after destruction') end
            end
            if state.destroyAfterHandler then
                actionMenu:Destroy()
                assert(#escapes==2, 'shell destruction waits until the in-flight child can unwind its Escape handler')
                if state.throwAfterHandler then error('factory failure after teardown request') end
            end
            return child
        end,
    }}}))
    assert(actionMenu:RegisterModule({id='guard.target',title='Guard target',
        toggles={{label='Destination content',option=option}},
        accessory={open=function(host) return control(host) end}}))
    actionMenu:Open(); click('Guard source'); click('Guarded action')
    return actionMenu,state
end
local guarded,guard=actionFixture()
click('×')
assert(guard.attempts==1 and not guard.child.destroyed and guarded:IsOpen(), 'launcher close honors action refusal')
guarded:Toggle()
assert(guard.attempts==2 and not guard.child.destroyed and guarded:IsOpen(), 'menu toggle honors action refusal')
click('Guard target')
assert(guard.attempts==3 and not guard.child.destroyed, 'section switch honors action refusal')
click('⚙')
assert(guard.attempts==4 and not guard.child.destroyed, 'another action honors the active action refusal')
local actionPanel=guard.child.parent.parent
local actionPanelClose
for _,c in ipairs(controls) do
    if not c.destroyed and c.text=='×' and c.parent.parent==actionPanel then actionPanelClose=c.parent end
end
assert(actionPanelClose, 'action panel has a close button')
actionPanelClose:HandleEvent({Type='ButtonPress'})
assert(guard.attempts==5 and not guard.child.destroyed, 'panel close honors action refusal')
guard.reenter=true
guard.child:Destroy()
assert(guarded:IsOpen() and guard.destroys==1 and not textControl('Destination content'),
    'deferred destruction and reentry do not replay a stale shell action')
click('Guard target')
assert(textControl('Destination content'), 'the user can retry the intended section after deferred close')
guarded:Destroy()
local syncAction,syncActionState=actionFixture()
syncActionState.mode='destroy'; syncActionState.reenterClose=true
click('×')
assert(syncActionState.attempts==1 and syncActionState.child.destroyed, 'synchronous action close is single-flight')
click('Guard target')
assert(not textControl('Destination content'), 'navigation cannot render a destination during close animation')
advanceTransitions()
assert(not syncAction:IsOpen(), 'a second navigation cannot interrupt shell close animation')
syncAction:Destroy()
local throwingAction,throwingState=actionFixture()
throwingState.mode='destroyThenThrow'
click('×'); advanceTransitions()
assert(throwingAction:IsOpen() and throwingState.child.destroyed, 'throw after destruction keeps the shell open')
click('×'); advanceTransitions()
assert(not throwingAction:IsOpen(), 'the shell can be closed after a destroyed action throws')
throwingAction:Destroy()
local missingClose,missingState=actionFixture()
missingState.child.RequestClose=nil
click('×'); advanceTransitions()
assert(missingClose:IsOpen() and not missingState.child.destroyed, 'missing RequestClose fails closed')
missingClose:Destroy()
local forcedAction,forcedState=actionFixture()
forcedState.reenter=true
forcedAction:Destroy()
assert(forcedState.child.destroyed and forcedState.destroys==1 and #escapes==0,
    'forced teardown destroys the action before popping the shell Escape handler')
local faultyCleanup,faultyState=actionFixture()
faultyState.destroyThrows=true
faultyCleanup:Destroy()
assert(faultyState.destroys==1 and #escapes==0, 'a throwing prior action destroy handler does not abort shell cleanup')
local throwingDestroy,throwingDestroyState=actionFixture()
local originalDestroy=throwingDestroyState.child.Destroy
throwingDestroyState.child.Destroy=function(self)
    if self.destroyed then return end
    originalDestroy(self)
    error('destroy failed after teardown')
end
throwingDestroy:Destroy()
assert(throwingDestroyState.child.destroyed and #escapes==0, 'a one-time child Destroy failure does not abort forced shell teardown')
local mounting,mountingState=actionFixture({reenterMount=true})
advanceTransitions()
assert(mounting:IsOpen() and not mountingState.child.destroyed and not textControl('Destination content'),
    'toggle, Escape and navigation cannot close the shell during action creation')
mounting:Destroy()
local aborted,abortedState=actionFixture({destroyDuringMount=true})
assert(not aborted:IsOpen() and abortedState.child.destroyed and #escapes==0,
    'a child returned after forced teardown is not published and is cleaned up')
aborted:Destroy()
local afterHandler,afterHandlerState=actionFixture({destroyAfterHandler=true})
assert(not afterHandler:IsOpen() and afterHandlerState.child.destroyed and #escapes==0,
    'teardown requested after action Escape registration unwinds child before shell')
local failedAfterHandler,failedAfterState=actionFixture({destroyAfterHandler=true,throwAfterHandler=true})
assert(not failedAfterHandler:IsOpen() and failedAfterState.child.destroyed and #escapes==0,
    'a throwing factory still unwinds the partial host before shell teardown')
local poison=setmetatable({}, {__tostring=function() error('hostile error formatting') end})
local poisonMenu=env.Create()
local failedChild,cleanupChild,poisonClosed
poisonClosed=0
assert(poisonMenu:RegisterModule({id='poison.inline',title='Poison inline',inline=function(host)
    failedChild=control(host)
    error(poison)
end,onMenuClosed=function() poisonClosed=poisonClosed+1 end}))
assert(poisonMenu:RegisterModule({id='poison.cleanup',title='Poison cleanup',inline=function(host)
    cleanupChild=control(host)
    cleanupChild.OnDestroy=function() error(poison) end
    return cleanupChild
end}))
assert(poisonMenu:RegisterModule({id='poison.render',title='Poison render',selectors={{
    option=option,values={{id=true,label='Yes'}},getLabel=function() error(poison) end,
}}}))
assert(poisonMenu:RegisterModule({id='poison.action',title='Poison action',actions={{
    label='Open poison action',open=function(host)
        local child=control(host)
        child.OnDestroy=function() error(poison) end
        error(poison)
    end,
}}}))
assert(poisonMenu:RegisterModule({id='poison.good',title='Poison safe'}))
poisonMenu:Open(); click('Poison inline')
assert(failedChild.destroyed, 'hostile inline error still destroys partially created controls')
click('Poison cleanup'); click('Poison safe')
assert(cleanupChild.destroyed, 'hostile destroy error cannot stop navigation cleanup')
click('Poison render'); click('Poison safe')
click('Poison action'); click('Open poison action'); click('Poison safe')
click('×'); advanceTransitions()
assert(poisonClosed==1 and #escapes==0, 'hostile errors cannot interrupt shell teardown and close hooks')
poisonMenu:Destroy()
local unbindMenu=env.Create()
local poisonListener,unbindClosed
unbindClosed=0
local poisonOption={Get=function() return true end,Set=function() end,Save=function() end,
    OnChanged={Add=function(_,callback) poisonListener=callback end,Remove=function()
        poisonListener=nil
        error(poison)
    end}}
assert(unbindMenu:RegisterModule({id='poison.unbind',title='Poison unbind',
    toggles={{label='Poison toggle',option=poisonOption}},onMenuClosed=function() unbindClosed=unbindClosed+1 end}))
unbindMenu:Open(); click('Poison unbind'); click('×'); advanceTransitions()
assert(not poisonListener and unbindClosed==1 and #escapes==0, 'hostile unbind error does not abort remaining teardown')
unbindMenu:Destroy()
env.WARN=previousWarn
print('PASS: page creation, cleanup and close-callback failures are isolated')
local definitions, feature, posts = {}, nil, {}
local navPages, runtimeCreated, deferred, menuOpen, refreshes
refreshes=0
local addonEnv=setmetatable({
    LOG=function() end,
    math={}, -- FAF LuaPlus does not expose math.huge.
    ForkThread=function(fn) deferred=coroutine.create(fn); assert(coroutine.resume(deferred)) end,
    WaitFrames=function(n) assert(n==2); coroutine.yield() end,
    ReUI={Require=function() end, Options={Mods={ClaretHotbuild={enabled=option}}},
        ClaretCore={Localization=testLocalization,RegisterFeature=function(id,start,value) feature={id=id,start=start,value=value}; return true end,
            RegisterSettingsSection=function(value) definitions[#definitions+1]=value; return true end,
            IsMenuOpen=function() return menuOpen end},
        Core={Hook=function() end,OnPostCreateUI=function(fn) posts[#posts+1]=fn end}},
    import=function(path)
        if path=='/mods/ClaretHotbuild/modules/LocalizationStrings.lua' then return {Strings=testLocalization.Tables.hotbuild} end
        if path=='/mods/ClaretHotbuild/modules/Runtime.lua' then
            return {Create=function()
                runtimeCreated=true
                return {
                    active=true, RefreshKeys=function() refreshes=refreshes+1 end,
                    OpenKeyboardEditor=function(self,host,layout) return {kind='keyboard',host=host,scale=layout.scale} end,
                    OpenEditor=function(self,host,layout) return {kind='hotbuild',host=host,scale=layout.scale} end,
                    OpenContextEditor=function(self,host,layout) return {kind='contexts',host=host,scale=layout.scale} end,
                }
            end}
        end
        if path=='/mods/ClaretHotbuild/modules/BuildKeyLabels.lua' then return {} end
        if path=='/mods/ClaretHotbuild/modules/CtrlInput.lua' then return {Install=function() end} end
        if path=='/mods/ClaretHotbuild/modules/OpenPerf.lua' then return {Start=function() return nil end} end
        if path=='/mods/ClaretCore/modules/OfficialModules.lua' then return {
            RegisterHotbuildFeature=function(start,value) feature={id='claret.hotbuild',start=start,value=value}; return true end,
            RegisterHotbuild=function(value) definitions[#definitions+1]=value; return true end,
        } end
        assert(path=='/mods/ClaretHotbuild/modules/Navigator.lua')
        return {Create=function(parent,layout,pages) navPages=pages; return {parent=parent,scale=layout.scale,pages=pages} end}
    end,
},{__index=_G})
addonEnv.SavePreferences=function() end
assert(loadfile('../mods/ClaretHotbuild/Main.lua','t',addonEnv))()
addonEnv.Main(false)
assert(feature.id=='hotbuild' and feature.value and feature.value.Get and feature.value.Get()==true and #posts==1)
assert(#definitions==1, 'Hotbuild must register one navigable settings section')
local byId={}
for _,definition in ipairs(definitions) do byId[definition.id]=definition end
assert(byId.hotbuild and byId.hotbuild.toggles==nil)
assert(type(byId.hotbuild.inline)=='function' and byId.hotbuild.actions==nil)
assert(not byId.hotbuild_context, 'subpages belong inside the Hotbuild section')
assert(not runtimeCreated, 'Hotbuild runtime remains deferred until the menu opens')
local host={}
local wrapper=byId.hotbuild.inline(host,{scale=0.8})
assert(runtimeCreated and wrapper.parent==host and wrapper.scale==0.8 and table.getn(navPages)==3)
byId.hotbuild.onMenuClosed(); assert(refreshes==0); assert(coroutine.resume(deferred)); assert(refreshes==1,'refresh follows frame delay')
byId.hotbuild.onMenuClosed(); menuOpen=true; assert(coroutine.resume(deferred)); assert(refreshes==1,'reopened menu cancels delayed refresh'); menuOpen=false
assert(navPages[1].id=='keyboard' and navPages[2].id=='hotbuild' and navPages[3].id=='contexts'
    and table.getn(navPages)==3)
assert(navPages[1].open(host,{scale=0.6}).kind=='keyboard')
assert(navPages[2].open(host,{scale=0.6}).kind=='hotbuild')
assert(navPages[3].open(host,{scale=0.6}).kind=='contexts')
definitions={}; feature=nil
addonEnv.ReUI.ClaretCore.HasCapability=function(name) return name=='module_registry_v1' end
addonEnv.Main(false)
assert(feature and feature.id=='claret.hotbuild' and #definitions==1,
    'Hotbuild uses its official feature and module routes with modern Core')
print('PASS: standalone Hotbuild registers one navigable settings section before UI creation')


-- Do not infer native pixel rendering from the fit arithmetic above: mount
-- an editor, resize the same native-style root and exercise its leave guard.
;(function()
    responsiveLayout,simulateFloor=true,true
    pixelScale=1.25;root.Width:Set(1920);root.Height:Set(1080)
    root.Left:Set(80);root.Top:Set(45)
    local shell=env.Create()
    local mounted,text,canLeave,leaveCallback,closed
    local initialSaves=saved
    shell:Register({id='core',title='CoreResize',inline=function(host)
        assert(not mounted,'resize must not remount the active editor')
        mounted=control(host);text=control(mounted,'unsaved draft')
        mounted.CanLeave=function(intent,continuation)
            canLeave=(canLeave or 0)+1;leaveCallback=continuation;return false
        end
        return mounted
    end,onMenuClosed=function() closed=true end})
    shell:Open('core')
    local launcher=launcherControl();local group=launcher.parent;local owner=group.parent
    local buttons={}
    for _,c in controls:Live() do if c.text=='×' and not c.destroyed then table.insert(buttons,c.parent) end end
    assert(#buttons==2 and text.text=='unsaved draft','both host close controls and draft are mounted')
    local function frames(n)
        for i=1,n do
            if owner.needsFrameUpdate and owner.OnFrame then owner:OnFrame(.02) end
            if group.needsFrameUpdate and group.OnFrame then group:OnFrame(.02) end
        end
    end
    local function inside(c)
        return c.Left()>=root.Left() and c.Top()>=root.Top() and c.Left()+c.Width()<=root.Left()+root.Width()
            and c.Top()+c.Height()<=root.Top()+root.Height()
    end
    frames(12)
    local beforeX,beforeY=buttons[1].Left(),buttons[1].Top()
    assert(inside(buttons[1]) and inside(buttons[2]),'large screen healthy')
    escapes[#escapes]();assert(canLeave==1 and leaveCallback and not closed,'dirty edit refuses closing')
    root.Width:Set(1280);root.Height:Set(720);frames(120)
    assert(inside(buttons[1]) and inside(buttons[2]),'same open menu must return both close controls to the new viewport')
    assert(mounted and not mounted.destroyed and text.text=='unsaved draft' and saved==initialSaves and canLeave==1 and not closed,
        'fitting must not save, discard, close or reopen the dirty editor')
    -- Dismissing an already-open confirmation still revokes the original
    -- navigation intent and keeps the same mounted object.
    leaveCallback(false);assert(shell:IsOpen() and not closed and not mounted.destroyed)
    local expected=math.min((1280-24)/1392,(720-24)/1110)
    assert(math.abs(lastLayoutScale-expected)<.00001)
    local label=buttons[1].children[#buttons[1].children]
    local firstFont=label.fontSize
    pixelScale=1;frames(30)
    assert(label.fontSize>firstFont,'text ratio updates when fit cap is unchanged but pixel scale changes')
    root.Width:Set(1920);root.Height:Set(1080);pixelScale=1.25;frames(30)
    assert(buttons[1].Left()==beforeX and buttons[1].Top()==beforeY and not mounted.destroyed and saved==initialSaves)
    escapes[#escapes]();assert(canLeave==2);leaveCallback(true);frames(16)
    assert(mounted.destroyed and closed and not shell:IsOpen() and not owner.needsFrameUpdate,
        'only explicit confirmation closes the window and retires its geometry observer')
    shell:Destroy()

    -- A six-module launcher has the same close/drag behavior. Physical
    -- callbacks from a previous drag or previous root must not own this one.
    local many=env.Create()
    for i=1,6 do many:Register({id='module'..i,title='Module '..i}) end
    many:Open();local bar=launcherControl();local g=bar.parent;local selfRoot=g.parent
    if g.OnFrame then g:OnFrame(.3) end
    local h
    for _,c in controls:Live() do if c.parent==bar and c.HandleEvent and c.Height()==math.floor(96*lastLayoutScale) then h=c end end
    assert(h,'launcher has real drag header')
    local function press()
        local x,y=h.Left()+1,h.Top()+1
        h:HandleEvent({Type='ButtonPress',KeyCode='LBUTTON',Modifiers={Left=true},MouseX=x,MouseY=y})
        assert(postedDrag and not postedDrag.destroyed)
        return postedDrag,x,y
    end
    local old,x,y=press()
    root.Width:Set(1280);root.Height:Set(720);old:OnMove(x+180,y+200)
    assert(old.destroyed and inside(bar),
        'native move immediately after viewport change retires capture instead of using old coordinates')
    local current,x2,y2=press();local originX,originY=bar.Left(),bar.Top()
    old:OnCancel();old:OnMove(x+300,y+300)
    assert(not current.destroyed and bar.Left()==originX and bar.Top()==originY)
    -- Native group layout and per-window memory are conservative around the
    -- one-pixel Floor rounding of a logical offset.
    current:OnMove(x2+10,y2+4)
    assert(math.abs(bar.Left()-originX-10)<=1 and math.abs(bar.Top()-originY-4)<=1)
    root.Width:Set(0);selfRoot:OnFrame(.2);assert(current.destroyed)
    root.Width:Set(1280);selfRoot:OnFrame(.2);owner:OnFrame(.2)
    assert(inside(bar) and many:IsOpen() and saved==initialSaves,
        'minimize/restore and a retired root callback preserve the new menu')
    root.Width:Set(1920);root.Height:Set(1080);selfRoot:OnFrame(.2)
    local far,fx,fy=press();far:OnMove(fx+900,fy);far:OnRelease(fx+900,fy)
    local farX,farY=bar.Left(),bar.Top()
    root.Width:Set(720);root.Height:Set(480);selfRoot:OnFrame(.2)
    assert(inside(bar) and bar.Left()<farX,'an off-center preferred offset fits the small frame')
    root.Width:Set(1920);root.Height:Set(1080);selfRoot:OnFrame(.2)
    assert(math.abs(bar.Left()-farX)<=1 and math.abs(bar.Top()-farY)<=1,
        'fitting a small screen must not replace the previously dragged large-screen preference')
    many:Destroy();assert(not selfRoot.needsFrameUpdate)
    responsiveLayout,simulateFloor=false,false
end)()
print('PASS: open Core shell refits without replacing mounted dirty content')
