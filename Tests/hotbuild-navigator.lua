-- Navigator routing and embedded-editor lifecycle; mocked Maui controls do not verify FAF rendering.
table.getn = function(t) return #t end
local objects = {}
local localization = dofile('Tests/localization-test-helper.lua')
local function variable(value)
    return setmetatable({value=value, Set=function(self,v) self.value=v end}, {__call=function(self)
        if type(self.value)=='function' then return self.value() end
        return self.value
    end})
end
local methods={}
local focused,seconds=nil,10
function methods:SetSolidColor(value) self.color=value end
function methods:SetColor(value) self.textColor=value end
function methods:SetText(value)
    self.text=value
    if self.OnTextChanged then self:OnTextChanged(value) end
end
function methods:GetText() return self.text or '' end
function methods:GetStringAdvance(value) return utf8.len(value)*9 end
function methods:SetNeedsFrameUpdate(active) self.watching=active end
function methods:SetAlpha(value) self.alpha=value end
function methods:SetTexture(value) self.texture=value end
function methods:AcquireFocus() focused=self end
function methods:AbandonKeyboardFocus() if focused==self then focused=nil end end
function methods:DisableHitTest() self.disabled=true end
function methods:Hide() self.hidden=true end
function methods:Show() self.hidden=false end
function methods:OnDestroy() end
function methods:Destroy()
    if self.destroyed then return end
    self.destroyed=true
    self:OnDestroy()
    for _,child in ipairs(self.children) do child:Destroy() end
