-- Contextual cycling of user construction templates; the ordinary FAF action
-- remains the fallback when no eligible template matches the world rollover.
function Create(catalog, adapter, equivalents, presenter, nativePreview, options)
    local state
    local function Reset()
        state=nil
        presenter:HideNow()
    end
    local function Hovered()
        local world=import('/lua/ui/game/worldview.lua')
        if not ((world.viewLeft and world.viewLeft.CursorOverWorld)
            or (world.viewRight and world.viewRight.CursorOverWorld)) then return nil end
        local info=GetRolloverInfo()
        if not info then return nil end
        local unit=info.userUnit
        if not unit and info.entityId then unit=GetUnitById(info.entityId) end
        if not unit or unit:IsDead() or not unit:IsInCategory('STRUCTURE') then return nil end
        local bp=unit:GetBlueprint()
        return bp and type(bp.BlueprintId)=='string' and string.lower(bp.BlueprintId) or nil
    end
    local function SelectionKey(selection)
        local ids={}
        for _,unit in ipairs(selection or {}) do table.insert(ids,tostring(unit:GetEntityId())) end
        table.sort(ids)
        return table.concat(ids,',')
    end
    local function Timeout()
        local settings=options() or {}
        local milliseconds=tonumber(settings.hotbuild_cycle_reset_time)
        if not milliseconds or milliseconds<=0 then return 1 end
        return milliseconds/1000
    end
    local view={}
    function view:Run(context)
        local hover=Hovered()
        if not hover then Reset(); return false end
        catalog:RefreshTemplates()
        local matching={}
        for _,record in ipairs(equivalents:CertainVariants(hover)) do matching[record.id]=true end
        local filteredContext={}
        for key,value in pairs(context) do filteredContext[key]=value end
        filteredContext.plans={}
        local records,ids={},{}
        for _,record in ipairs(catalog:List({kind='STRUCTURE'})) do
            if record.templateData then
                local contains=false
                for index=3,table.getn(record.templateData) do
                    if matching[record.templateData[index][1]] then contains=true; break end
                end
                if contains and adapter:CanBuild(record.id,filteredContext) then
                    table.insert(records,record)
                    table.insert(ids,record.id)
                end
            end
        end
        if table.getn(records)==0 then Reset(); return false end
        local commands=import('/lua/ui/game/commandmode.lua')
        local mode=commands.GetCommandMode()
        local selection=SelectionKey(context.selection)
        local signature=table.concat(ids,',')
        local now=GetSystemTimeSeconds()
        local index=1
        if state and mode[1]=='build' and mode[2]==state.owner
            and state.hover==hover and state.selection==selection and state.signature==signature
            and now>=state.time and now-state.time<=Timeout() then
            local direction=not IsKeyDown('Shift') and IsKeyDown('MENU') and -1 or 1
            index=math.mod(state.index-1+direction+table.getn(records),table.getn(records))+1
        end
        -- The native strip is owned by FAF, not the Claret presenter.
        if not nativePreview() then Reset(); return false end
        local chosen=records[index]
        local built=adapter:Build(chosen.id,filteredContext)
        if not built then Reset(); return true,false end
        local active=commands.GetCommandMode()
        if active[1]~='build' or not active[2] then Reset(); return true,false end
        state={owner=active[2],hover=hover,selection=selection,signature=signature,index=index,time=now}
        local shown,showError=pcall(presenter.Show,presenter,chosen.name,records,chosen.id,state.owner)
        if not shown then WARN('[ClaretHotbuild] Context template preview failed: '..tostring(showError)) end
        return true,true
    end
    function view:HideNow() Reset() end
    function view:Destroy() Reset(); presenter:Destroy() end
    return view
end
