-- Session-owned Claret settings. Registration creates no Maui controls.
local function ReportFailure(message, err)
    pcall(function() WARN('[Claret] '..message..': '..tostring(err)) end)
end

-- 125% is the original fitted size; 100% still reduces it on a small screen.
local function WindowScale(width, height, pixel, percent, groupWidth, groupHeight)
    local fit=math.min(math.max(1,width-24)/groupWidth,math.max(1,height-24)/groupHeight)
    return math.min(fit,math.min(pixel,fit)*(percent/125))
end

local function SafeTitle(registry, section)
    local title
    local ok, err=pcall(function() title=registry:Title(section.id) end)
    if ok and type(title)=='string' and title~='' then return title end
    if type(section.title)=='string' and section.title~='' then
        return section.title,ok and 'empty or invalid title' or err
    end
    if type(section.id)=='string' and section.id~='' then
        return section.id,ok and 'empty or invalid title' or err
    end
    return '?',ok and 'empty or invalid title' or err
end

local function FallbackTitle(value, capacity, forceShorten)
    if capacity<=0 then return '' end
    local cursor,count=1,0
    local length=string.len(value)
    while cursor<=length and count<capacity do
        cursor=cursor+1
        while cursor<=length and string.byte(value,cursor)>=128 and string.byte(value,cursor)<192 do
            cursor=cursor+1
        end
        count=count+1
    end
    if cursor>length and not forceShorten then return value end
    if capacity==1 then return '…' end
    local limit=capacity-1
    if cursor>length then limit=math.min(limit,math.max(0,count-1)) end
    if limit==0 then return '…' end
    cursor,count=1,0
    while cursor<=length and count<limit do
        cursor=cursor+1
        while cursor<=length and string.byte(value,cursor)>=128 and string.byte(value,cursor)<192 do
            cursor=cursor+1
        end
        count=count+1
    end
    return string.sub(value,1,cursor-1)..'…'
end

local function MeasureTitle(label, value)
    local width
    local ok,err=pcall(function() width=label:GetStringAdvance(value) end)
    if not ok then return nil,err end
    if type(width)~='number' or width<0 or width-width~=0 then return nil,'invalid text advance' end
    return width
end

local function TruncateTitle(label, fullTitle, available, capacity)
    if available<=0 then return '',nil end
    local width,err=MeasureTitle(label,fullTitle)
    if width==nil then return FallbackTitle(fullTitle,capacity),err end
    if width<=available then return fullTitle end
    local shown=fullTitle
    for attempt=1,24 do
        if string.len(shown)==0 then break end
        local finish=string.len(shown)
        while finish>1 and string.byte(shown,finish)>=128 and string.byte(shown,finish)<192 do finish=finish-1 end
        shown=string.sub(shown,1,finish-1)
        local candidate=shown..'…'
        width,err=MeasureTitle(label,candidate)
        if width==nil then return FallbackTitle(fullTitle,capacity,true),err end
        if width<=available then return candidate end
    end
    if string.len(shown)==0 then return '' end
    return FallbackTitle(fullTitle,capacity,true)
end

function TraceInput(enabled,owner)
    local options=ReUI.Options and ReUI.Options.Mods and ReUI.Options.Mods['ClaretCore']
    local probe=options and options.probeEnabled
    if probe and probe:Get() then LOG('[Claret][input] capture='..(enabled and 'on' or 'off')..' owner='..owner) end
