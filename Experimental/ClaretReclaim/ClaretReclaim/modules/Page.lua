-- One fitted F10 -> Claret page. All five settings save to the owning ReUI
-- option on a deliberate click/release, never while mounting or translating.
local Settings = import('/mods/ClaretReclaim/modules/Settings.lua')
local Theme = import('/mods/ClaretCore/modules/Theme.lua')
local Group = import('/lua/maui/group.lua').Group
local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
local Slider = import('/lua/maui/slider.lua').IntegerSlider
local UI = import('/lua/ui/uiutil.lua')
local Helpers = import('/lua/maui/layouthelpers.lua')
local thumb = '/mods/ClaretReclaim/textures/slider-thumb'

-- A MAUI mouse event's symbolic KeyCode is usable by the stock PostDragger.
-- RawKeyCode is a keyboard field too: zero or another non-mouse value is not
-- evidence of a conflicting mouse button. Only actual mouse codes can veto.
local function mouseCode(code)
    if code=='LBUTTON' or code==1 then return 1 end
    if code=='RBUTTON' or code==2 then return 2 end
    if code=='MBUTTON' or code==4 then return 4 end
end
local function primary(e)
    local m=e.Modifiers
    if m and (m.Middle or m.Right) then return false end
    local key,raw=mouseCode(e.KeyCode),mouseCode(e.RawKeyCode)
    if (key and key~=1) or (raw and raw~=1) then return false end
    return key==1 or raw==1 or (e.Type=='ButtonPress' and m and m.Left==true)
end
local function inside(c,e)
    return type(e.MouseX)=='number' and type(e.MouseY)=='number' and e.MouseX>=c.Left()
        and e.MouseX<c.Right() and e.MouseY>=c.Top() and e.MouseY<c.Bottom()
end