end
local mt={__index=methods}
local function control(parent, text)
    local c = {parent=parent, text=text, Width=variable(0), Height=variable(0), Depth=variable(0),
        Left=variable(0), Top=variable(0),children={}}
    setmetatable(c,mt)
    if parent then table.insert(parent.children,c) end
    objects[#objects+1]=c
    return c
end
local layout=setmetatable({ScaleNumber=function(_,value) return value end}, {__call=function(_,c)
    local l={}
    function l:Width(w) c.Width:Set(w); return self end
    function l:Height(h) c.Height:Set(h); return self end
    function l:AtLeftTopIn(parent,x,y) c.x=x; c.y=y; c.centered=false; return self end
    function l:AtCenterIn(parent) c.centered=true; return self end
    return l
end})
local escapes={}
local modules={
    ['/lua/maui/group.lua']={Group=control},
    ['/lua/maui/bitmap.lua']={Bitmap=control},
    ['/lua/maui/layouthelpers.lua']={GetPixelScaleFactor=function() return 1 end},
    ['/lua/ui/uiutil.lua']={bodyFont='Arial',CreateText=control,SetupEditStd=function() end,UIFile=function(id) return id end},
    ['/lua/maui/edit.lua']={Edit=control},
    ['/lua/ui/controls/combo.lua']={},
    ['/lua/keymap/unitkeygroups.lua']={unitkeygroups={}},
    ['/lua/ui/game/tooltip.lua']={DestroyMouseoverDisplay=function() end,
        AddAutoUpdatedControlTooltip=function(c,title) c.tooltip=title end},
    ['/lua/ui/dialogs/eschandler.lua']={
        PushEscapeHandler=function(fn) table.insert(escapes,fn) end,
        PopEscapeHandler=function() assert(table.remove(escapes)) end,
    },
}
local themeModule=setmetatable({},{__index=_G})
themeModule.import=function(path) return assert(modules[path],path) end
assert(loadfile('../mods/ClaretCore/modules/Theme.lua','t',themeModule))()
modules['/mods/ClaretCore/modules/Theme.lua']=themeModule
local env=setmetatable({
    ReUI={UI={FloorLayouter=function() return layout end},ClaretCore={Localization=localization}},
    LOG=function() end,WARN=function(message) error(message) end,
    GetSystemTimeSeconds=function() return seconds end,
    IsDestroyed=function(c) return c.destroyed end,
    import=function(path) return assert(modules[path],path) end,
},{__index=_G})
local navigatorModule=setmetatable({},{__index=env})
assert(loadfile('../mods/ClaretHotbuild/modules/Navigator.lua','t',navigatorModule))()

local parent=control(nil)
local opens, children={},{}
local function page(id)
    return {id=id,title=id,open=function(host,embedded)
        opens[#opens+1]={id=id,host=host,scale=embedded.scale,resize=embedded.setHeight}
        local child=control(host)
        child.CanLeave=function(intent,continuation)
            child.pending=continuation
            return false
        end
        children[id]=child
        return child
    end}
end
local requestedHeight
local root=navigatorModule.Create(parent,{scale=1,setHeight=function(value) requestedHeight=value end},{page('keyboard'),page('hotbuild'),page('contexts')})
assert(root and #opens==0,'the remembered page is built only when the host is on screen')
root.AfterParentShow()
assert(#opens==1 and opens[1].id=='keyboard','first page opens once the host is shown')
root.AfterParentShow()
assert(#opens==1,'later visibility changes keep the current page')
local content=opens[1].host
assert(root.Width()==1080 and root.Height()==984,'wrapper remains within inline host bounds')
assert(content.y==56 and content.Height()<=920 and content.x>=0 and content.x+content.Width()<=1080,
    'embedded viewport is centered and stays inside wrapper')
assert(920*opens[1].scale<=content.Height()+0.001,'full-height child editor fits its viewport')
opens[1].resize(570)
assert(math.abs(requestedHeight-(56+570*opens[1].scale))<0.01, 'keyboard height is forwarded with navigation spacing and scale')
local tabs={}
local toggle
for _,object in ipairs(objects) do
    if object.parent==root and object.HandleEvent then
        if object.x==888 then toggle=object else tabs[#tabs+1]=object end
    end
end
assert(#tabs==3,'three page tabs were created')
local checkMultifunctionEntry
if toggle then
    dofile('Tests/hotbuild-editor-controls-helper.lua').Load(modules,control)
    for _,name in ipairs({'Tutorial','TutorialFlow','TutorialScenes','TutorialPractice','ContextModel','ContextActions','ContextEditor',
        'Equivalents','Editor','AssignmentOverview','KeyboardEditor'}) do
        local path='/mods/ClaretHotbuild/modules/'..name..'.lua'
        local loaded=setmetatable({},{__index=env})
        assert(loadfile('..'..path,'t',loaded))()
        modules[path]=loaded
    end
    local function click(button,right)
        assert(button and not button.destroyed and not button.hidden,'visible button required')
        button:HandleEvent({Type='ButtonPress',Modifiers={Left=not right,Right=right}})
    end
    local function find(parent,title)
        for _,child in ipairs(parent.children) do
            if not child.hidden and not child.destroyed then
                if child.text==title or (child.text and #child.text>64 and string.sub(title,1,#child.text)==child.text) then return child.parent end
                local hit=find(child,title)
                if hit then return hit end
            end
        end
    end
    local function label(id,...)
        local key='hotbuild.tour.'..id
        assert(localization.Tables.hotbuild[localization.language][key],key)
        return localization.Text(key,...)
    end
    local function action(id)
        local button=assert(find(root,label(id)),id)
        click(button)
    end
    local height=requestedHeight
    click(toggle)
    assert(content.hidden and not requestedHeight and #escapes==1 and not children.keyboard.pending)
    local function diagram(id)
        local view=assert(find(root,label('flow.'..id)),id)
        assert(view.OnFrame and view.watching,'animation starts with the diagram')
        return view
    end
    local function images(root,part,size)
        local count=0
        for _,child in ipairs(root.children) do
            if not child.hidden and not child.destroyed then
                if child.texture and string.find(child.texture,part,1,true) and (not size or child.Width()==size) then
                    count=count+1
                end
                count=count+images(child,part,size)
            end
        end
        return count
    end
    local function demo()
        local model=env.import('/mods/ClaretHotbuild/modules/ContextModel.lua').Create(nil,
            env.import('/mods/ClaretHotbuild/modules/ContextActions.lua'))
        assert(model:Put({id='air',name='Air',rows=env.import('/mods/ClaretHotbuild/modules/TutorialFlow.lua').Air}))
        assert(model:ResolveRow('air','empty').action=='select_fighters' and model:ResolveAction('air','fighter')=='patrol'
            and model:ResolveAction('air','acu')=='overcharge','the illustrated binding works in the context model')
        local view=diagram('build')
        local cap=assert(find(view,'F')).parent
        local rest=cap.y
        local count=#objects
        view:OnFrame(0.6)
        assert(cap.y>rest,'the key moves before the result')
        view:OnFrame(0.6)
        assert(cap.y==rest and images(view,'ueb1101_icon.dds',38)==1)
        view:OnFrame(2.8)
        assert(images(view,'ueb1201_icon.dds',118)==1)
        view:OnFrame(2.8)
        assert(images(view,'ueb1301_icon.dds',158)==1 and images(view,'ueb1105_icon.dds',38)==0)
        view:OnFrame(2.8)
        assert(find(view,label('flow.full')) and images(view,'ueb1105_icon.dds',38)==16)
        assert(#objects==count,'animation reuses its controls')
        action('flow.pause')
        assert(not view.watching)
        localization.SetLanguage(localization.language=='ru' and 'en' or 'ru')
        assert(view.destroyed and not view.watching)
        view=assert(find(root,label('flow.build')))
        assert(not view.watching and find(view,label('flow.full')),'language change keeps the paused template')
        action('flow.play')
        assert(view.watching)
        view:OnFrame(2.8)
        assert(images(view,'ueb1101_icon.dds',38)==1 and images(view,'ueb1105_icon.dds',38)==0)
        action('flow.replay')
        assert(find(view,label('flow.cursor')) and images(view,'ueb1101_icon.dds',38)==0)
        action('flow.contexts')
        assert(view.destroyed and not view.watching)
        view=diagram('multi')
        count=#objects
        local function visible()
            for _,part in ipairs({'uea0303_icon.dds','patrol_btn_up.dds','uel0001_icon.dds','overcharge_btn_up.dds'}) do
                assert(images(view,part)==1,'both paths stay visible: '..part)
            end
        end
        visible()
        local shared=assert(find(view,'C')).parent
        local up=shared.y
        for i,result in ipairs({'select','route','fire'}) do
            view:OnFrame(i==1 and 0.6 or 2.9)
            assert(shared.y>up,'the same C key moves for both fighter actions and the ACU branch')
            view:OnFrame(0.7)
            assert(shared.y==up and find(view,label('flow.'..result)))
        end
        visible()
        view:OnFrame(2.5); assert(find(view,label('flow.select')))
        assert(#objects==count and not focused and #escapes==1)
        action('flow.hotbuild')
        assert(view.destroyed and not view.watching)
    end
    demo()
    localization.SetLanguage('ru')
    action('home')
    action('start')
    -- Check the hole against the actual editor controls at rest, including
    -- centered popups. A moved or empty choice must not become a dead target.
    local function hitsControl(parent,ox,oy,x,y,w,h,shield)
        for _,c in ipairs(parent.children) do
            if c~=shield and not c.hidden and not c.destroyed then
                local left=ox+(c.centered and (parent.Width()-c.Width())/2 or c.x or 0)
                local top=oy+(c.centered and (parent.Height()-c.Height())/2 or c.y or 0)
                -- FAF layout rows expose their chord as a tooltip. The tutorial
                -- owns the exercise click on these read-only preview rows.
                local previewRow=c.tooltip and w==952 and h==29 and c.tooltip()~=''
                if (c.HandleEvent or previewRow) and not c.disabled and math.abs(left-x)<1 and math.abs(top-y)<1
                    and c.Width()==w and c.Height()==h then return c end
                local hit=hitsControl(c,left,top,x,y,w,h,shield)
                if hit then return hit end
            end
        end
    end
    local function lesson()
        local card=assert(find(root,label('home')),'missing topics button').parent
        local view=card.parent
        local target
        for _,item in ipairs(view.children) do
            if item.color==themeModule.Colors.transparent then target=item; break end
        end
        assert(target and card.y>=0 and card.y+card.Height()<=920,'bounded lesson')
        assert(card.y>=target.y+target.Height() or card.y+card.Height()<=target.y,'target remains uncovered')
        return view,target
    end
    action('skip')
    action('back')
    assert(find(root,label('step.cell')))
    action('home')
    click(assert(find(root,label('resume',label('intro1')))))
    localization.SetLanguage('en')
    assert(find(root,label('step.cell')))
    localization.SetLanguage('ru')
    local function area(view,x,y)
        for _,c in ipairs(view.children) do
            if c.x==x and c.y==y and c.HandleEvent and not c.hidden and not c.destroyed then return c end
        end
        error('missing practice control at '..x..','..y)
    end
    local function practice(view,step,last)
        for _,c in ipairs(view.children) do
            if not c.hidden and not c.disabled and c.color==themeModule.Colors.transparent and c.Depth()==view.Depth()+3 then
                assert(hitsControl(view.parent,0,0,c.x,c.y,c.Width(),c.Height(),view),
                    'exercise outside its actual control at step '..step..' '..c.x..','..c.y)
            end
        end
        local function press(x,y) click(area(view,x,y)) end
        local function feedback(key)
            assert(find(view,label('try.'..key)),'missing feedback '..key..' on step '..step)
        end
        if step=='name' then
            press(344,80)
            focused:SetText('Тест'); feedback('latin')
            press(892,80); assert(not view.destroyed,'cannot save an invalid name')
            focused:SetText('  '); feedback('emptyName')
            focused:SetText('Base1'); feedback('named')
            press(892,80)
        elseif step=='pick' then
            press(198,219)
            focused:SetText('absent'); feedback('noBuildings')
            focused:SetText('ueb0102'); press(198,260); feedback('airWrong')
            focused:SetText('ueb1101'); press(198,260); feedback('energyWrong')
            focused:SetText('0101'); press(198,260)
        elseif step=='cycle' then
            local function w() local b=assert(find(view,'W')); click(b) end
            w(); feedback('power'); w(); feedback('place')
            w(); feedback('power')
        elseif step=='templates' or step=='queues' then
            local row=area(view,198,260)
            row:HandleEvent({Type='MouseEnter'})
            feedback(step=='templates' and 'twoPower' or 'twoEngineers')
            assert(find(view.parent,step=='templates' and 'Power x2' or 'Engineers x2'))
            row:HandleEvent({Type='MouseExit'})
        elseif step=='checklist' then
            press(44,116); feedback('freeItems')
            press(292,116); feedback('assignedItems')
            assert(find(view.parent,'Base1'),'overview contains the custom name')
        elseif step=='both' then
            press(788,330); feedback('shiftAlready'); press(192,330); feedback('shiftOnly')
        elseif step=='plus' then
            press(192,330); feedback('plainOnly'); press(788,330); feedback('shiftBoth')
        elseif step=='search' then
            press(184,280); focused:SetText('missing'); feedback('noActions')
            focused:SetText('ACU'); feedback('acuFound')
            assert(hitsControl(view.parent,0,0,192,330,588,34,view),'ACU result is selectable')
            press(192,330)
        elseif step=='extra' then
            press(264,396); feedback('move'); press(264,476); feedback('patrol'); press(264,436)
        elseif step=='tapRun' then
            press(318,386); feedback('armed')
            local bar
            for _,c in ipairs(view.children) do for _,child in ipairs(c.children) do
                if child.OnFrame and child.watching then bar=child end
            end end
            assert(bar and bar.Width()==856)
            seconds=seconds+0.75; bar:OnFrame(); assert(bar.Width()==428)
            seconds=seconds+0.85; bar:OnFrame()
            assert(not bar.watching and bar.hidden); feedback('expired')
            press(318,386); feedback('late')
            seconds=seconds+0.5
            area(view,318,386):HandleEvent({Type='ButtonDClick',Modifiers={Left=true}})
            feedback('fired'); assert(not bar.watching and bar.hidden)
        elseif step=='contextRun' then
            press(262,386); feedback('selected')
            area(view,262,386):HandleEvent({Type='ButtonDClick',Modifiers={Left=true}})
            feedback('shot')
            action('try.tank'); press(262,386); feedback('replaced')
            seconds=seconds+10; press(262,386); feedback('shot')
            assert(find(view,label('done')),'comparing builders is optional')
            action('try.engineer'); press(262,386); feedback('kept')
        elseif step=='inherit' then
            press(804,308); feedback('disableFirst'); press(680,308); feedback('disabled')
            press(804,308); feedback('restored')
        elseif step=='chain' then
            local source=assert(hitsControl(view.parent,0,0,552,308,120,36,view))
            assert(source.tooltip()==localization.Text('hotbuild.context.empty'),'chain points to No selection')
            press(552,308); feedback('source')
            assert(source.hidden,'source jump leaves the reserved extractor row')
        elseif step=='idleRun' then
            press(164,274); feedback('idleOne'); press(164,274); feedback('idleTwo')
        elseif step=='tools' then
            press(192,330); feedback('storage'); press(192,366); feedback('marker')
            press(192,438); feedback('locks'); press(192,402); feedback('rings')
        elseif step=='lock' then
            press(192,330)
            if not find(view,label('try.lockOne')) then feedback('lockGroup'); press(192,366) end
            feedback('lockOne')
        elseif step=='compare' then
            press(64,280); feedback('emptyKey'); press(64,250); feedback('replaceW')
        else error('missing exercise at step '..step) end
        if not view.destroyed then
            local advance=assert(find(view,label(last and 'done' or 'next')),step)
            click(advance)
        end
        assert(not focused,'practice field released on navigation')
    end
    action('skip')
    action('skip')
    local input=area(lesson(),344,80)
    click(input); focused:SetText('First')
    focused:OnEscPressed()
    assert(not focused and not content.hidden and #escapes==0,'Esc exits from the focused exercise field')
    click(toggle); action('home'); action('start'); action('skip'); action('skip')
    click(area(lesson(),344,80))
    assert(focused:GetText()=='Start','reopening offers a usable preset without typing')
    focused:SetText('First')
    action('restart')
    assert(not focused and find(root,label('try.named')))
    click(area(lesson(),892,80))
    action('skip')
    assert(find(root,'Start'),'Restart restores the default name')
    action('skip')
    assert(find(root,label('title')) and not find(root,label('bound','W')),'skipping assignment returns home without claiming success')
    -- Take the shortest route without touching the name or search fields.
    action('start')
    local function hitTarget()
        local _,target=lesson()
        click(target)
    end
    hitTarget()
    local picker=lesson()
    for i=0,2 do
        local y=260+i*43
        local row=hitsControl(picker.parent,0,0,198,y,662,41,picker)
        if row and find(row,label('factory')) then click(area(picker,198,y)); break end
    end
    assert(picker.destroyed and not focused,'land factory selectable without typing')
    click(area(lesson(),892,80))
    hitTarget()
    assert(find(root,'Start'))
    hitTarget()
    assert(find(root,label('bound','W')) and not focused,'five clicks assign the practice W')
    action('finish')
    click(toggle)
    local topics={
        {'cell','pick','name','press','assign'},
        {'order','cycle','checklist'},
        {'templates','queues'},
        {'both','plus','removekey'},
        {'unlink','search','extra','tapRun'},
        {'select','shot','protect','contextRun'},
        {'inherit','chain'},
        {'idleRun','tools','lock'},
        {'layout','compare'},
    }
    for _,language in ipairs({'ru','en'}) do
      localization.SetLanguage(language)
      for _,sample in ipairs({{'build','F','Power','powerSave','powerKey','powerAssign'},
                               {'multi','C','Air','airSave','airKey','airAssign'}}) do
        if sample[2]=='C' then click(tabs[3]) end
        local view=diagram(sample[1])
        click(assert(find(view,label('flow.assign',sample[2]))))
        assert(view.destroyed and not view.watching)
        for i=4,6 do
            local shield,target=lesson()
            assert(find(shield,label('step.'..sample[i])),sample[i])
            local control=assert(hitsControl(shield.parent,0,0,target.x+4,target.y+4,
                target.Width()-8,target.Height()-8,shield),sample[i])
            if i==5 then assert(find(control,sample[2]),'correct key highlighted')
            elseif i==6 then assert(find(control,sample[3]),'correct preset highlighted') end
            click(target)
        end
        assert(find(diagram(sample[1]),label('bound',sample[2])),'assignment confirmed on its diagram')
      end
      click(tabs[1])
      for i,steps in ipairs(topics) do
        local topic=label('intro'..i)
        action(i==1 and 'start' or 'intro'..i)
        for index,step in ipairs(steps) do
            local view,target=lesson()
            assert(#escapes==1 and find(view,label('progress',topic,index,#steps)),step)
            assert(find(view,label('step.'..step,'Base1')),'missing instruction '..step)
            assert((find(view,label('back'))~=nil)==(index>1),'back stays within a topic')
            if find(view,label('restart')) then practice(view,step,index==#steps)
            else
                if step=='assign' then assert(find(view.parent,'Base1'),'named preset in the keyboard picker') end
                local right=step=='removekey'
                local x,y,w,h=target.x+4,target.y+4,target.Width()-8,target.Height()-8
                assert(hitsControl(view.parent,0,0,x,y,w,h,view),'missing actual control at step '..step..' '..x..','..y)
                click(target,not right)
                assert(not view.destroyed,'wrong mouse button must not advance')
                click(target,right)
            end
            assert(view.destroyed,'discard old input shield after '..language..' '..step)
        end
        assert(find(root,label('title')) and not find(root,label('resume',topic)),'topic ends at the index')
        if i==1 then assert(find(root,label('bound','W'))) end
      end
      action('finish')
      assert(#escapes==0 and not content.hidden and height==requestedHeight and #opens==1)
      click(toggle)
    end
    click(tabs[1])
    assert(find(root,label('title')))
    click(tabs[2])
    diagram('build')
    click(tabs[3])
    local closing=diagram('multi')
    escapes[1]()
    assert(closing.destroyed and not closing.watching and #escapes==0 and not children.keyboard.pending and not children.keyboard.destroyed)
    checkMultifunctionEntry=function()
        click(toggle)
        local reopened=diagram('multi')
        assert(not find(reopened,label('bound','C')),'reopening from Multifunction starts a fresh example')
        escapes[1]()
        assert(not content.hidden and not children.contexts.destroyed and not reopened.watching)
    end
    print('PASS: animated power and multifunction diagrams, assignment walkthroughs, RU/EN topics, pause, replay and Esc')
else
    assert(not localization.Tables.hotbuild.ru['hotbuild.tour.open'],'missing tutorial launcher')
end

tabs[2]:HandleEvent({Type='ButtonPress'})
assert(#opens==1 and not children.keyboard.destroyed,'pending leave preserves current draft/editor')
children.keyboard.pending(true)
assert(requestedHeight==nil, 'other pages restore standard height')
assert(#opens==2 and opens[2].id=='hotbuild' and children.keyboard.destroyed,
    'approved async leave destroys old editor and opens requested page')
if toggle then
    toggle:HandleEvent({Type='ButtonPress',Modifiers={Left=true}})
    assert(not children.hotbuild.pending and content.hidden,'tutorial preserves the live draft')
    escapes[1]()
    assert(not content.hidden and not children.hotbuild.destroyed and #opens==2)
end
opens[1].resize(570); assert(requestedHeight==nil, 'old page cannot resize the active page')
tabs[3]:HandleEvent({Type='ButtonPress'})
children.hotbuild.pending(false)
assert(#opens==2 and not children.hotbuild.destroyed,'rejected leave keeps the current editor and draft')
tabs[3]:HandleEvent({Type='ButtonPress'})
children.hotbuild.pending(true)
assert(#opens==3 and opens[3].id=='contexts' and children.hotbuild.destroyed,
    'approved retry switches after preserving the draft until confirmation')
if checkMultifunctionEntry then checkMultifunctionEntry() end

print('PASS: Hotbuild navigator default view, host bounds, embedded scale, editor lifecycle and asynchronous leave confirmation')
