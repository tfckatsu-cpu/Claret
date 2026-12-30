-- Logical bounds relative to the 1080 x 920 embedded editor.
local regions={
    first={74,195,232,59}, picker={198,219,684,168}, template={198,260,662,226},
    lookup={184,280,712,196}, assignRow={192,330,668,34}, v={318,386,52,50},
    orders={264,396,552,114}, overviewTabs={44,116,992,258},
    save={892,80,164,36}, up={48,268,24,24}, rows={24,195,1023,124},
    w={164,274,52,50}, c={262,386,52,50}, f={290,330,52,50}, item={192,330,588,34},
    saveSet={888,96,168,36},
    clear={748,158,144,24}, choice={552,460,476,36}, protect={344,168,396,36},
    modes={536,244,520,112}, groups={184,324,692,150}, locks={184,324,692,78},
    layout={808,16,248,36}, compare={48,182,984,144},
}

-- Named assignments return to their diagram; numbered topics return to the
-- index. Each step specifies a text ID, tab, scene, focus area and optional click.
local chapters={
    hotbuild={
        {'powerSave','hotbuild','powerSet','save','left'},
        {'powerKey','keyboard','free','f','left'},
        {'powerAssign','keyboard','powerAssign','item','left'},
    },
    contexts={
        {'airSave','contexts','airSet','saveSet','left'},
        {'airKey','keyboard','free','c','left'},
        {'airAssign','keyboard','airAssign','item','left'},
    },
    {
        {'cell','hotbuild','new','first','left'},
        {'pick','hotbuild','pick','picker'},
        {'name','hotbuild','draft','save'},
        {'press','keyboard','free','w','left'},
        {'assign','keyboard','presets','item','left'},
    },
    {
        {'order','hotbuild','order','up','left'},
        {'cycle','hotbuild','swapped','rows'},
        {'checklist','hotbuild','overview','overviewTabs'},
    },
    {
        {'templates','hotbuild','templates','template'},
        {'queues','hotbuild','queue','template'},
    },
    {
        {'both','keyboard','shiftpick','assignRow'},
        {'plus','keyboard','presets','assignRow'},
        {'removekey','keyboard','bothKeys','w','right'},
    },
    {
        {'unlink','keyboard','pair','clear','left'},
        {'search','keyboard','search','lookup'},
        {'extra','keyboard','double','orders'},
        {'tapRun','keyboard','tapRun','v'},
    },
    {
        {'select','contexts','noselection','choice','left'},
        {'shot','contexts','shot','choice','left'},
        {'protect','contexts','override','protect','left'},
        {'contextRun','keyboard','contextRun','c'},
    },
    {
        {'inherit','contexts','inherit','modes'},
        {'chain','contexts','chain','modes'},
    },
    {
        {'idleRun','keyboard','idleRun','w'},
        {'tools','keyboard','exclusive','groups'},
        {'lock','keyboard','locks','locks'},
    },
    {
        {'layout','keyboard','bound','layout','left'},
        {'compare','keyboard','layout','compare'},
    },
}

local function T(key,a,b,c)
    return ReUI.ClaretCore.Localization.Text('hotbuild.tour.'..key,a,b,c)
end