end
function Create(keyBinding, scaleOption, publicLocalization)
    local sections, sectionCount, sectionIds = {}, 0, {}
    local Localization = import('/mods/ClaretCore/modules/Localization.lua').Localization
    local registry = import('/mods/ClaretCore/modules/ModuleRegistry.lua').Create(Localization, function(message)
        WARN('[Claret] '..message)
    end, publicLocalization)
    local window, editor, disposed
    local refreshNavigation
    local actionMounting, pendingDispose, finalized
    local moduleListeners = {}
    local memory={launcher={x=0,y=0},panel={x=0,y=0}}
    local menu = {}
    local capturing = false
    local function FinishDestroy()
        if finalized then return end
        finalized=true
        pendingDispose=false
        if window then
            local current=window
            local ok,err=pcall(function() current:Destroy() end)
            if not ok then
                ReportFailure('Menu destruction failed',err)
                if window==current then window=nil end
            end
        end
        Localization.Unsubscribe(menu)
        registry:Destroy()
        moduleListeners={}
        sections,sectionCount,sectionIds={},0,{}
    end
    local function RefreshSections()
        local ordered, length=registry:List()
        local nextSections, seen = {}, {}
        local count, rejected = 0, 0
        for index=1,length do
            local entry=ordered[index]
            local definition=type(entry)=='table' and entry.definition
            local id=type(definition)=='table' and definition.id
            local valid=type(id)=='string' and id~='' and type(definition.title)=='string'
                and definition.title~='' and not seen[id] and registry:Get(id)==entry
            if valid then
                seen[id]=true
                definition._claretGroup=entry.kind
                count=count+1
                nextSections[count]=definition
            else
                rejected=rejected+1
                if rejected<=3 then
                    pcall(function() WARN('[Claret] Invalid module list entry at index '..tostring(index)) end)
                end
            end
        end
        if rejected>0 then
            pcall(function() WARN('[Claret] Module list rejected '..tostring(rejected)..' entries; accepted '..tostring(count)) end)
        end
        sections,sectionCount,sectionIds=nextSections,count,seen
        if refreshNavigation then refreshNavigation(sections,sectionCount) end
    end
    Localization.Subscribe(menu,function()
        if not window and not disposed then RefreshSections() end
    end)
    registry:OnChanged(function()
        RefreshSections()
        local pending={}
        for owner,callback in pairs(moduleListeners) do table.insert(pending,{owner,callback}) end
        for _,entry in ipairs(pending) do
            if moduleListeners[entry[1]]==entry[2] then
                local ok,err=pcall(entry[2])
                if not ok then ReportFailure('Module event failed',err) end
            end
        end
    end)
    function menu:Register(definition)
        if disposed then return false, 'Claret session is disposed' end
        if type(definition)=='table' and definition.id=='core' then return registry:RegisterCore(definition) end
        return registry:RegisterLegacy(definition)
    end
    function menu:RegisterModule(definition)
        if disposed then return false, 'Claret session is disposed' end
        return registry:Register(definition)
    end
    function menu:RegisterOfficial(definition)
        if disposed then return false, 'Claret session is disposed' end
        return registry:RegisterOfficial(definition)
    end
    function menu:GetModule(id)
        local entry=registry:Get(id)
        if not entry then return nil end
        return {id=entry.definition.id,title=registry:Title(id),group=entry.kind}
    end
    function menu:ListModules()
        local result={}
        for index=1,sectionCount do
            local definition=sections[index]
            local entry=registry:Get(definition.id)
            result[index]={id=definition.id,title=SafeTitle(registry,definition),group=entry and entry.kind}
        end
        return result
    end
    function menu:RefreshModules()
        RefreshSections()
    end
    function menu:SubscribeModules(owner,callback)
        if disposed or owner==nil or type(callback)~='function' then return false end
        moduleListeners[owner]=callback
        return true
    end
    function menu:UnsubscribeModules(owner)
        moduleListeners[owner]=nil
    end
    function menu:Open(initialSection)
        if disposed or window then return end
        local function T(key) return Localization.Text(key) end
        local Theme=import('/mods/ClaretCore/modules/Theme.lua')
        local C=Theme.Colors
        local Group=import('/lua/maui/group.lua').Group
        local Bitmap=import('/lua/maui/bitmap.lua').Bitmap
        local UI=import('/lua/ui/uiutil.lua')
        local Helpers=import('/lua/maui/layouthelpers.lua')
        local Escape=import('/lua/ui/dialogs/eschandler.lua')
        local Tooltip=import('/lua/ui/game/tooltip.lua')
        local parent=GetFrame(0)
        -- Fit the shared layout to the largest section; Core can use a compact panel inside it.
        local metrics=Theme.Metrics
        local height=metrics.panelHeight
        local width=metrics.panelWidth
        local launcherWidth,gap=metrics.launcherWidth,metrics.panelGap
        local hasMod={}
        local activeMods=rawget(_G,'__active_mods')
        if type(activeMods)=='table' then
            for _,mod in ipairs(activeMods) do
                if type(mod)=='table' and type(mod.name)=='string' then hasMod[mod.name]=true end
            end
        end
        local missingMods={}
        if hasMod['ReUI'] then
            if not hasMod['ReUI.Construction'] then table.insert(missingMods,'ReUI.Construction') end
            if not hasMod['ReUI.Construction.Templates'] then
                table.insert(missingMods,'ReUI.Construction.Templates')
            end
        end
        local visibleSections=math.max(1,math.min(6,sectionCount))
        local launcherHeight=math.min(metrics.launcherHeight,112+visibleSections*48)
        local groupWidth=launcherWidth+gap+width
        local pixel=Helpers.GetPixelScaleFactor()
        local percent=scaleOption and scaleOption:Get()
        if percent~=100 and percent~=150 then percent=125 end
        local scale=WindowScale(parent.Width(),parent.Height(),pixel,percent,groupWidth,height)
        local L=ReUI.UI.FloorLayouter(scale)
        local ratio=scale/pixel
        local root=Group(parent); window=root
        initialSection=initialSection or memory.section
        if initialSection and not sectionIds[initialSection] then initialSection=nil end
        memory.section=initialSection
        local state={selected=nil,top=1,bindings={},navItems={},contentItems={},leaveSerial=0,
            panelWidth=width,panelHeight=height}
        if initialSection then
            for index=1,sectionCount do
                local section=sections[index]
                if section.id==initialSection then state.top=math.max(1,index-5); break end
            end
        end
        local function DestroyInlineHost()
            local host=state.inlineHost
            state.inlineHost=nil
            state.inlineEditor=nil
            state.inlineVisible=false
            editor=nil
            if host then
                local ok,err=pcall(function() host:Destroy() end)
                if not ok then ReportFailure('Page cleanup failed',err) end
            end
        end
        local function DestroyActionChild()
            local child=state.actionChild
            if not child then return end
            local previous=state.actionDestroying
            state.actionDestroying=true
            local ok,err=pcall(function() child:Destroy() end)
            state.actionDestroying=previous
            if state.actionChild==child then state.actionChild=nil end
            if editor==child then editor=nil end
            if not ok then ReportFailure('Action cleanup failed',err) end
        end
        local function Focus(item)
            if state.focused then state.focused.focused=false; state.focused.paint() end
            state.focused=item
            if item then item.focused=true; item.paint() end
        end
        local function CancelCapture(silent)
            if not state.capture then return false end
            local active=state.capture; state.capture=nil; capturing=false
            if state.receiver then
                state.receiver:AbandonKeyboardFocus(); state.receiver:Destroy(); state.receiver=nil
            end
            TraceInput(false,'menu_key_capture')
            if not silent then active.cancel() end
            return true
        end
        local function Unbind()
            CancelCapture(true)
            for _,binding in ipairs(state.bindings) do
                local ok,err=pcall(function() binding.option.OnChanged:Remove(binding.callback) end)
                if not ok then ReportFailure('Settings unbind failed',err) end
            end
            state.bindings={}
        end
        local oldDestroy=root.OnDestroy
        root.OnDestroy=function(self)
            state.tearingDown=true
            self:SetNeedsFrameUpdate(false)
            if state.StopHeaderDrag then state.StopHeaderDrag() end
            refreshNavigation=nil
            Unbind()
            Localization.Unsubscribe(root)
            DestroyActionChild()
            if state.escapeBound then Escape.PopEscapeHandler(); state.escapeBound=false end
            DestroyInlineHost()
            window=nil; editor=nil; oldDestroy(self)
            if not disposed then
                local callbacks={}
                for index=1,sectionCount do
                    local section=sections[index]
                    if section.onMenuClosed then table.insert(callbacks,section.onMenuClosed) end
                end
                for _,callback in ipairs(callbacks) do
                    local ok,err=pcall(callback)
                    if not ok then ReportFailure('Module close failed',err) end
                end
            end
        end
        local buildContext={
            Localization=Localization,T=T,Theme=Theme,C=C,Group=Group,Bitmap=Bitmap,UI=UI,
            Helpers=Helpers,Escape=Escape,Tooltip=Tooltip,parent=parent,metrics=metrics,
            height=height,width=width,launcherWidth=launcherWidth,gap=gap,
            visibleSections=visibleSections,launcherHeight=launcherHeight,groupWidth=groupWidth,
            pixel=pixel,scale=scale,L=L,ratio=ratio,percent=percent,root=root,initialSection=initialSection,
            state=state,Focus=Focus,CancelCapture=CancelCapture,Unbind=Unbind,ReportFailure=ReportFailure,
            SafeTitle=SafeTitle,TruncateTitle=TruncateTitle,
            sections=sections,sectionCount=sectionCount,memory=memory,oldDestroy=oldDestroy,
            getSections=function() return sections,sectionCount end,
            getWindow=function() return window end,
            setCapturing=function(value) capturing=value end,
            isDisposed=function() return disposed end,
        }
        local ok,err=pcall(function()
            local ctx=buildContext
            local Localization,T,Theme,C,Group,Bitmap,UI=ctx.Localization,ctx.T,ctx.Theme,ctx.C,ctx.Group,ctx.Bitmap,ctx.UI
            local Helpers,Escape,Tooltip,parent,metrics=ctx.Helpers,ctx.Escape,ctx.Tooltip,ctx.parent,ctx.metrics
            local height,width,launcherWidth,gap=ctx.height,ctx.width,ctx.launcherWidth,ctx.gap
            local visibleSections,launcherHeight,groupWidth=ctx.visibleSections,ctx.launcherHeight,ctx.groupWidth
            local pixel,scale,L,ratio=ctx.pixel,ctx.scale,ctx.L,ctx.ratio
            local root,initialSection,state=ctx.root,ctx.initialSection,ctx.state
            local Focus,CancelCapture,Unbind=ctx.Focus,ctx.CancelCapture,ctx.Unbind
            local sections,sectionCount,memory,oldDestroy=ctx.sections,ctx.sectionCount,ctx.memory,ctx.oldDestroy
            local hairline=math.max(1,L:ScaleNumber(1))
            L(root):Fill(parent); root.Depth:Set(parent:GetTopmostDepth()+20); root:DisableHitTest()
            local function Surface(owner,x,y,w,h,color)
                local b=Bitmap(owner); b:SetSolidColor(color or C.surface)
                b.Depth:Set(function() return owner.Depth()+1 end)
                L(b):AtLeftTopIn(owner,x,y):Width(w):Height(h); return b
            end
            -- Only our own text and pixel-snapped outlines need explicit refresh.
            -- Other layout coordinates already depend on this layouter's scale.
            local managed=setmetatable({},{__mode='k'})
            function state.Outline(item,w,h,color,radius)
                local paint,resize=Theme.Outline(item,L,w,h,color,radius)
                item._claretMenuOutline=function() resize(w,h) end
                managed[item]=true
                return paint
            end
            local function Font(item,font,size)
                managed[item]=true
                item._claretMenuFont={font,size}
                item:SetFont(font,size*ratio)
            end
            local function Text(owner,value,x,y,color)
                local t=UI.CreateText(owner,value,metrics.text*ratio,Theme.Fonts.body)
                t.Depth:Set(function() return owner.Depth()+2 end)
                managed[t]=true; t._claretMenuFont={Theme.Fonts.body,metrics.text}
                t:SetColor(color or C.text); t:DisableHitTest()
                L(t):AtLeftTopIn(owner,x,y); return t
            end
            local function Interactive(owner,x,y,w,h,action,list,normal,transparent)
                local b=Group(owner); L(b):AtLeftTopIn(owner,x,y):Width(w):Height(h)
                b.Depth:Set(function() return owner.Depth()+1 end)
                local fills={Surface(b,2,0,w-4,h,normal or C.raised),Surface(b,0,2,w,h-4,normal or C.raised)}
                local paintOutline=state.Outline(b,w,h,C.border,2)
                for _,part in ipairs(fills) do part:DisableHitTest() end
                local item={control=b,enabled=true,normal=normal or C.raised,action=action}
                function item.paint()
                    local fill=not item.enabled and C.surface or item.pressed and C.pressed
                        or item.hover and C.hover or item.normal
                    local edge=transparent and C.transparent or item.focused and C.accentText or item.selected and C.selectedBorder or C.border
                    for _,part in ipairs(fills) do part:SetSolidColor(fill) end
                    paintOutline(edge)
                    if item.label then item.label:SetColor(item.enabled and C.text or C.disabledText) end
                end
                function item:SetEnabled(value) self.enabled=value; self.paint() end
                b.HandleEvent=function(self,event)
                    if state.closing then return true end
                    if event.Type=='WheelRotation' and owner==state.navigation then
                        state.scroll:ScrollLines(nil,event.WheelRotation>0 and -1 or 1)
                    elseif event.Type=='WheelRotation' and owner==state.content and state.maxContentTop and state.maxContentTop>0 then
                        state.panel:ScrollLines(nil,event.WheelRotation>0 and -1 or 1)
                    elseif event.Type=='MouseEnter' then item.hover=true; item.paint()
                    elseif event.Type=='MouseExit' then item.hover=false; item.pressed=false; item.paint()
                    elseif event.Type=='ButtonRelease' then item.pressed=false; item.paint()
                    elseif event.Type=='ButtonPress' and not (event.Modifiers and event.Modifiers.Right) then
                        if item.enabled then Focus(item); item.pressed=true; item.paint(); action() end
                    end
                    return true
                end
                table.insert(list,item); return item
            end
            local function Button(owner,label,x,y,w,action,list,buttonHeight)
                local item=Interactive(owner,x,y,w,buttonHeight or metrics.buttonHeight,action,list)
                item.label=Text(item.control,label,0,0); L(item.label):AtCenterIn(item.control)
                return item
            end
            local function Status(owner,x,y,width)
                local text=Text(owner,'',x,y,C.muted)
                return function(message,isError,brief)
                    message=message or ''
                    local shown=message
                    while text:GetStringAdvance(shown)>(width or 640)*ratio and string.len(shown)>0 do
                        local finish=string.len(shown)
                        while finish>1 and string.byte(shown,finish)>=128 and string.byte(shown,finish)<192 do finish=finish-1 end
                        shown=string.sub(shown,1,finish-1)
                    end
                    if shown~=message then
                        local finish=string.len(shown)
                        while finish>1 and string.byte(shown,finish)>=128 and string.byte(shown,finish)<192 do finish=finish-1 end
                        shown=string.sub(shown,1,finish-1)..'…'
                    end
                    text:SetText(shown); text:SetColor(isError and C.danger or C.muted)
                    text:EnableHitTest()
                    text.HandleEvent=function(self,event)
                        if owner.HandleEvent then return owner:HandleEvent(event) end
                        return true
                    end
                    Tooltip.AddControlTooltip(text,{text=message},0,640)
                    text:SetNeedsFrameUpdate(false)
                    if brief then
                        local elapsed=0
                        text.OnFrame=function(self,delta)
                            elapsed=elapsed+delta
                            if elapsed>=1.5 then self:SetText(''); self:SetNeedsFrameUpdate(false) end
                        end
                        text:SetNeedsFrameUpdate(true)
                    end
                end
            end
            local RequestClose
            local AttemptLeave
            local group=Group(root); L(group):Width(groupWidth):Height(height):AtCenterIn(root)
            group.Depth:Set(function() return root.Depth()+1 end)
            group:DisableHitTest()
            local transition={elapsed=0,closing=false}
            local launcherPosition={x=memory.launcher.x,y=memory.launcher.y,baseX=0,width=launcherWidth,saved=memory.launcher}
            local panelPosition={x=memory.panel.x,y=memory.panel.y,baseX=launcherWidth+gap,width=width,saved=memory.panel}
            local function MoveTransition(progress)
                local offset=-8*(1-progress)*(1-progress)
                L(group):AtCenterIn(root,0,offset)
            end
            local function PlacePanel(owner,position,openingOffset)
                L(owner):AtLeftTopIn(group,position.baseX+position.x/scale,position.y/scale+(openingOffset or 0))
            end
            local function ClampPosition(position,fitHeight)
                local originX=(parent.Width()-groupWidth*scale)/2+position.baseX*scale
                position.x=math.max(-originX,math.min(parent.Width()-position.width*scale-originX,position.x))
                position.y=math.max(-(parent.Height()-height*scale)/2,
                    math.min((parent.Height()+height*scale)/2-(fitHeight or 72)*scale,position.y))
                if not fitHeight then position.saved.x,position.saved.y=position.x,position.y end
            end
            function state.StopHeaderDrag(expected)
                local drag=state.headerDrag
                if drag and (not expected or drag==expected) then
                    state.headerDrag=nil
                    drag:Destroy()
                end
            end
            local function DragHeader(owner,headerWidth,position,headerHeight)
                local header=Group(owner); L(header):AtLeftTopIn(owner,0,0):Width(headerWidth):Height(headerHeight or 72)
                header.Depth:Set(function() return owner.Depth()+3 end)
                header.HandleEvent=function(self,event)
                    if state.closing or event.Type~='ButtonPress' or (event.Modifiers and event.Modifiers.Right) then return true end
                    if ctx.getWindow()~=root or (state.CheckGeometry and state.CheckGeometry()) then return true end
                    state.StopHeaderDrag()
                    if state.RaiseWindow then state.RaiseWindow(owner) end
                    local Dragger=import('/lua/maui/dragger.lua').Dragger
                    local drag=Dragger(); state.headerDrag=drag
                    local startX,startY=event.MouseX,event.MouseY
                    local initialX,initialY=position.x,position.y
                    drag.OnMove=function(_,x,y)
                        if state.headerDrag~=drag or ctx.getWindow()~=root or state.closing or state.CheckGeometry() then return end
                        position.x,position.y=initialX+x-startX,initialY+y-startY
                        ClampPosition(position)
                        PlacePanel(owner,position)
                    end
                    drag.OnRelease=state.StopHeaderDrag
                    drag.OnCancel=state.StopHeaderDrag
                    PostDragger(self:GetRootFrame(),event.KeyCode,drag)
                    return true
                end
                return header
            end
            group.OnFrame=function(self,delta)
                transition.elapsed=math.min(0.16,transition.elapsed+delta)
                local progress=transition.elapsed/0.16
                MoveTransition(transition.closing and 1-progress or progress)
                -- Fade only while closing: recursively changing alpha during normal use
                -- would overwrite individual opacity states in embedded editors.
                if transition.closing then self:SetAlpha(1-progress,true) end
                if not transition.closing then state.launcher:SetAlpha(progress,true) end
                if progress>=1 then
                    self:SetNeedsFrameUpdate(false)
                    if transition.closing and ctx.getWindow()==root then root:Destroy() end
                end
            end
            MoveTransition(0); group:SetNeedsFrameUpdate(true)
            local function AnimateClose()
                if transition.closing then return end
                transition.closing=true; state.closing=true; transition.elapsed=0
                group:SetNeedsFrameUpdate(true)
            end
            state.launcher=Surface(group,0,0,launcherWidth,launcherHeight,C.canvas)
            state.frontWindow='launcher'
            state.RaiseWindow=function(owner)
                if owner==state.launcher then state.frontWindow='launcher'
                elseif owner==state.panel then state.frontWindow='panel' end
            end
            state.launcher.Depth:Set(function() return group.Depth()+(state.frontWindow=='launcher' and 1000 or 0) end)
            ClampPosition(launcherPosition); PlacePanel(state.launcher,launcherPosition)
            state.launcher.HandleEvent=function() return true end
            local resizeLauncher=Theme.RoundedPanel(state.launcher,L,launcherWidth,launcherHeight,C.canvas,C.border,true)
            DragHeader(state.launcher,launcherWidth-60,launcherPosition,96)
            local launcherLogo=Bitmap(state.launcher)
            launcherLogo.Depth:Set(function() return state.launcher.Depth()+2 end)
            launcherLogo:SetTexture(Theme.Logos.wordmark)
            launcherLogo:DisableHitTest()
            L(launcherLogo):AtLeftTopIn(state.launcher,(launcherWidth-144)/2,3):Width(144):Height(77)
            state.closeItem=Button(state.launcher,'×',launcherWidth-44,16,36,function() RequestClose() end,{})
            if table.getn(missingMods)>0 then
                local noteY=112+visibleSections*48+8
                local noteHeight=48+table.getn(missingMods)*24
                local note=Surface(state.launcher,0,noteY,launcherWidth,noteHeight,C.surface)
                state.dependencyNote=note
                note.Depth:Set(function() return state.launcher.Depth()+1 end)
                state.Outline(note,launcherWidth,noteHeight,C.warningBorder)
                local accent=Surface(note,0,0,3,noteHeight,C.warning)
                accent:DisableHitTest()
                local heading=Text(note,T('core.menu.recommended_mods'),16,12,C.warning)
                Font(heading,Theme.Fonts.heading,metrics.buttonText)
                for index,modName in ipairs(missingMods) do
                    local dependency=Text(note,modName,16,38+(index-1)*24,C.text)
                    Font(dependency,Theme.Fonts.body,metrics.secondaryText)
                end
            end
            local closePanel
            state.panel=Surface(group,launcherWidth+gap,0,width,height,C.canvas)
            state.panel.Depth:Set(function() return group.Depth()+(state.frontWindow=='panel' and 1000 or 0) end)
            ClampPosition(panelPosition); PlacePanel(state.panel,panelPosition)
            state.panel.HandleEvent=function(self,event)
                if event.Type=='WheelRotation' and state.maxContentTop and state.maxContentTop>0 then
                    self:ScrollLines(nil,event.WheelRotation>0 and -1 or 1)
                end
                return true
            end
            state.panel:SetSolidColor(C.transparent)
            local panelBackdrop=Surface(state.panel,0,0,width,height,C.canvas)
            panelBackdrop.Depth:Set(function() return state.panel.Depth() end)
            panelBackdrop:DisableHitTest()
            local resizePanelOutline=Theme.RoundedPanel(panelBackdrop,L,width,height,C.canvas,C.border,true)
            local function SetPanelBackdrop(columns)
                state.columns=columns
                if not columns then
                    if state.panelParts then
                        for _,part in ipairs(state.panelParts) do part:Hide() end
                        for _,frame in ipairs(state.columnFrames) do frame.control:Hide() end
                        state.columnJoin:Hide()
                        state.columnTop:Hide()
                        state.panel:EnableHitTest()
                        if state.content then state.content:EnableHitTest() end
                        panelBackdrop:Show()
                    end
                    return
                end
                if not state.panelParts then
                    state.panelParts={}
                    for index=1,3 do
                        local part=Surface(state.panel,0,0,1,1,C.transparent)
                        part.HandleEvent=function(self,event) return state.panel:HandleEvent(event) end
                        state.panelParts[index]=part
                    end
                    state.columnFrames={}
                    for index=1,2 do
                        local frame=Surface(state.panel,0,0,width,height,C.canvas)
                        frame.Depth:Set(function() return state.panel.Depth()-3 end)
                        frame:DisableHitTest()
                        state.columnFrames[index]={control=frame,resize=Theme.RoundedPanel(frame,L,width,height,C.canvas,C.border,true)}
                    end
                    state.columnJoin=Surface(state.panel,0,0,1,1,C.canvas)
                    state.columnTop=Surface(state.panel,0,0,1,1,C.border)
                    state.columnJoin:DisableHitTest()
                    state.columnTop:DisableHitTest()
                end
                panelBackdrop:Hide()
                state.panel:DisableHitTest()
                if state.content then state.content:DisableHitTest() end
                local split=24+columns.split
                local headerHeight=100
                local bottom=state.panelHeight-headerHeight
                local leftHeight=math.min(bottom,columns.left+24)
                local rightHeight=math.min(bottom,columns.right+24)
                L(state.panelParts[1]):AtLeftTopIn(state.panel,0,0):Width(state.panelWidth):Height(headerHeight)
                L(state.panelParts[2]):AtLeftTopIn(state.panel,0,headerHeight):Width(split):Height(leftHeight)
                L(state.panelParts[3]):AtLeftTopIn(state.panel,split,headerHeight):Width(state.panelWidth-split):Height(rightHeight)
                local left,right=state.columnFrames[1],state.columnFrames[2]
                local rightWidth=state.panelWidth-split
                L(left.control):AtLeftTopIn(state.panel,0,0):Width(split):Height(headerHeight+leftHeight)
                L(right.control):AtLeftTopIn(state.panel,split,0):Width(rightWidth):Height(headerHeight+rightHeight)
                left.resize(split,headerHeight+leftHeight)
                right.resize(rightWidth,headerHeight+rightHeight)
                left.control:Show()
                right.control:Show()
                -- Cover the internal edges where the two rounded surfaces share a header and body.
                local joinHalf=2*metrics.panelRadius
                L(state.columnJoin):AtLeftTopIn(state.panel,split-joinHalf,0):Width(2*joinHalf)
                    :Height(headerHeight+math.min(leftHeight,rightHeight)-metrics.panelRadius-1)
                state.columnJoin.Top:Set(function() return state.panel.Top()+hairline end)
                L(state.columnTop):AtLeftTopIn(state.panel,split-joinHalf,0):Width(2*joinHalf)
                state.columnTop.Height:Set(hairline)
                state.columnJoin:Show()
                state.columnTop:Show()
                for _,part in ipairs(state.panelParts) do part:Show() end
            end
            local function SetPanelSize(panelWidth,panelHeight,minHeight,minWidth,columns)
                state.panelWidth=math.max(minWidth or metrics.corePanelWidth,math.min(width,panelWidth or width))
                state.panelHeight=math.max(minHeight or 400,math.min(height,panelHeight or height))
                panelPosition.width=state.panelWidth
                L(state.panel):Width(state.panelWidth):Height(state.panelHeight)
                L(panelBackdrop):Width(state.panelWidth):Height(state.panelHeight)
                resizePanelOutline(state.panelWidth,state.panelHeight)
                SetPanelBackdrop(columns)
                -- The scroll viewport must follow the panel: an oversized container
                -- swallows clicks in the empty band below a shrunk window.
                if state.content and state.contentInset then L(state.content):AtLeftTopIn(state.panel,state.contentInset,88):Width(state.panelWidth-state.contentInset*2):Height(state.panelHeight-112) end
                if state.inlineHost then
                    L(state.inlineHost):Width(state.panelWidth-48)
                    if state.inlineEditor and state.inlineEditor.OnResize then
                        local resized,resizeError=pcall(state.inlineEditor.OnResize,state.inlineEditor,state.panelWidth-48,state.panelHeight-124)
                        if not resized then ctx.ReportFailure('Inline resize failed',resizeError) end
                    end
                end
                if state.headerDivider then L(state.headerDivider):Width(state.panelWidth-48) end
                if state.panelClose then L(state.panelClose.control):AtLeftTopIn(state.panel,state.panelWidth-64,16) end
                if state.panelDragHeader then L(state.panelDragHeader):Width(state.panelWidth-72) end
                local originY=(parent.Height()-height*scale)/2
                local maxY=parent.Height()-originY-state.panelHeight*scale
                if panelPosition.y>maxY then panelPosition.y=maxY end
                ClampPosition(panelPosition); PlacePanel(state.panel,panelPosition)
            end
            local function SetPanelHeight(value)
                SetPanelSize(state.panelWidth,value)
            end
            state.panelDragHeader=DragHeader(state.panel,width-72,panelPosition)
            local function SetPanelWidth(value)
                SetPanelSize(value or width,state.panelHeight)
            end
            state.title=Text(state.panel,'',24,20)
            Font(state.title,Theme.Fonts.heading,metrics.title)
            state.panelClose=Button(state.panel,'×',width-64,16,40,function() closePanel() end,{})
            state.headerDivider=Surface(state.panel,24,72,width-48,1,C.border); state.headerDivider:DisableHitTest()
            state.headerDivider.Height:Set(hairline)
            state.panel:Hide()
            AttemptLeave=function(intent,action)
                if state.closing or state.tearingDown or state.actionClosing or state.actionDestroying or state.actionMounting
                    or ctx.isDisposed() or ctx.getWindow()~=root then return end
                if state.actionChild then
                    local child=state.actionChild
                    local close
                    local readable=pcall(function() close=child.RequestClose end)
                    if not readable or type(close)~='function' then
                        pcall(function() WARN('[Claret] Action window has no RequestClose') end)
                        return
                    end
                    state.actionClosing=true
                    local ok,err=pcall(function() close() end)
                    state.actionClosing=false
                    if not ok then ctx.ReportFailure('Action close failed',err); return end
                    if state.actionChild~=nil or state.actionDestroying or state.tearingDown
                        or state.closing or ctx.isDisposed() or ctx.getWindow()~=root then return end
                    action()
                    return
                end
                if not (editor and editor.CanLeave) then action(); return end
                -- A hidden embedded editor may present its leave confirmation itself.
                -- Reveal it before asking, so its dialog cannot open offscreen.
                if editor==state.inlineEditor and state.inlineHost and not state.inlineVisible then
                    state.contentTop=state.maxContentTop or 0
                    state.Render()
                end
                state.leaveSerial=state.leaveSerial+1
                local serial=state.leaveSerial
                local pendingEditor=editor
                local completed=false
                local returned=false
                local synchronous
                local function Continue(allowed)
                    if completed then return end
                    if not returned then
                        if synchronous==nil then synchronous=(allowed~=false) and 'allow' or 'deny' end
                        return
                    end
                    completed=true
                    if allowed==false or serial~=state.leaveSerial or ctx.getWindow()~=root or editor~=pendingEditor or ctx.isDisposed() then return end
                    action()
                end
                local allowed
                local success,leaveError=pcall(function() allowed=editor.CanLeave(intent,Continue) end)
                returned=true
                if not success then
                    completed=true
                    state.leaveSerial=state.leaveSerial+1
                    ctx.ReportFailure('Leave check failed',leaveError)
                    state.title:SetText(T('core.menu.load_failed'))
                    return
                end
                if synchronous then Continue(synchronous=='allow')
                elseif allowed then Continue(true) end
            end
            RequestClose=function()
                if transition.closing or state.tearingDown or state.actionClosing or state.actionDestroying or state.actionMounting then return end
                if CancelCapture() then return end
                if state.actionChild then
                    AttemptLeave('close',function() if ctx.getWindow()==root then AnimateClose() end end)
                elseif editor and editor.CanLeave then
                    AttemptLeave('close',function() if ctx.getWindow()==root then AnimateClose() end end)
                elseif editor and editor~=state.inlineEditor and editor.RequestClose then
                    local ok,err=pcall(function() editor.RequestClose() end)
                    if not ok then ctx.ReportFailure('Page close failed',err) end
                else AnimateClose() end
            end
            closePanel=function()
                if CancelCapture() then return end
                AttemptLeave('close',function()
                    Unbind(); Focus(nil); SetPanelSize(width,height)
                    if state.content then state.content:Destroy(); state.content=nil end
                    DestroyInlineHost()
                    state.inlineVisible=false
                    state.inlineEditor=nil; editor=nil; state.selected=nil; state.accessory=nil; memory.section=nil; state.title:SetText(''); state.panel:Hide()
                    state.RenderNavigation()
                end)
            end
            root.RequestClose=RequestClose
            local function Launch(action)
                CancelCapture()
                AttemptLeave('section',function()
                    local openingPanel=not state.selected and not state.accessory
                    Unbind(); Focus(nil)
                    if state.content then state.content:Destroy(); state.content=nil end
                    DestroyInlineHost()
                    if state.contentScrollbar then state.contentScrollbar:Destroy(); state.contentScrollbar=nil end
                    state.maxContentTop=0
                    state.inlineVisible=false; state.inlineEditor=nil; editor=nil
                    state.selected=nil; state.accessory=action; memory.section=nil
                    SetPanelSize(384,232,232,384)
                    state.title:SetText(action.titleKey and T(action.titleKey) or action.title or '')
                    state.contentInset=nil
                    state.content=Group(state.panel)
                    state.content.Depth:Set(function() return state.panel.Depth()+1 end)
                    L(state.content):AtLeftTopIn(state.panel,0,88):Width(state.panelWidth):Height(state.panelHeight-88)
                    local host=state.content
                    local function HostAlive()
                        if ctx.isDisposed() or ctx.getWindow()~=root or state.tearingDown or state.closing
                            or state.content~=host then return false end
                        local isDestroyed=rawget(_G,'IsDestroyed')
                        if type(isDestroyed)=='function' then
                            local dead
                            local checked=pcall(function() dead=isDestroyed(host) end)
                            if not checked or dead then return false end
                        end
                        return true
                    end
                    local child
                    state.actionMounting=true
                    actionMounting=true
                    local success,openError=pcall(function()
                        child=action.open(host,{scale=scale,width=state.panelWidth,height=state.panelHeight-88})
                        if not HostAlive() then
                            if child then pcall(function() child:Destroy() end) end
                            child=nil
                            return
                        end
                        if child then
                            local previousDestroy=child.OnDestroy
                            child.OnDestroy=function(self)
                                local previous=state.actionDestroying
                                state.actionDestroying=true
                                if state.actionChild==self then state.actionChild=nil end
                                if editor==self then editor=nil end
                                local ok,err=true,nil
                                if previousDestroy then
                                    ok,err=pcall(function() previousDestroy(self) end)
                                end
                                state.actionDestroying=previous
                                if not ok then ctx.ReportFailure('Action destroy handler failed',err) end
                            end
                            if not HostAlive() then
                                pcall(function() child:Destroy() end)
                                child=nil
                                return
                            end
                            state.actionChild=child
                            editor=child
                        end
                    end)
                    state.actionMounting=false
                    actionMounting=false
                    if pendingDispose then
                        local failedHost=state.content
                        state.content=nil
                        if failedHost then
                            local cleaned,cleanupError=pcall(function() failedHost:Destroy() end)
                            if not cleaned then ctx.ReportFailure('Pending action cleanup failed',cleanupError) end
                        end
                        FinishDestroy()
                        return
                    end
                    if not HostAlive() then return end
                    if not success or not child then
                        ctx.ReportFailure('Settings window failed',openError)
                        local failedContent=state.content
                        state.content=nil
                        local cleaned,cleanupError=pcall(function() failedContent:Destroy() end)
                        if not cleaned then ctx.ReportFailure('Settings window cleanup failed',cleanupError) end
                        state.accessory=nil
                        state.title:SetText(T('core.menu.load_failed'))
                        state.content=Group(state.panel)
                        state.content.Depth:Set(function() return state.panel.Depth()+1 end)
                        L(state.content):AtLeftTopIn(state.panel,24,88):Width(state.panelWidth-48):Height(state.panelHeight-112)
                        Text(state.content,T('core.menu.load_failed'),0,0,C.danger)
                    end
                    state.RaiseWindow(state.panel)
                    state.panel:Show(); state.RenderNavigation()
                    if openingPanel then Theme.AnimateOpening(state.panel,function(offset) PlacePanel(state.panel,panelPosition,offset) end) end
                end)
            end
            local function RenderUnsafe()
                Unbind(); Focus(nil); state.contentItems={}
                if state.content then state.content:Destroy(); state.content=nil end
                local selectedEntry=state.selected and registry:Get(state.selected)
                local section=selectedEntry and selectedEntry.definition
                local compactCore=section and section.id=='core'
                local coreHeight=compactCore and metrics.corePanelHeight or nil
                SetPanelSize(compactCore and metrics.corePanelWidth or width,coreHeight or height,coreHeight)
                local contentInset=compactCore and 16 or 24
                state.contentInset=contentInset
                state.content=Group(state.panel); L(state.content):AtLeftTopIn(state.panel,contentInset,88):Width(state.panelWidth-contentInset*2):Height(state.panelHeight-112)
                state.content.Depth:Set(function() return state.panel.Depth()+1 end)
                if not section then Text(state.content,T('core.menu.no_sections'),0,0,C.muted); return end
                local cardWidth=compactCore and metrics.coreCardWidth or 672
                local optionHeight=compactCore and metrics.coreRowHeight or 76
                local optionStep=compactCore and metrics.coreRowStep or 88
                local controlHeight=compactCore and metrics.coreControlHeight or 64
                local controlStep=compactCore and controlHeight+8 or 76
                local sectionTitle=ctx.SafeTitle(registry,section)
                state.title:SetText(sectionTitle)
                -- Simple registered settings are virtualized as whole rows. Inline editors
                -- own their own scrollable content and remain mounted while they are active.
                local contentHeight=state.panelHeight-112
                local coreStatus=compactCore and Status(state.content,12,contentHeight-metrics.text,cardWidth-24)
                local rowCount=table.getn(section.toggles or {})+table.getn(section.selectors or {})
                local totalHeight=(rowCount>0 and 28 or 0)+rowCount*optionStep
                if (section.id=='core' and keyBinding) or table.getn(section.actions or {})>0 then totalHeight=totalHeight+20 end
                if section.id=='core' and keyBinding then totalHeight=totalHeight+controlStep end
                if compactCore and keyBinding then totalHeight=totalHeight-(controlStep-controlHeight) end
                totalHeight=totalHeight+table.getn(section.actions or {})*48
                local simpleHeight=totalHeight
                if section.inline then totalHeight=totalHeight+12+984 end
                local maxTop=math.max(0,math.ceil((totalHeight-contentHeight)/44))
                state.maxContentTop=maxTop
                state.contentTop=math.max(0,math.min(state.contentTop or 0,maxTop))
                local offset=math.min(state.contentTop*44,math.max(0,totalHeight-contentHeight))
                local function Visible(top,rowHeight)
                    return top>=offset and top+rowHeight<=offset+contentHeight
                end
                if maxTop>0 then
                    function state.panel:GetScrollValues()
                        local visibleUnits=math.max(1,math.floor(contentHeight/44))
                        return 0,state.maxContentTop+visibleUnits,state.contentTop,state.contentTop+visibleUnits
                    end
                    function state.panel:IsScrollable() return state.maxContentTop>0 end
                    function state.panel:ScrollSetTop(axis,value)
                        local nextTop=math.max(0,math.min(state.maxContentTop,math.floor(value)))
                        if nextTop~=state.contentTop then state.contentTop=nextTop; state.Render() end
                    end
                    function state.panel:ScrollLines(axis,delta) self:ScrollSetTop(axis,state.contentTop+delta) end
                    function state.panel:ScrollPages(axis,delta) self:ScrollLines(axis,delta*math.max(1,math.floor(contentHeight/44)-1)) end
                    if not state.contentScrollbar then
                        state.contentScrollbar=UI.CreateVertScrollbarFor(state.panel,0,nil,24,88)
                    end
                elseif state.contentScrollbar then
                    state.contentScrollbar:Destroy(); state.contentScrollbar=nil
                end
                local y=0
                if rowCount>0 then
                    if Visible(y,20) then Text(state.content,T('core.menu.options'),0,y-offset,C.muted) end
                    y=y+28
                end
                for _,toggle in ipairs(section.toggles or {}) do
                    if Visible(y,optionHeight) then
                    local option=toggle.option
                    local update,status
                    local item=Interactive(state.content,0,y-offset,cardWidth,optionHeight,function()
                        local previous=option:Get()
                        local saved=pcall(function()
                            option:Set(not previous); option:Save(); SavePreferences()
                        end)
                        if not saved then
                            local restored=pcall(function() option:Set(previous); option:Save(); SavePreferences() end)
                            if not restored then WARN('[Claret] Could not restore toggle after failed save') end
                            status(T('core.menu.save_failed'),true)
                        end
                        update()
                    end,state.contentItems,C.surface)
                    local label=Text(item.control,toggle.labelKey and T(toggle.labelKey) or toggle.label or '',16,12)
                    if toggle.centerLabel then L(label):AtCenterIn(item.control,0,compactCore and -48 or -56) end
                    local description=toggle.descriptionKey and T(toggle.descriptionKey) or toggle.description
                    if description and description~='' then Text(item.control,description,16,compactCore and 32 or 36,C.muted) end
                    local paintSwitch=Theme.SettingsSwitch(item.control,L,cardWidth,optionHeight,ratio,compactCore)
                    status=coreStatus or Status(item.control,416,54,240)
                    update=function()
                        paintSwitch(option:Get())
                    end
                    table.insert(state.bindings,{option=option,callback=update}); option.OnChanged:Add(update); update()
                    end
                    y=y+optionStep
                end
                for _,selector in ipairs(section.selectors or {}) do
                    if Visible(y,optionHeight) then
                        local option=selector.option
                        local values=selector.values or {}
                        local function FindIndex(value)
                            for index,item in ipairs(values) do if item.id==value then return index end end
                            return 1
                        end
                        local current=selector.getLabel and selector.getLabel() or ''
                        if current=='' then
                            local selected=values[FindIndex(option:Get())]
                            current=selected and (selected.labelKey and T(selected.labelKey) or selected.label) or ''
                        end
                        local update,status
                        local item=Interactive(state.content,0,y-offset,cardWidth,optionHeight,function()
                            if selector.segmented then return end
                            local previous=option:Get()
                            local index=FindIndex(previous)
                            local nextValue=values[math.mod(index,table.getn(values))+1]
                            if not nextValue then return end
                            local saved=pcall(function()
                                option:Set(nextValue.id); option:Save(); SavePreferences()
                            end)
                            if not saved then
                                pcall(function() option:Set(previous); option:Save(); SavePreferences() end)
                                status(T('core.menu.save_failed'),true)
                            else
                                status(T('core.menu.saved'),false,true)
                            end
                            update()
                        end,state.contentItems,C.surface)
                        local selectorLabel=Text(item.control,selector.labelKey and T(selector.labelKey) or selector.label or '',16,12)
                        if selector.segmented and not compactCore then L(selectorLabel):AtLeftTopIn(item.control,16,24) end
                        local description=selector.descriptionKey and T(selector.descriptionKey) or selector.description
                        if description and description~='' then
                            Text(item.control,description,16,selector.segmented and 44 or 36,C.muted)
                        end
                        if selector.segmented then
                            local choices={}
                            local function AddChoiceButton(index,choice)
                                local choiceId=choice.id
                                local buttonWidth=compactCore and 48 or 56
                                local buttonHeight=compactCore and 28 or 32
                                local buttonGap=4
                                local x=cardWidth-16-(table.getn(values)*buttonWidth+(table.getn(values)-1)*buttonGap)+(index-1)*(buttonWidth+buttonGap)
                                 local buttonY=compactCore and (optionHeight-buttonHeight)/2 or 16
                                 local button=Interactive(item.control,x,buttonY,buttonWidth,buttonHeight,function()
                                    local previous=option:Get()
                                    if previous==choiceId then return end
                                    local saved,saveError=pcall(function()
                                        option:Set(choiceId); option:Save(); SavePreferences()
                                    end)
                                    if not saved then
                                        pcall(function() option:Set(previous); option:Save(); SavePreferences() end)
                                        ctx.ReportFailure('Could not save menu setting',saveError)
                                        status(T('core.menu.save_failed'),true)
                                    else
                                        status(T(selector.savedKey or 'core.menu.saved'),false,true)
                                    end
                                    update()
                                end,state.contentItems,C.surface)
                                button.label=Text(button.control,choice.shortLabel or choice.label or '',0,0)
                                L(button.label):AtCenterIn(button.control)
                                table.insert(choices,{id=choiceId,button=button})
                            end
                            for index,choice in ipairs(values) do
                                AddChoiceButton(index,choice)
                            end
                             status=coreStatus or Status(item.control,16,54,480)
                            update=function()
                                for _,choice in ipairs(choices) do
                                    choice.button.selected=option:Get()==choice.id
                                    choice.button.normal=choice.button.selected and C.selected or C.surface
                                    choice.button.paint()
                                end
                            end
                        else
                            local valueLabel=Text(item.control,current,compactCore and 320 or 468,compactCore and 20 or 28,C.accentText)
                             status=coreStatus or Status(item.control,416,54,240)
                            update=function()
                                if selector.getLabel then valueLabel:SetText(selector.getLabel())
                                else
                                    local selected=values[FindIndex(option:Get())]
                                    valueLabel:SetText(selected and (selected.labelKey and T(selected.labelKey) or selected.label) or '')
                                end
                            end
                        end
                        table.insert(state.bindings,{option=option,callback=update}); option.OnChanged:Add(update); update()
                    end
                    y=y+optionStep
                end
                if (section.id=='core' and keyBinding) or table.getn(section.actions or {})>0 then
                    if Visible(y,20) then Text(state.content,T('core.menu.controls'),0,y-offset,C.muted) end
                    y=y+20
                end
                if section.id=='core' and keyBinding then
                    if Visible(y,controlHeight) then
                     local row=Surface(state.content,0,y-offset,cardWidth,controlHeight,C.surface)
                     local outline=state.Outline(row,cardWidth,controlHeight)
                     Text(row,T('core.menu.open_menu'),12,(controlHeight-metrics.text)/2)
                    local caps
                    local clear
                     local status=coreStatus
                    local function Keys(value,listening)
                        if caps then caps:Destroy() end
                         local capsWidth=104
                         local capsHeight=28
                         caps=Group(row); L(caps):AtLeftTopIn(row,132,(controlHeight-capsHeight)/2):Width(capsWidth):Height(capsHeight)
                        caps.Depth:Set(function() return row.Depth()+1 end)
                        caps:EnableHitTest(); caps.HandleEvent=function() return true end
                        Tooltip.AddControlTooltip(caps,{text=listening and T('core.menu.press_combo_cancel') or (value~='' and value or T('core.menu.unassigned'))},0,480)
                         local capTextY=(capsHeight-metrics.text)/2
                         if listening or value=='' then Text(caps,listening and T('core.menu.press_combo_ellipsis') or T('core.menu.unassigned'),0,capTextY,C.muted); return end
                        local x,start=0,1
                        while start<=string.len(value) do
                            local a,b,part=string.find(value,'([^%-]+)',start)
                            if not a then break end
                             local capSpacing=8
                             local width=math.max(24,string.len(part)*6+8)
                            if x+width>capsWidth then Text(caps,'…',x,capTextY,C.muted); break end
                            if x>0 then Text(caps,'+',x-capSpacing,capTextY,C.muted) end
                             local cap=Surface(caps,x,0,width,capsHeight,C.raised); cap:DisableHitTest()
                             state.Outline(cap,width,capsHeight,C.muted)
                            local label=Text(cap,part,0,0); L(label):AtCenterIn(cap)
                            x=x+width+capSpacing; start=b+1
                        end
                    end
                    local function Refresh()
                        local value=keyBinding:Get(); Keys(value,false)
                        if clear then clear:SetEnabled(value~='') end
                        outline(C.border); row:SetSolidColor(C.surface)
                    end
                    local function StartCapture()
                        CancelCapture()
                        outline(C.accentText); row:SetSolidColor(C.selected); Keys('',true)
                        status(T('core.menu.save_now'))
                        state.receiver=Group(row); L(state.receiver):AtLeftTopIn(row,0,0):Width(1):Height(1)
                        state.receiver.Depth:Set(function() return row.Depth()+2 end)
                        state.receiver:EnableHitTest()
                        state.receiver.HandleEvent=function(self,event)
                            if event.Type~='KeyDown' or not state.capture then return true end
                            if event.RawKeyCode==27 then Escape.HandleEsc(false); return true end
                            local key=keyBinding:FromEvent(event)
                            if key then state.capture.accept(key) end
                            return true
                        end
                        ctx.setCapturing(true)
                        TraceInput(true,'menu_key_capture')
                        state.capture={cancel=function() Refresh(); status(T('core.menu.change_cancelled'),false,true) end,
                            accept=function(key)
                                local success,message=keyBinding:Set(key)
                                if not success then
                                    status(message,true); return
                                end
                                CancelCapture(true); Refresh(); status(T('core.menu.saved'),false,true)
                            end}
                        state.receiver:AcquireKeyboardFocus(true)
                    end
                     local buttonHeight=metrics.coreControlButtonHeight
                     local buttonY=(controlHeight-buttonHeight)/2
                     Button(row,T('core.menu.edit'),244,buttonY,76,StartCapture,state.contentItems,buttonHeight)
                     clear=Button(row,T('core.menu.clear_combo_short'),328,buttonY,60,function()
                        CancelCapture(true)
                        local success,message=keyBinding:Set('')
                        Refresh(); status(success and T('core.menu.saved_f10') or message,not success,success)
                     end,state.contentItems,buttonHeight)
                     Tooltip.AddControlTooltip(clear.control,{text=T('core.menu.clear_combo')},0,480)
                    Refresh()
                    end
                    y=y+controlStep
                end
                for _,action in ipairs(section.actions or {}) do
                    if Visible(y,metrics.buttonHeight) then
                        local selectedAction=action
                        Button(state.content,selectedAction.label,0,y-offset,672,function() Launch(selectedAction) end,state.contentItems)
                    end
                    y=y+48
                end
                if section.inline then
                    if not state.inlineHost then
                        state.inlineHost=Group(state.panel)
                        state.inlineHost.Depth:Set(function() return state.panel.Depth()+1 end)
                        state.inlineHost:DisableHitTest()
                        L(state.inlineHost):AtLeftTopIn(state.panel,24,100):Width(1080):Height(984)
                        local pageHost=state.inlineHost
                        local function LivePage()
                            return state.inlineHost==pageHost and ctx.getWindow()==ctx.root and not state.closing
                        end
                        local success,openError=pcall(function() state.inlineEditor=section.inline(pageHost,{scale=scale,setWidth=function(inlineWidth)
                                if LivePage() then SetPanelWidth(inlineWidth and (48+inlineWidth) or width) end
                            end,setHeight=function(inlineHeight)
                                if LivePage() then SetPanelHeight(inlineHeight and (100+inlineHeight+24) or height) end
                            end,setSize=function(inlineWidth,inlineHeight,columns)
                                if not LivePage() then return end
                                SetPanelSize(inlineWidth+48,inlineHeight+124,124,48,columns)
                                if LivePage() then L(pageHost):Height(state.panelHeight-124) end
                            end}) end)
                        if not success or not state.inlineEditor then
                            ctx.ReportFailure('Inline editor failed',openError)
                            memory.section=nil
                            local failedHost=state.inlineHost
                            state.inlineHost=nil
                            local cleanOk,cleanError=pcall(function() failedHost:Destroy() end)
                            if not cleanOk then ctx.ReportFailure('Failed page cleanup',cleanError) end
                            SetPanelSize(width,height)
                            Text(state.content,T('core.menu.load_failed'),0,0,C.danger)
                        else editor=state.inlineEditor end
                    end
                    if state.inlineHost then
                        local inlineTop=simpleHeight+12
                        if Visible(inlineTop,984) then
                            L(state.inlineHost):AtLeftTopIn(state.panel,24,88+inlineTop-offset)
                            local becomingVisible=not state.inlineVisible
                            state.inlineHost:Show(); state.inlineVisible=true
                            if becomingVisible and state.inlineEditor and state.inlineEditor.AfterParentShow then
                                local success,refreshError=pcall(state.inlineEditor.AfterParentShow,state.inlineEditor)
                                if not success then ctx.ReportFailure('Inline editor refresh after show failed',refreshError) end
                            end
                        else
                            local host, inlineEditor=state.inlineHost,state.inlineVisible and state.inlineEditor
                            state.inlineVisible=false
                            if inlineEditor and inlineEditor.BeforeParentHide then
                                local success,hideError=pcall(inlineEditor.BeforeParentHide,inlineEditor)
                                if not success then ctx.ReportFailure('Inline editor cleanup before hide failed',hideError) end
                            end
                            if state.inlineHost==host and not state.inlineVisible then host:Hide() end
                        end
                    end
                end
            end
            state.Render=function()
                local previousHost=state.inlineHost
                local ok,err=pcall(RenderUnsafe)
                if ok then return end
                ctx.ReportFailure('Page rendering failed',err)
                local preserveDraft=previousHost and state.inlineHost==previousHost
                if not preserveDraft then DestroyInlineHost() end
                Unbind()
                if not preserveDraft then
                    state.selected=nil
                    memory.section=nil
                end
                if state.content then
                    local content=state.content
                    state.content=nil
                    pcall(function() content:Destroy() end)
                end
                local displayed=pcall(function()
                    state.title:SetText(T('core.menu.load_failed'))
                    state.content=Group(state.panel)
                    L(state.content):AtLeftTopIn(state.panel,24,88):Width(state.panelWidth-48):Height(state.panelHeight-112)
                    Text(state.content,T('core.menu.load_failed'),0,0,C.danger)
                    state.panel:Show()
                end)
                if not displayed then state.panel:Hide() end
                if state.RenderNavigation then state.RenderNavigation() end
            end
            state.RenderNavigation=function()
                for _,item in ipairs(state.navItems) do
                    if state.focused==item then Focus(nil); break end
                end
                state.navItems={}
                if state.navigation then state.navigation:Destroy() end
                state.navigation=Group(state.scroll); L(state.navigation):AtLeftTopIn(state.scroll,0,0):Width(launcherWidth-24):Height(visibleSections*48)
                state.navigation.Depth:Set(function() return state.scroll.Depth()+1 end)
                for index=state.top,math.min(sectionCount,state.top+5) do
                    local section=sections[index]
                    local hasAccessory=section.accessory and type(section.accessory.open)=='function'
                    local item=Interactive(state.navigation,0,(index-state.top)*48,launcherWidth-24,40,function()
                        if state.selected~=nil and section.id==state.selected then return end
                    AttemptLeave('section',function()
                            if ctx.getWindow()==root and registry:Get(section.id) then
                                DestroyInlineHost()
                                SetPanelSize(width,height)
                                state.inlineVisible=false
                                local openingPanel=not state.selected and not state.accessory
                                state.inlineEditor=nil; editor=nil; state.accessory=nil; state.selected=section.id; state.contentTop=0; memory.section=section.id
                                state.RaiseWindow(state.panel); state.panel:Show(); state.RenderNavigation(); state.Render()
                                if openingPanel then
                                    Theme.AnimateOpening(state.panel,function(offset)
                                        PlacePanel(state.panel,panelPosition,offset)
                                    end)
                                end
                            end
                        end)
                    end,state.navItems,state.selected~=nil and section.id==state.selected and C.selected or C.canvas)
                    item.selected=state.selected~=nil and section.id==state.selected
                    local previous=sections[index-1]
                    if (section._claretGroup=='extension' or section._claretGroup=='legacy')
                        and previous and (previous._claretGroup=='official' or previous._claretGroup=='core') then
                        local separator=Surface(state.navigation,4,(index-state.top)*48-5,launcherWidth-32,1,C.border)
                        separator.Height:Set(hairline)
                        separator:DisableHitTest()
                    end
                    local fullTitle,titleError=ctx.SafeTitle(registry,section)
                    if titleError and not state.titleErrorReported then
                        state.titleErrorReported=true
                        ctx.ReportFailure('Launcher title lookup failed for '..tostring(section.id),titleError)
                    end
                    item.label=Text(item.control,fullTitle,0,0)
                    Font(item.label,Theme.Fonts.body,metrics.launcherText)
                    local logicalWidth=launcherWidth-40-(hasAccessory and 40 or 0)
                    local capacity=math.max(0,math.floor(logicalWidth/metrics.launcherText))
                    local shown,measureError=ctx.TruncateTitle(item.label,fullTitle,logicalWidth*ratio,capacity)
                    if measureError and not state.measureErrorReported then
                        state.measureErrorReported=true
                        ctx.ReportFailure('Launcher text measurement failed for '..tostring(section.id),measureError)
                    end
                    if shown~=fullTitle then
                        item.label:SetText(shown)
                        Tooltip.AddControlTooltip(item.control,{text=fullTitle},0,640)
                    end
                    L(item.label):AtCenterIn(item.control)
                    item.paint()
                    if hasAccessory then
                        -- Keep the row's full visual background but reserve the right edge for the gear.
                        L(item.control):Width(launcherWidth-24-40)
                        L(item.label):AtCenterIn(item.control,0,20)
                        local iconButton=Interactive(state.navigation,launcherWidth-24-40,(index-state.top)*48+2,36,36,function()
                            if ctx.getWindow()==root then Launch(section.accessory) end
                        end,state.navItems,C.transparent,true)
                        iconButton.label=Text(iconButton.control,'⚙',0,0,C.muted)
                        L(iconButton.label):AtCenterIn(iconButton.control)
                        Font(iconButton.label,Theme.Fonts.body,metrics.glyph)
                        local paint=iconButton.paint
                        iconButton.paint=function()
                            paint()
                            iconButton.label:SetColor(iconButton.hover and C.text or C.muted)
                        end
                        iconButton.paint()
                    end
                    if item.selected then Surface(item.control,0,0,4,40,C.accent):DisableHitTest()
                    else item.paint() end
                    item.paint()
                end
            end
            state.scroll=Surface(state.launcher,12,96,launcherWidth-24,visibleSections*48,C.canvas)
            function state.scroll:GetScrollValues() return 1,math.max(6,sectionCount),state.top,state.top+5 end
            function state.scroll:ScrollSetTop(axis,value)
                state.top=math.max(1,math.min(math.max(1,sectionCount-5),math.floor(value)))
                state.RenderNavigation()
            end
            function state.scroll:ScrollLines(axis,delta) self:ScrollSetTop(axis,state.top+delta) end
            function state.scroll:ScrollPages(axis,delta) self:ScrollSetTop(axis,state.top+delta*6) end
            state.scroll.HandleEvent=function(self,event)
                if event.Type=='WheelRotation' then self:ScrollLines(nil,event.WheelRotation>0 and -1 or 1) end
                return true
            end
            state.RenderNavigation()
            if initialSection then
                state.selected=initialSection; state.panel:Show(); state.RenderNavigation(); state.Render()
            end
            if sectionCount>6 then state.navigationScrollbar=UI.CreateVertScrollbarFor(state.scroll) end
            refreshNavigation=function(nextSections,nextCount)
                if ctx.getWindow()~=root or state.closing then return end
                if nextSections then sections,sectionCount=nextSections,nextCount end
                visibleSections=math.max(1,math.min(6,sectionCount))
                launcherHeight=math.min(metrics.launcherHeight,112+visibleSections*48)
                L(state.launcher):Height(launcherHeight)
                resizeLauncher(launcherWidth,launcherHeight)
                L(state.scroll):Height(visibleSections*48)
                if state.dependencyNote then L(state.dependencyNote):AtLeftTopIn(state.launcher,0,112+visibleSections*48+8) end
                state.top=math.max(1,math.min(state.top,math.max(1,sectionCount-5)))
                if sectionCount>6 and not state.navigationScrollbar then
                    state.navigationScrollbar=UI.CreateVertScrollbarFor(state.scroll)
                elseif sectionCount<=6 and state.navigationScrollbar then
                    state.navigationScrollbar:Destroy(); state.navigationScrollbar=nil
                end
                state.RenderNavigation()
            end
            local frameW,frameH,unusable=parent.Width(),parent.Height(),false
            function state.CheckGeometry()
                if state.tearingDown or state.closing or ctx.getWindow()~=root then return true end
                local w,h,p=parent.Width(),parent.Height(),Helpers.GetPixelScaleFactor()
                if w<=0 or h<=0 or p<=0 then unusable=true; state.StopHeaderDrag(); return true end
                if not unusable and w==frameW and h==frameH and p==pixel then return false end
                frameW,frameH,pixel,unusable=w,h,p,false
                state.StopHeaderDrag()
                scale=WindowScale(w,h,p,ctx.percent,groupWidth,height); ratio=scale/pixel
                L.Scale=scale
                hairline=math.max(1,L:ScaleNumber(1))
                -- Clamp this display only. Do not write a preference, dismiss a
                -- confirmation, rerender its page or replace the mounted editor.
                launcherPosition.x,launcherPosition.y=launcherPosition.saved.x,launcherPosition.saved.y
                panelPosition.x,panelPosition.y=panelPosition.saved.x,panelPosition.saved.y
                ClampPosition(launcherPosition,launcherHeight); PlacePanel(state.launcher,launcherPosition)
                ClampPosition(panelPosition,state.panelHeight); PlacePanel(state.panel,panelPosition)
                resizeLauncher(launcherWidth,launcherHeight)
                resizePanelOutline(state.panelWidth,state.panelHeight)
                if state.columns then SetPanelBackdrop(state.columns) end
                state.headerDivider.Height:Set(hairline)
                for item in pairs(managed) do
                    if IsDestroyed(item) then managed[item]=nil
                    else
                        local font=item._claretMenuFont
                        if font then item:SetFont(font[1],font[2]*ratio) end
                        if item._claretMenuOutline then item._claretMenuOutline() end
                    end
                end
                return true
            end
            -- Only the mounted menu observes geometry; a static paused match
            -- has no guaranteed game beat or preference event for a resize.
            local since=0
            root.OnFrame=function(_,delta)
                since=since+delta
                if since>=0.15 then since=0; state.CheckGeometry() end
            end
            root:SetNeedsFrameUpdate(true)
            local currentSections,currentCount=ctx.getSections()
            refreshNavigation(currentSections,currentCount)
            state.launcher:SetAlpha(0,true)
            Escape.PushEscapeHandler(RequestClose); state.escapeBound=true
        end)
        if not ok then root:Destroy(); error(err) end
        state.OnLanguageChanged=function()
            RefreshSections()
            if not state.closing then
                if state.selected then state.Render() end
                if state.accessory then state.title:SetText(state.accessory.titleKey and T(state.accessory.titleKey) or state.accessory.title or '') end
                if state.inlineEditor and state.inlineEditor.OnLanguageChanged then
                    local ok,err=pcall(state.inlineEditor.OnLanguageChanged)
                    if not ok then ReportFailure('Page language refresh failed',err) end
                end
            end
        end
        Localization.Subscribe(root,state.OnLanguageChanged)
    end
    function menu:IsOpen() return window~=nil end
    function menu:IsKeyCaptureActive() return capturing end
    function menu:Toggle()
        if window then
            if window.RequestClose then window.RequestClose() end
        else
            self:Open()
        end
    end
    function menu:Destroy()
        if disposed then return end
        disposed=true
        if actionMounting then pendingDispose=true; return end
        FinishDestroy()
    end
    return menu
end
