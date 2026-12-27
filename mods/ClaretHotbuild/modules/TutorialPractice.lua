-- Exercises act only on a lesson's sample editor or on local counters.
-- Feedback stays on the current step so the player can see and retry the result.
local function Field(ctx)
    local sample,id=ctx.sample,ctx.id
    local field=sample.field
    local input=id=='name' and {344,80,354,36} or id=='pick' and {198,219,684,36} or {184,280,712,36}
    -- Raise just this one Edit above the tutorial's input shield. Its original
    -- change handler still filters the sample catalog or updates the sample draft.
    field.Depth:Set(ctx.view.Depth()+5)
    local changed=field.OnTextChanged
    local result
    if id=='search' then
        result=ctx.hit({192,330,588,34},function()
            if ctx.ready() then ctx.next() end
        end)
    end
    local function Check(value)
        sample.form[id]=value
        if id=='name' then
            sample.form.validName=nil
            local trimmed=string.gsub(string.gsub(value,'^%s+',''),'%s+$','')
            if trimmed=='' then ctx.say('emptyName',false)
            elseif string.find(trimmed,'[^ -~]') then ctx.say('latin',false)
            else
                sample.form.validName=trimmed
                ctx.say('named',nil)
            end
        elseif id=='pick' then
            local first=sample.results[1].record
            if not first then ctx.say('noBuildings',false)
            else ctx.say('pickHint',nil) end
        else
            local first=sample.results[1]
            if value=='' then ctx.say('acuHint',nil)
            elseif not first then ctx.say('noActions',false)
            elseif first.ref and first.ref.id=='select_acu' and not sample.results[2] then
                ctx.say('acuFound',true)
            else ctx.say('narrow',false) end
            if ctx.ready() then result:Show() else result:Hide() end
        end
    end
    field.OnTextChanged=function(self,value,previous)
        if changed then changed(self,value,previous) end
        if ctx.live() then Check(value or self:GetText()) end
    end
    field.OnEscPressed=function()
        if ctx.live() then ctx.exit() end
        return true
    end
    field.OnEnterPressed=function(self)
        self:AbandonKeyboardFocus()
        if ctx.live() and (ctx.ready() or (id=='name' and sample.form.validName)) then ctx.next() end
        return true
    end
    ctx.hit(input,function() field:AcquireFocus() end)
    Check(field:GetText())
    if id=='name' then
        ctx.hit(ctx.bounds,function()
            if sample.form.validName then ctx.next() else field:AcquireFocus() end
        end)
    elseif id=='pick' then
        for i=1,3 do
            local index=i
            ctx.hit({198,260+(index-1)*43,662,41},function()
                local item=sample.results[index].record
                if not item then return end
                if item.id=='ueb0101' then ctx.next()
                else ctx.say(item.id=='ueb0102' and 'airWrong' or 'energyWrong',false) end
            end)
        end
    end
end

local function Preview(ctx)
    local function Show()
        ctx.sample.preview(true)
        ctx.say(ctx.id=='templates' and 'twoPower' or 'twoEngineers',true)
    end
    ctx.hit({198,260,662,41},Show,function(inside)
        if inside then Show() else ctx.sample.preview(false) end
    end)
end