function Open(root,scale,selectPage,exit,initialPage)
    local Theme=import('/mods/ClaretCore/modules/Theme.lua')
    local C,M=Theme.Colors,Theme.Metrics
    local UI=import('/lua/ui/uiutil.lua')
    local Bitmap=import('/lua/maui/bitmap.lua').Bitmap
    local L=ReUI.UI.FloorLayouter(scale)
    local ratio=scale/import('/lua/maui/layouthelpers.lua').GetPixelScaleFactor()
    local state={chapter=0,index=1,assigned={},form={name='Start',pick='',search=''},
        page=initialPage=='contexts' and 'contexts' or 'hotbuild',playback={time=0}}
    local Render,Go,Home
    local function Panel(parent,x,y,w,h,fill,depth)
        local panel=Bitmap(parent)
        L(panel):AtLeftTopIn(parent,x,y):Width(w):Height(h)
        panel.Depth:Set(function() return parent.Depth()+(depth or 1) end)
        panel:SetSolidColor(fill)
        panel.HandleEvent=function() return true end
        return panel
    end
    local function Text(parent,value,x,y,size,color,heading)
        local label=UI.CreateText(parent,value,size*ratio,heading and Theme.Fonts.heading or Theme.Fonts.body)
        L(label):AtLeftTopIn(parent,x,y)
        label.Depth:Set(function() return parent.Depth()+3 end)
        label:SetColor(color or C.text)
        label:DisableHitTest()
        return label
    end
    local function Paragraph(parent,value,x,y,width,size,color)
        local line=''
        local label=Text(parent,'',x,y,size,color)
        for word in string.gmatch(value,'%S+') do
            local joined=line=='' and word or line..' '..word
            if line~='' and label:GetStringAdvance(joined)>width*scale then
                label:SetText(line)
                y=y+size+7
                label=Text(parent,'',x,y,size,color)
                line=word
            else line=joined end
        end
        label:SetText(line)
        return y+size+7
    end
    local function Button(parent,title,x,y,w,callback,primary)
        local fill=primary and C.accent or C.raised
        local button=Panel(parent,x,y,w,M.buttonHeight,fill,4)
        local border=Theme.Outline(button,L,w,M.buttonHeight,primary and C.selectedBorder or C.border)
        local label=Text(button,title,0,0,M.buttonText,C.text,true)
        L(label):AtCenterIn(button)
        local owner=state.overlay
        local selected=false
        local function Rest()
            button:SetSolidColor(selected and C.selected or fill)
            border(selected and C.accentText or primary and C.selectedBorder or C.border)
        end
        function button:SetCurrent(active)
            selected=active
            label:SetText((active and '›  ' or '')..title)
            label:SetColor(active and C.accentText or C.text)
            Rest()
        end
        function button:SetAction(value,emphasize)
            primary=emphasize
            fill=primary and C.accent or C.raised
            label:SetText(value)
            Rest()
        end
        button.HandleEvent=function(self,event)
            if owner~=state.overlay then return true end
            if event.Type=='MouseEnter' or event.Type=='ButtonRelease' then
                self:SetSolidColor(primary and C.accentHover or C.hover); border(C.accentText)
            elseif event.Type=='MouseExit' then Rest()
            elseif (event.Type=='ButtonPress' or (event.Type=='ButtonDClick' and title=='W'))
                and event.Modifiers and event.Modifiers.Left then
                self:SetSolidColor(C.pressed)
                callback()
            end
            return true
        end
        return button
    end
    local function Next()
        local chapter=state.chapter
        if state.index<table.getn(chapters[chapter]) then Go(chapter,state.index+1)
        else
            state.resume=nil
            state.page=type(chapter)=='string' and chapter or 'keyboard'
            state.playback={time=0}
            Go(0,1)
        end
    end
    local function Back() Go(state.chapter,state.index-1) end
    local function Demo(view)
        local page=state.page
        local key=page=='contexts' and 'C' or 'F'
        selectPage(page)
        local flow=import('/mods/ClaretHotbuild/modules/TutorialFlow.lua')
        flow.Show({view=view,theme=Theme,layout=L,files=UI.UIFile,panel=Panel,
            text=Text,button=Button,t=T},page,state.playback)
        Button(view,T('flow.assign',key),48,824,228,function() Go(page,1) end,true)
        Button(view,T('home'),288,824,156,Home)
        if state.assigned[page] then Text(view,T('bound',key),468,832,M.secondaryText,C.success) end
        local other=page=='contexts' and 'hotbuild' or 'contexts'
        Button(view,T('flow.'..other),772,824,260,function() root.GoPage(other) end)
        Text(view,T('safe'),48,876,M.secondaryText,C.muted)
    end
    local function Contents(view)
        selectPage('keyboard')
        Panel(view,64,36,5,30,C.accent)
        Text(view,T('title'),88,36,M.title,C.text,true)
        Text(view,T('safe'),64,76,M.buttonText,C.muted)
        Button(view,T('flow.hotbuild'),64,136,260,function() root.GoPage('hotbuild') end)
        Button(view,T('flow.contexts'),336,136,260,function() root.GoPage('contexts') end)
        Button(view,T('start'),756,136,260,function() Go(1,1) end,true)
        Text(view,T('topics'),64,220,M.heading,C.text,true)
        if state.assigned[1] then Text(view,T('bound','W'),756,188,M.secondaryText,C.success) end
        for i=2,table.getn(chapters) do
            local number=i
            local x=64+math.mod(i-2,2)*484
            local y=264+math.floor((i-2)/2)*124
            local row=Panel(view,x,y,468,84,C.surface)
            local border=Theme.Outline(row,L,468,84,C.border)
            Text(row,T('intro'..i),20,14,M.heading,C.text,true)
            Text(row,T('sub'..i),20,46,M.secondaryText,C.muted)
            Text(row,'›',432,26,M.title,C.accentText,true)
            row.HandleEvent=function(self,event)
                if view~=state.overlay then return true end
                if event.Type=='MouseEnter' then self:SetSolidColor(C.hover); border(C.selectedBorder)
                elseif event.Type=='MouseExit' then self:SetSolidColor(C.surface); border(C.border)
                elseif event.Type=='ButtonPress' and event.Modifiers and event.Modifiers.Left then
                    self:SetSolidColor(C.pressed); Go(number,1)
                end
                return true
            end
        end
        if state.resume then
            local resume=state.resume
            Button(view,T('resume',T('intro'..resume.chapter)),64,824,468,function() Go(resume.chapter,resume.index) end,true)
        end
        Button(view,T('finish'),776,824,240,exit)
    end
    local function Focus(view,rect,mode,id)
        local x,y,w,h=rect[1]-4,rect[2]-4,rect[3]+8,rect[4]+8
        Panel(view,0,0,1080,y,C.scrim)
        Panel(view,0,y,x,h,C.scrim)
        Panel(view,x+w,y,1080-x-w,h,C.scrim)
        Panel(view,0,y+h,1080,920-y-h,C.scrim)
        local target=Panel(view,x,y,w,h,C.transparent)
        local edge=Theme.Outline(target,L,w,h,C.accentText)
        if not mode then return end
        local bar=Panel(target,0,0,4,h,C.accentText)
        bar:DisableHitTest()
        target.HandleEvent=function(self,event)
            if state.overlay~=view then return true end
            if event.Type=='MouseEnter' then edge(C.text); bar:SetSolidColor(C.text)
            elseif event.Type=='MouseExit' then edge(C.accentText); bar:SetSolidColor(C.accentText)
            elseif event.Type=='ButtonPress' and event.Modifiers then
                if (mode=='right' and event.Modifiers.Right) or (mode=='left' and event.Modifiers.Left) then
                    if id=='assign' or id=='powerAssign' or id=='airAssign' then state.assigned[state.chapter]=true end
                    Next()
                end
            end
            return true
        end
    end
    -- Keep all input in the tutorial overlay apart from the sample Edit.
    -- A hit area is deliberately smaller than the outline on choice tasks.
    local function Practice(view,card,step,y)
        local id=step[1]
        local ctx={id=id,view=view,sample=state.sample,bounds=regions[step[4]],exit=exit,next=Next}
        local done,marker
        ctx.live=function() return state.overlay==view end
        ctx.ready=function() return done==true end
        local buttons=id=='cycle' or id=='contextRun'
        local messageY=y+(buttons and 64 or 12)
        ctx.bottom=messageY+M.buttonHeight
        local feedback=Panel(card,28,messageY,856,M.buttonHeight,C.raised)
        local stripe=Panel(feedback,0,0,4,M.buttonHeight,C.text)
        local message=Text(feedback,'',16,8,M.buttonText)
        feedback:Hide()
        ctx.say=function(key,success)
            if not ctx.live() then return end
            done=success
            local color=success and C.success or success==false and C.warning or C.text
            stripe:SetSolidColor(color)
            message:SetColor(color)
            message:SetText(T('try.'..key))
            feedback:Show()
            if ctx.update then ctx.update(done) end
        end
        ctx.hit=function(bounds,press,hover,double)
            local area=Panel(view,bounds[1],bounds[2],bounds[3],bounds[4],C.transparent,3)
            local border=Theme.Outline(area,L,bounds[3],bounds[4],C.transparent)
            area.HandleEvent=function(self,event)
                if not ctx.live() then return true end
                if event.Type=='MouseEnter' or event.Type=='MouseExit' then
                    local inside=event.Type=='MouseEnter'
                    border(inside and C.text or C.transparent)
                    if hover then hover(inside) end
                elseif (event.Type=='ButtonPress' or (double and event.Type=='ButtonDClick'))
                    and event.Modifiers and event.Modifiers.Left then
                    press()
                end
                return true
            end
            return area
        end
        ctx.mark=function(bounds)
            if marker then marker:Destroy(); marker=nil end
            if not bounds then return end
            marker=Panel(view,bounds[1],bounds[2],bounds[3],bounds[4],C.transparent,3)
            marker:DisableHitTest()
            Theme.Outline(marker,L,bounds[3],bounds[4],C.success)
        end
        local selectors={}
        ctx.button=function(key,x,width,fn,primary)
            local button=Button(card,key=='W' and key or T('try.'..key),x,y+12,width,fn,primary)
            if not primary then selectors[key]=button end
        end
        ctx.select=function(current)
            for key,button in pairs(selectors) do button:SetCurrent(current==key) end
        end
        if id=='tapRun' then
            local bar=Panel(card,28,ctx.bottom,856,4,C.accentText)
            bar:DisableHitTest()
            bar:Hide()
            ctx.timer=function(started,window)
                bar:SetNeedsFrameUpdate(false)
                if not started then bar:Hide(); return end
                L(bar):Width(856)
                bar:Show()
                bar.OnFrame=function(self)
                    if not ctx.live() then self:SetNeedsFrameUpdate(false); return end
                    local left=window-(GetSystemTimeSeconds()-started)
                    if left<=0 then
                        self:SetNeedsFrameUpdate(false)
                        self:Hide()
                        ctx.say('expired',false)
                    else L(self):Width(math.max(1,math.floor(856*left/window))) end
                end
                bar:SetNeedsFrameUpdate(true)
            end
        end
        import('/mods/ClaretHotbuild/modules/TutorialPractice.lua').Mount(ctx)
        return ctx
    end
    local function Lesson(view,step)
        local key='step.'..step[1]
        local rect,mode=regions[step[4]],step[5]
        Focus(view,rect,mode,step[1])
        local card=Panel(view,84,0,912,200,C.surface,8)
        local count=table.getn(chapters[state.chapter])
        Text(card,T('progress',T('intro'..state.chapter),state.index,count),28,18,M.buttonText,C.accentText,true)
        local y=Paragraph(card,T(key,state.sample.name),28,52,856,M.heading)
        local practice
        if not mode then
            practice=Practice(view,card,step,y)
            y=practice.bottom
        end
        y=y+20
        local navX=28
        if state.index>1 then
            Button(card,T('back'),navX,y,132,Back)
            navX=navX+144
        end
        Button(card,T('home'),navX,y,144,Home)
        local advance=Button(card,T('skip'),684,y,200,Next)
        if practice then
            local title=state.index==count and 'done' or 'next'
            practice.update=function(done) advance:SetAction(T(done and title or 'skip'),done==true) end
            practice.update(practice.ready())
            Button(card,T('restart'),navX+156,y,120,function()
                if state.form[step[1]] then state.form[step[1]]=step[1]=='name' and 'Start' or '' end
                state.example=nil
                Render()
            end)
        end
        local height=y+64
        local top=rect[2]+rect[4]+height+44<=920 and 920-height-20 or 20
        L(card):AtLeftTopIn(view,84,top):Height(height)
        Theme.Outline(card,L,912,height,C.selectedBorder)
        Panel(card,0,0,math.floor(912*state.index/count),4,C.accentText)
    end

    Panel(root,0,0,1080,920,C.canvas,0)
    local function ClearScene()
        if state.sample and state.sample.field then state.sample.field:AbandonKeyboardFocus() end
        if state.scene then state.scene:Destroy(); state.scene=nil end
        state.example,state.sample=nil,nil
    end
    local function StopOverlay()
        local view=state.overlay
        state.overlay=nil
        if view and view.OnFrame then
            view:SetNeedsFrameUpdate(false)
            view.OnFrame=nil
        end
        return view
    end
    local function Draw()
        local old=StopOverlay()
        if old then old:Destroy() end
        local chapter=chapters[state.chapter]
        local step=chapter and chapter[state.index]
        if not step or state.example~=step[3] then ClearScene() end
        local view=Panel(root,0,0,1080,920,C.transparent,200)
        state.overlay=view
        if state.chapter==0 and state.page~='keyboard' then Demo(view)
        elseif state.chapter==0 then Contents(view)
        else
            selectPage(step[2])
            if not state.scene then
                local scenes=import('/mods/ClaretHotbuild/modules/TutorialScenes.lua')
                state.sample={form=state.form,name=state.form.validName or 'Start'}
                state.scene=scenes.Create(root,scale,step[2],step[3],state.sample)
                state.example=step[3]
            end
            Lesson(view,step)
        end
    end
    Render=function()
        local ok,err=pcall(Draw)
        if not ok then
            exit()
            WARN('[Claret Hotbuild] Tutorial step failed: '..tostring(err))
        end
    end
    Go=function(chapter,index)
        state.chapter,state.index=chapter,index
        Render()
    end
    Home=function()
        if chapters[state.chapter] then state.resume={chapter=state.chapter,index=state.index} end
        state.page='keyboard'
        Go(0,1)
    end
    root.GoPage=function(id)
        if id=='keyboard' then Home()
        elseif id=='hotbuild' or id=='contexts' then
            if chapters[state.chapter] then state.resume={chapter=state.chapter,index=state.index} end
            state.page=id
            state.playback={time=0}
            Go(0,1)
        end
    end
    root.OnLanguageChanged=function() ClearScene(); Render() end
    local oldDestroy=root.OnDestroy
    root.OnDestroy=function(self)
        StopOverlay()
        ClearScene()
        oldDestroy(self)
    end
    Draw()
end