function Create(parent, layout, session)
    local C,M,F=session.theme.Colors,session.theme.Metrics,session.theme.Fonts
    local L=ReUI.UI.FloorLayouter(layout.scale)
    local ratio=layout.scale/Helpers.GetPixelScaleFactor()
    local width=M.coreCardWidth
    local root=Group(parent)
    L(root):Fill(parent)
    root.Depth:Set(function() return parent.Depth()+1 end)
    root:DisableHitTest(false)
    local refresh,bindings={},{}
    local built,closed,warning,status=false,false,false,nil
    local visible=false
    local cancelDrag
    local enableInput={}

    local function text(owner,x,y,color)
        local t=UI.CreateText(owner,'',M.secondaryText*ratio,F.body)
        t:SetColor(color); t:DisableHitTest()
        t.Depth:Set(function() return owner.Depth()+3 end)
        L(t):AtLeftTopIn(owner,x,y)
        return t
    end
    local function statusText()
        if warning then return session.text('failed') end
        if not session.isActive() then return session.text('inactive') end
        return ''
    end
    local function save(option,value)
        local previous=option:Get()
        if value==previous then return end
        local ok,err=pcall(function() option:Set(value); option:Save(); SavePreferences() end)
        if not ok then
            WARN('[Claret Reclaim] Could not save option: '..tostring(err))
            local restored=pcall(function() option:Set(previous); option:Save(); SavePreferences() end)
            if not restored then WARN('[Claret Reclaim] Could not restore old option') end
        end
        warning=not ok
        status:SetText(statusText())
    end
    local function add(spec,y)
        local option=session.options[spec.key]
        local h=spec.toggle and M.coreRowHeight or M.coreRowHeight+16
        local row=Bitmap(root)
        L(row):AtLeftTopIn(root,0,y):Width(width):Height(h)
        row.Depth:Set(function() return root.Depth()+1 end)
        row:SetSolidColor(C.surface)
        row:EnableHitTest(false)
        Theme.Outline(row,L,width,h,C.border)
        local label=text(row,16,spec.toggle and 10 or 3,C.text)
        local paint
        if spec.toggle then
            local draw=Theme.SettingsSwitch(row,L,width,h,ratio,true)
            paint=function() draw(Settings.Value(spec,option:Get())) end
            -- Like the stock thumb, own a release callback for the physical
            -- left button. A release event's KeyCode/Modifiers can be absent;
            -- the native dragger supplies the matched button release instead.
            local cancelPress
            row.HandleEvent=function(_,event)
                if closed or not visible then return false end
                local kind=event.Type
                if kind=='MouseEnter' then
                    if not cancelPress then row:SetSolidColor(C.hover) end
                elseif kind=='MouseExit' then
                    if cancelPress then cancelPress() end
                    row:SetSolidColor(C.surface)
                elseif kind=='ButtonPress' then
                    if cancelPress then cancelPress(); return true end
                    if cancelDrag or not primary(event) or not inside(row,event) then return true end
                    local drag=import('/lua/maui/dragger.lua').Dragger()
                    local alive=true
                    local function finish()
                        if not alive then return end
                        alive=false; cancelPress,cancelDrag=nil,nil
                        drag.OnMove=function() end; drag.OnRelease=drag.OnMove; drag.OnCancel=drag.OnMove
                        drag:Destroy()
                        if not closed and not IsDestroyed(row) then row:SetSolidColor(C.surface) end
                    end
                    cancelPress,cancelDrag=finish,finish
                    drag.OnCancel=finish
                    drag.OnMove=function(_,x,y)
                        if alive and not closed and not inside(row,{MouseX=x,MouseY=y}) then finish() end
                    end
                    drag.OnRelease=function(_,x,y)
                        if not alive or closed or not visible then return end
                        local commit=inside(row,{MouseX=x,MouseY=y})
                        finish()
                        if commit then row:SetSolidColor(C.hover); save(option,not Settings.Value(spec,option:Get())) end
                    end
                    row:SetSolidColor(C.pressed)
                    if not pcall(PostDragger,row:GetRootFrame(),'LBUTTON',drag) then finish() end
                elseif kind=='ButtonRelease' then
                    -- An unrelated direct release cannot commit the leased drag.
                    if cancelPress then cancelPress() end
                elseif kind=='ButtonDClick' then
                    if cancelPress then cancelPress() end
                else return false end
                return true
            end
            table.insert(enableInput,row)
        else
            local value=text(row,0,3,C.accentText)
            local slider=Slider(row,false,spec.min,spec.max,1,thumb..'.png',thumb..'-over.png',thumb..'-down.png')
            L(slider):AtLeftTopIn(row,16,24):Width(width-32):Height(28)
            slider.Depth:Set(function() return row.Depth()+1 end)
            value.Left:Set(function() return slider.Right()-value.Width() end)
            local hit,knob=slider._background,slider._thumb
            -- Restore only actual hit targets, never recursively enable labels,
            -- borders or transparent page/shell containers.
            slider:DisableHitTest(false)
            hit:EnableHitTest(false); knob:EnableHitTest(false)
            table.insert(enableInput,hit); table.insert(enableInput,knob)
            hit.Width:Set(slider.Width); hit.Height:Set(slider.Height); hit:SetSolidColor(C.transparent)
            hit.Depth:Set(function() return slider.Depth()+1 end)
            L(knob):Width(16):Height(24)
            knob.Depth:Set(function() return hit.Depth()+3 end)
            local track=Bitmap(hit)
            track:DisableHitTest(); track:SetSolidColor(C.border)
            L(track):AtLeftTopIn(hit,8,12):Width(width-48):Height(4)
            track.Depth:Set(function() return hit.Depth()+1 end)
            local fill=Bitmap(track)
            fill:DisableHitTest(); fill:SetSolidColor(C.selectedBorder)
            L(fill):AtLeftTopIn(track,0,0):Height(4)
            fill.Depth:Set(function() return track.Depth()+1 end)
            fill.Width:Set(function() return math.max(0,knob.Left()+knob.Width()/2-track.Left()) end)
            local pressX,pressV,painting
            local thumbEvent,hitEvent=knob.HandleEvent,hit.HandleEvent
            -- FAF's native thumb closes over the controls in its global drag
            -- callback. This page can close mid-drag: own just this dragger,
            -- and pass the documented physical button to PostDragger.
            knob.HandleEvent=function(self,event)
                if closed or not visible or event.Type=='ButtonDClick' then return true end
                if event.Type~='ButtonPress' then return thumbEvent(self,event) end
                if not primary(event) or not inside(knob,event) or cancelDrag then return true end
                pressX,pressV=event.MouseX,slider:GetValue()
                local drag=import('/lua/maui/dragger.lua').Dragger()
                local alive=true
                local function finish()
                    if not alive then return end
                    alive=false; cancelDrag=nil; pressX,pressV=nil,nil
                    drag.OnMove=function() end; drag.OnRelease=drag.OnMove; drag.OnCancel=drag.OnMove
                    drag:Destroy()
                    if not closed and not IsDestroyed(knob) then knob:SetTexture(thumb..'.png') end
                end
                cancelDrag=finish
                drag.OnCancel=function()
                    if not alive then return end
                    finish()
                    if not closed and not IsDestroyed(slider) then slider:SetValue(Settings.Value(spec,option:Get())) end
                end
                drag.OnMove=function(_,x,y)
                    if alive and not closed then slider:SetValue(slider:CalculateValueFromMouse(x,y)) end
                end
                drag.OnRelease=function(_,x,y)
                    if not alive or closed then return end
                    local n=slider:CalculateValueFromMouse(x,y)
                    finish()
                    slider:SetValue(n);slider:OnValueSet(n)
                end
                knob:SetTexture(thumb..'-down.png')
                local ok=pcall(PostDragger,slider:GetRootFrame(),'LBUTTON',drag)
                if not ok then finish() end
                return true
            end
            hit.HandleEvent=function(self,event)
                if closed or not visible or event.Type=='ButtonDClick' or (event.Type=='ButtonPress' and
                    (cancelDrag or not primary(event) or not inside(hit,event))) then return true end
                return hitEvent(self,event)
            end
            local original=slider.CalculateValueFromMouse
            slider.CalculateValueFromMouse=function(self,x,mouseY)
                local raw
                if pressX then
                    local travel=self.Width()-knob.Width()
                    if travel<=0 then return pressV end
                    local delta=(x-pressX)*(spec.max-spec.min)/travel
                    if math.abs(delta)<spec.step/2 then return pressV end
                    raw=pressV+delta
                else raw=original(self,x-knob.Width()/2,mouseY) end
                return math.max(spec.min,math.min(spec.max,spec.min+math.floor((raw-spec.min)/spec.step+.5)*spec.step))
            end
            slider.OnValueChanged=function(_,n) if not closed then value:SetText(tostring(n)) end end
            slider.OnValueSet=function(_,n) if not painting and not closed and visible then save(option,n) end end
            paint=function()
                painting=true
                local n=Settings.Value(spec,option:Get()); slider:SetValue(n); value:SetText(tostring(n))
                painting=false
            end
        end
        local function update() if not closed then label:SetText(session.text(spec.text)); paint() end end
        table.insert(refresh,update)
        table.insert(bindings,{option.OnChanged,update}); option.OnChanged:Add(update)
        update()
        return y+h+8
    end
    root.OnLanguageChanged=function()
        for _,fn in ipairs(refresh) do fn() end
        if status then status:SetText(statusText()) end
    end
    function root:BeforeParentHide()
        visible=false
        if cancelDrag then cancelDrag() end
    end
    function root:AfterParentShow()
        if closed then return end
        visible=true
        if built then
            for _,control in ipairs(enableInput) do control:EnableHitTest(false) end
            root.OnLanguageChanged(); return
        end
        built=true
        local y=0
        for _,spec in ipairs(Settings.Schema) do y=add(spec,y) end
        status=text(root,0,y,C.warning); status:SetText(statusText())
        if layout.setSize then layout.setSize(width,y+M.rowHeight) end
    end
    local previousHide=root.OnHide
    root.OnHide=function(self,hidden)
        if hidden then self:BeforeParentHide() end
        if previousHide then return previousHide(self,hidden) end
    end
    local previous=root.OnDestroy
    root.OnDestroy=function(self)
        closed=true
        if cancelDrag then cancelDrag() end
        for _,b in ipairs(bindings) do b[1]:Remove(b[2]) end
        if previous then previous(self) end
    end
    return root
end