-- Actions that change the displayed sample stay available after success.
local function Explore(ctx)
    local id=ctx.id
    if id=='checklist' then
        ctx.hit({44,116,236,36},function()
            ctx.sample.showAssigned(false)
            ctx.say('freeItems',false)
        end)
        ctx.hit({292,116,236,36},function()
            ctx.sample.showAssigned(true)
            ctx.say('assignedItems',true)
        end)
    elseif id=='inherit' then
        local disabled=false
        ctx.hit({680,308,116,36},function()
            ctx.sample.setMode('disabled')
            disabled=true
            ctx.say('disabled',nil)
        end)
        ctx.hit({804,308,128,36},function()
            ctx.sample.setMode('inherit')
            if disabled then ctx.say('restored',true) else ctx.say('disableFirst',false) end
        end)
    elseif id=='chain' then
        ctx.hit({552,308,120,36},function()
            if ctx.ready() then return end
            ctx.sample.goToSource()
            ctx.say('source',true)
        end)
    elseif id=='both' or id=='plus' then
        local shifted=id=='both'
        ctx.hit({192,330,588,34},function()
            ctx.say(shifted and 'shiftOnly' or 'plainOnly',shifted)
        end)
        ctx.hit({788,330,72,34},function()
            ctx.say(shifted and 'shiftAlready' or 'shiftBoth',not shifted)
        end)
    elseif id=='lock' then
        for i=1,2 do
            local choice=ctx.sample.results[i].ref.id
            ctx.hit({192,330+(i-1)*36,588,34},function()
                local hover=choice=='claret_selection_lock_hover'
                ctx.say(hover and 'lockOne' or 'lockGroup',hover)
            end)
        end
    elseif id=='compare' then
        for i=1,3 do
            local first=i==1
            ctx.hit({64,250+(i-1)*30,952,29},function()
                ctx.say(first and 'replaceW' or 'emptyKey',first)
            end)
        end
    elseif id=='tools' then
        for i,message in ipairs({'storage','marker','rings','locks'}) do
            local key=message
            ctx.hit({192,330+(i-1)*36,676,34},function()
                ctx.say(key,key=='rings')
            end)
        end
    elseif id=='extra' then
        for i,message in ipairs({'move','overcharge','patrol'}) do
            local key=message
            ctx.hit({264,396+(i-1)*40,552,34},function()
                if key=='overcharge' then ctx.next() else ctx.say(key,false) end
            end)
        end
    end
end

local function Cycle(ctx)
    local choice=0
    ctx.button('W',28,120,function()
        choice=choice==1 and 2 or 1
        ctx.mark({74,195+(choice-1)*65,232,59})
        ctx.say(choice==1 and 'power' or 'place',choice==2 or ctx.ready() or nil)
    end,true)
end

local function DoublePress(ctx)
    local window=1.5
    local started
    ctx.hit({318,386,52,50},function()
        if ctx.ready() then return end
        local now=GetSystemTimeSeconds()
        if started and now>=started and now-started<=window then
            ctx.timer(nil)
            ctx.say('fired',true)
        else
            ctx.say(started and 'late' or 'armed',nil)
            started=now
            ctx.timer(started,window)
        end
    end,nil,true)
end

local function Selection(ctx)
    local selected='none'
    local fired=false
    local function Current()
        local buttons={none='nothing',builder='engineer',tankSelected='tank'}
        ctx.select(buttons[selected])
        ctx.say(selected,fired or nil)
    end
    ctx.button('nothing',28,208,function() selected='none'; Current() end)
    ctx.button('engineer',248,200,function() selected='builder'; Current() end)
    ctx.button('tank',460,160,function() selected='tankSelected'; Current() end)
    ctx.hit({262,386,52,50},function()
        if selected=='builder' then
            ctx.say('kept',fired or nil)
        elseif selected=='commander' then
            fired=true
            ctx.say('shot',true)
        else
            local replace=selected=='tankSelected'
            selected='commander'
            ctx.select(nil)
            ctx.say(replace and 'replaced' or 'selected',fired or nil)
        end
    end,nil,true)
    Current()
end

local function Idle(ctx)
    local count=0
    ctx.hit({164,274,52,50},function()
        count=math.min(2,count+1)
        ctx.say(count==1 and 'idleOne' or 'idleTwo',count==2 or nil)
    end,nil,true)
end

local exercises={
    name=Field,pick=Field,search=Field,templates=Preview,queues=Preview,
    checklist=Explore,inherit=Explore,chain=Explore,both=Explore,plus=Explore,
    lock=Explore,compare=Explore,tools=Explore,extra=Explore,
    cycle=Cycle,tapRun=DoublePress,contextRun=Selection,idleRun=Idle,
}
function Mount(ctx)
    exercises[ctx.id](ctx)
end
