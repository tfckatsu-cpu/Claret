-- Four-faction Hotbuild editor. The profile remains owned by Runtime/Model.
local factions = {'UEF', 'AEON', 'CYBRAN', 'SERAPHIM'}
local domains = {'LAND', 'AIR', 'NAVAL', 'GATE'}
local techRank = {T1=1,T2=2,T3=3,EXPERIMENTAL=4,OTHER=5}
local unitSlotOrder = {'T1','T2','T3','T4','LEGACY'}
local visibleUnitTiers = {'T1','T2','T3'}
local LOG = LOG or function() end
local function UnitSlot(tech)
    if tech=='EXPERIMENTAL' or tech=='T4' then return 'T4' end
    if tech=='T1' or tech=='T2' or tech=='T3' then return tech end
end
local function BuildingLog(event,index,faction,id,count,visibleRows,detail)
    local reui=rawget(_G,'ReUI')
    local options=reui and reui.Options and reui.Options.Mods and reui.Options.Mods['ClaretCore']
    local probe=options and options.probeEnabled
    if not probe or not probe:Get() then return end
    LOG('[ClaretHotbuild] Building editor: event='..tostring(event)
        ..' row='..tostring(index)..' faction='..tostring(faction)
        ..' id='..tostring(id)..' rows='..tostring(count)
        ..' visible_rows='..tostring(visibleRows)
        ..(detail and (' detail='..tostring(detail)) or ''))
end
local function Fold(text)
    local folded = string.gsub(string.lower(text or ''),'\208[\129\144-\175]',function(letter)
        local b=string.byte(letter,2)
        if b==129 then return string.char(209,145) end
        if b<160 then return string.char(208,b+32) end
        return string.char(209,b-32)
    end)
    return (string.gsub(folded,'\209\145','\208\181'))
end
local function Short(s,n)
    s=tostring(s or '')
    local p,c=1,0
    while p<=string.len(s) and c<n do
        local b=string.byte(s,p); p=p+(b<128 and 1 or (b<224 and 2 or (b<240 and 3 or 4))); c=c+1
    end
    return p<=string.len(s) and string.sub(s,1,p-1)..'…' or s
end
local function Clone(value)
    if type(value)~='table' then return value end
    local out={}; for k,v in pairs(value) do out[k]=Clone(v) end; return out
end
local function Empty(row)
    for _,faction in ipairs(factions) do if row[faction] then return false end end
    return true
end
-- FAF's Lua 5.0 table.getn can use an explicit table length. Keep that
-- length synchronized whenever the editor grows or trims its row array.
local function SetArrayLength(array,length)
    if table.setn then table.setn(array,length) end
end
local function EnsureBuildingRow(buildings,index)
    local count=table.getn(buildings)
    while count<index do
        count=count+1
        buildings[count]={}
        SetArrayLength(buildings,count)
    end
    return buildings[index]
end
local function RemoveBuildingRow(buildings,index)
    local count=table.getn(buildings)
    table.remove(buildings,index)
    SetArrayLength(buildings,math.max(0,count-1))
end
local function Categories(r)
    local bp=r.blueprint or {}
    local hash=rawget(bp,'CategoriesHash') or {}
    local categories=rawget(bp,'Categories') or {}
    local function has(k)
        if hash[k] then return true end
        for _,v in ipairs(categories) do if v==k then return true end end
        return false
    end
    if r.kind~='STRUCTURE' then return 5 end
    if has('FACTORY') or has('GATE') then return 1 end
    if has('ECONOMIC') or has('MASSEXTRACTION') or has('ENERGYPRODUCTION') then return 2 end
    if has('DEFENSE') or has('DEFENCE') then return 3 end
    return 4
end
local function CatalogName(name, record, catalog)
    if catalog and type(catalog.DisplayName)=='function' then
        name=catalog:DisplayName(name,record.id,record.blueprint)
    end
    return Short(name,34)
end
local function TileName(record, catalog)
    if record.templateData or record.unitTemplate then return Short(record.name,18) end
    return CatalogName(record.name,record,catalog)
end
local function ApplyPickerChoice(state,selection,record)
    local kind,index,faction,tier=selection.kind,selection.index,selection.faction,selection.tier
    local grid=state.getGrid()
    local variants=state.eq:Variants(record.id)
    local domainRow,target,old
    if kind=='STRUCTURE' then
        target=EnsureBuildingRow(grid.buildings,index); old=Clone(target)
    else
        domainRow=grid.units[kind] or {}; grid.units[kind]=domainRow
        old=Clone(domainRow)
    end
    local function UnitSlotsFor(factionId)
        local slots=domainRow[factionId]
        if type(slots)~='table' then
            local legacyId=type(slots)=='string' and slots or nil
            slots={}; if legacyId then slots.LEGACY=legacyId end
            domainRow[factionId]=slots
        end
        return slots
    end
    local applied=0
    for _,variantEntry in ipairs(variants) do
        local variant=state.catalog:Get(variantEntry.id)
        if variant and ((kind=='GATE' and variant.kind=='SACU') or (kind~='GATE' and (not tier or UnitSlot(variant.tech)==tier))) then
            applied=applied+1
            -- The clicked cell is an explicit replacement; other faction
            -- cells are only filled when their corresponding slot is empty.
            if variantEntry.faction~=faction then
                if kind=='STRUCTURE' then
                    if not target[variantEntry.faction] then target[variantEntry.faction]=variantEntry.id end
                elseif kind=='GATE' then
                    if not domainRow[variantEntry.faction] then domainRow[variantEntry.faction]=variantEntry.id end
                else
                    local assigned=domainRow[variantEntry.faction]
                    local occupied=type(assigned)=='string'
                        or (type(assigned)=='table' and assigned[tier]~=nil)
                    if not occupied then UnitSlotsFor(variantEntry.faction)[tier]=variantEntry.id end
                end
            end
        end
    end
    if kind=='STRUCTURE' then target[faction]=record.id
    elseif kind=='GATE' then domainRow[faction]=record.id
    else UnitSlotsFor(faction)[tier]=record.id end

    local seen={}
    for _,entry in ipairs(state.entries(grid)) do
        if seen[entry.id] then
            if kind=='STRUCTURE' then grid.buildings[index]=old else grid.units[kind]=old end
            if kind=='STRUCTURE' then
                BuildingLog('duplicate-rejected',index,faction,record.id,table.getn(grid.buildings),state.visibleRows,entry.id)
            end
            state.status('hotbuild.editor.status.duplicate_used',true); return
        end
        seen[entry.id]=true
    end
    state.change(); state.closePopup(); state.refresh()
    if kind=='STRUCTURE' then
        BuildingLog('chosen',index,faction,record.id,table.getn(grid.buildings),state.visibleRows)
    end
            state.status('hotbuild.editor.status.selected_variants',false,applied)
end
-- Keep shared helpers behind one module upvalue. The editor's UI tree has many
-- nested callbacks, and LuaPlus limits the number of upvalues per function.
local EditorShared={
    factions=factions,domains=domains,techRank=techRank,LOG=LOG,
    UnitSlot=UnitSlot,Fold=Fold,Short=Short,Clone=Clone,Empty=Empty,
    SetArrayLength=SetArrayLength,EnsureBuildingRow=EnsureBuildingRow,
    RemoveBuildingRow=RemoveBuildingRow,Categories=Categories,
    CatalogName=CatalogName,TileName=TileName,visibleUnitTiers=visibleUnitTiers,
    ApplyPickerChoice=ApplyPickerChoice,
}
function Create(parent, service, embedded, memory)
    local displayCatalog=service:Catalog()
    local Theme=import('/mods/ClaretCore/modules/Theme.lua'); local C=Theme.Colors
    local function FormatText(key,first,second,third)
        if third~=nil then return string.format(key,first,second,third) end
        if second~=nil then return string.format(key,first,second) end
        if first~=nil then return string.format(key,first) end
        return key
    end
    local Localization=ReUI.ClaretCore and ReUI.ClaretCore.Localization or {Text=FormatText}
    local function T(key,first,second,third) return Localization.Text(key,first,second,third) end
    local Group=import('/lua/maui/group.lua').Group
    local Bitmap=import('/lua/maui/bitmap.lua').Bitmap
    local Combo=import('/lua/ui/controls/combo.lua').Combo
    local UI=import('/lua/ui/uiutil.lua')
    local Helpers=import('/lua/maui/layouthelpers.lua')
    local Tooltip=import('/lua/ui/game/tooltip.lua')
    local Escape=import('/lua/ui/dialogs/eschandler.lua')
    local compatibilityEscape,CloseCompatibilityDialog,CloseOverview
    local frame=Group(parent); local oldDestroy=frame.OnDestroy
    frame.OnDestroy=function(self)
        if CloseOverview then CloseOverview() end
        if CloseCompatibilityDialog then CloseCompatibilityDialog() end
        Tooltip.DestroyMouseoverDisplay(); oldDestroy(self)
    end
    local pixel=Helpers.GetPixelScaleFactor()
    local scale=math.max(0.25,math.min(pixel,(parent.Width()-24)/1080,(parent.Height()-24)/920))
    if embedded then scale=embedded.scale end
    local ratio=scale/pixel; local L=ReUI.UI.FloorLayouter(scale)
    local setup={
        displayCatalog=displayCatalog,Theme=Theme,C=C,Group=Group,Bitmap=Bitmap,
        Combo=Combo,UI=UI,Helpers=Helpers,Tooltip=Tooltip,Escape=Escape,
        frame=frame,pixel=pixel,scale=scale,ratio=ratio,L=L,embedded=embedded,
        parent=parent,service=service,shared=EditorShared,
    }
    local ok,err=pcall(function()
        -- These aliases are locals of this function. Nested callbacks can use
        -- them without making the large pcall closure capture every helper.
        local displayCatalog=setup.displayCatalog
        local Theme,C=setup.Theme,setup.C
        local Group,Bitmap,Combo=setup.Group,setup.Bitmap,setup.Combo
        local Controls=import('/mods/ClaretHotbuild/modules/EditorControls.lua')
        local UI,Helpers=setup.UI,setup.Helpers
        local Tooltip,Escape=setup.Tooltip,setup.Escape
        local lesson=setup.embedded and setup.embedded.lesson
        if lesson then Escape=lesson.escape end
        local frame,pixel,scale,ratio,L=setup.frame,setup.pixel,setup.scale,setup.ratio,setup.L
        local embedded,parent,service=setup.embedded,setup.parent,setup.service
        local shared=setup.shared
        local factions,domains,techRank=shared.factions,shared.domains,shared.techRank
        local LOG,UnitSlot,Fold,Short=shared.LOG,shared.UnitSlot,shared.Fold,shared.Short
        local Clone,Empty=shared.Clone,shared.Empty
        local SetArrayLength,EnsureBuildingRow=shared.SetArrayLength,shared.EnsureBuildingRow
        local RemoveBuildingRow,Categories=shared.RemoveBuildingRow,shared.Categories
        local CatalogName,TileName=shared.CatalogName,shared.TileName
        local visibleUnitTiers=shared.visibleUnitTiers
        local ApplyPickerChoice=shared.ApplyPickerChoice
        if embedded then
            L(frame):Width(1080):Height(920):AtLeftTopIn(parent,0,0)
            frame.Depth:Set(function() return parent.Depth()+1 end)
        else
            L(frame):Width(1080):Height(920):AtCenterIn(parent)
            frame.Depth:Set(1000)
        end
        if not embedded then Theme.AnimateCentered(frame,parent,L) end
        local function Panel(owner,x,y,w,h,color)
            local p=Bitmap(owner); p:SetSolidColor(color or C.surface)
            p.Depth:Set(function() return owner.Depth()+1 end)
            L(p):AtLeftTopIn(owner,x,y):Width(w):Height(h); return p
        end
        local bg=Panel(frame,0,0,1080,920,C.canvas); bg.Depth:Set(function() return frame.Depth()+1 end); bg:DisableHitTest()
        local function Text(owner,text,x,y,size,color,font)
            if type(text)=='string' and string.sub(text,1,9)=='hotbuild.' then text=T(text) end
            local t=UI.CreateText(owner,text,(size or Theme.Metrics.secondaryText)*ratio,font or Theme.Fonts.body)
            t.Depth:Set(function() return owner.Depth()+2 end)
            t:SetColor(color or C.text); t:DisableHitTest()
            L(t):AtLeftTopIn(owner,x,y); return t
        end
        local function Fitted(label,value,width)
            -- Maui measures the rendered font in screen pixels.
            local available=L:ScaleNumber(width)
            if label:GetStringAdvance(value)<=available then return value end
            local low,high=0,string.len(value)
            while low<high do
                local mid=math.ceil((low+high)/2)
                if label:GetStringAdvance(Short(value,mid))>available then high=mid-1 else low=mid end
            end
            return Short(value,low)
        end
        local function Button(owner,text,x,y,w,fn,primary)
            local normal=primary and C.accent or C.raised
            local h=Theme.Metrics.buttonHeight
            local b=Panel(owner,x,y,w,h,normal); local border=Theme.Outline(b,L,w,h)
            local label=Text(b,text,0,0,Theme.Metrics.buttonText); L(label):AtCenterIn(b)
            local hovered,enabled=false,true
            local function Paint()
                label:SetColor(enabled and C.text or C.disabledText)
                if not enabled then b:SetSolidColor(C.surface); border(C.border); return end
                b:SetSolidColor(b.pressed and (primary and C.accentPressed or C.pressed) or hovered and (primary and C.accentHover or C.hover) or normal)
                border(hovered and C.selectedBorder or C.border)
            end
            b.HandleEvent=function(self,e)
                if e.Type=='MouseEnter' then hovered=true; Paint()
                elseif e.Type=='MouseExit' then hovered=false; self.pressed=false; Paint()
                elseif e.Type=='ButtonRelease' then self.pressed=false; Paint()
                elseif e.Type=='ButtonPress' and not (e.Modifiers and e.Modifiers.Right) then
                    if not enabled then return true end
                    self.pressed=true; Paint(); fn(); return true
                end
                return true
            end
            function b:SetEnabled(value)
                enabled=value
                if not enabled then self.pressed=false end
                Paint()
            end
            return b,label
        end
        local catalog=service:Catalog()
        local compatibility
        local compatibilityLoaded,compatibilityModule=pcall(import,'/mods/ClaretHotbuild/modules/Compatibility.lua')
        if compatibilityLoaded then compatibility=compatibilityModule end
        local eq=import('/mods/ClaretHotbuild/modules/Equivalents.lua').Create(catalog,import('/lua/keymap/unitkeygroups.lua').unitkeygroups)
        memory = type(memory)=='table' and memory or {}
        local draft,grid,dirty,loading,legacyIssue=nil,nil,false,false,nil
        local saveButton
        local buildingTop=1; local Refresh,SyncSelector,ClosePopup,SaveDraft,Load; local s
        local leaveIntent=nil
        local leaveDialog,leaveOverlay,leaveContinuation
        local compatibilityDialog,compatibilityOverlay
        local status=Text(frame,'',24,900,Theme.Metrics.caption,C.muted)
        local function Status(message,error,arg1,arg2,arg3)
            if type(message)=='string' and string.sub(message,1,9)=='hotbuild.' then message=T(message,arg1,arg2,arg3) end
            status:SetColor(error and C.danger or C.muted); status:SetText(Short(message,130))
        end
        local function Change()
            if not loading then
                dirty=true; leaveIntent=nil; Status(T('hotbuild.common.unsaved'))
                if saveButton then saveButton:SetEnabled(true) end
                if SyncSelector then SyncSelector() end
            end
        end
        local function CloseLeaveDialog()
            if leaveDialog then leaveDialog:Destroy(); leaveDialog=nil end
            if leaveOverlay then leaveOverlay:Destroy(); leaveOverlay=nil end
        end
        CloseCompatibilityDialog=function()
            if compatibilityEscape then Escape.PopEscapeHandler(); compatibilityEscape=nil end
            if compatibilityDialog then compatibilityDialog:Destroy(); compatibilityDialog=nil end
            if compatibilityOverlay then compatibilityOverlay:Destroy(); compatibilityOverlay=nil end
        end
        local function WrapMessage(message,limit)
            local lines,current={},''
            local source=tostring(message or '')
            local position=1
            while position<=string.len(source) do
                local first,last=string.find(source,'%S+',position)
                if not first then break end
                local word=string.sub(source,first,last)
                position=last+1
                local candidate=current=='' and word or (current..' '..word)
                if current~='' and Short(candidate,limit)~=candidate then
                    table.insert(lines,current); current=word
                else current=candidate end
            end
            if current~='' then table.insert(lines,current) end
            return lines,table.getn(lines)
        end
        local function ShowCompatibilityDialog(message,details)
            CloseCompatibilityDialog()
            compatibilityOverlay=Panel(frame,0,0,1080,920,C.transparent)
            compatibilityOverlay.Depth:Set(function() return frame.Depth()+90 end)
            compatibilityOverlay.HandleEvent=function() return true end
            local width=680
            local wrapped,lineCount=WrapMessage(message,76)
            local bodyHeight=math.max(22,lineCount*22)
            local height=bodyHeight+116
            compatibilityDialog=Group(frame)
            L(compatibilityDialog):AtCenterIn(frame):Width(width):Height(height)
            Theme.AnimateCentered(compatibilityDialog,frame,L)
            compatibilityDialog.Depth:Set(function() return frame.Depth()+100 end)
            local back=Panel(compatibilityDialog,0,0,width,height,C.surface)
            back.Depth:Set(compatibilityDialog.Depth)
            Theme.Outline(back,L,width,height,C.selectedBorder)
            Text(compatibilityDialog,T('hotbuild.editor.conflict_title'),24,20,20)
            for index,line in ipairs(wrapped) do
                Text(compatibilityDialog,line,24,60+(index-1)*22,14,C.text)
            end
            Escape.PushEscapeHandler(CloseCompatibilityDialog); compatibilityEscape=true
            Button(compatibilityDialog,T('hotbuild.common.close'),width-144,height-44,120,CloseCompatibilityDialog,true)
        end
        local function FinishLeave(allowed)
            local continuation=leaveContinuation
            leaveContinuation=nil
            if continuation then
                local ok,err=pcall(continuation,allowed)
                if not ok then Status(T('hotbuild.editor.status.incompatible',tostring(err)),true) end
            end
        end
        local function ShowLeaveDialog(intent,continuation)
            CloseLeaveDialog()
            leaveIntent=intent
            leaveContinuation=continuation
            leaveOverlay=Panel(frame,0,0,1080,920,C.transparent); leaveOverlay.Depth:Set(function() return frame.Depth()+80 end)
            leaveOverlay.HandleEvent=function(self,e) if e.Type=='ButtonPress' then return true end; return true end
            local dialogWidth,dialogHeight=560,224
            leaveDialog=Group(frame); L(leaveDialog):AtCenterIn(frame):Width(dialogWidth):Height(dialogHeight); leaveDialog.Depth:Set(function() return frame.Depth()+90 end)
            Theme.AnimateCentered(leaveDialog,frame,L)
            local back=Panel(leaveDialog,0,0,dialogWidth,dialogHeight,C.surface); back.Depth:Set(leaveDialog.Depth); Theme.Outline(back,L,dialogWidth,dialogHeight,C.selectedBorder)
            Text(leaveDialog,T('hotbuild.common.unsaved_title'),24,20,20)
            Text(leaveDialog,T('hotbuild.common.save_before_leave'),24,64,14,C.muted)
            local save=Button(leaveDialog,T('hotbuild.common.save_continue'),24,156,220,function()
                local ok=SaveDraft and SaveDraft()
                if ok then
                    CloseLeaveDialog(); leaveIntent=nil
                    if leaveContinuation then FinishLeave(true)
                    elseif intent=='close' and not embedded then frame:Destroy() end
                end
            end,true)
            Button(leaveDialog,T('hotbuild.common.discard'),260,156,140,function()
                local bindings=service.model:List()
                Load(draft and service.model:Get(draft.id) or bindings[1])
                CloseLeaveDialog(); leaveIntent=nil
                if leaveContinuation then FinishLeave(true)
                elseif intent=='close' and not embedded then frame:Destroy()
                else Status(T('hotbuild.common.discarded_retry'),false) end
            end)
            Button(leaveDialog,T('hotbuild.common.cancel'),416,156,120,function()
                CloseLeaveDialog(); leaveIntent=nil
                if leaveContinuation then FinishLeave(false) end
            end)
            Tooltip.AddAutoUpdatedControlTooltip(save,function() return T('hotbuild.common.save_draft_tooltip') end,function() return T('hotbuild.common.validate_draft_tooltip') end)
        end
        local function MayLeave(intent,continuation)
            if CloseOverview then CloseOverview() end
            if dirty then
                if not leaveDialog then ShowLeaveDialog(intent,continuation)
                elseif continuation then leaveContinuation=continuation end
                return false
            end
            leaveIntent=nil; return true
        end
        local function Entries(g,preferred)
            local result={}
            for _,row in ipairs(g.buildings) do for _,f in ipairs(factions) do
                if row[f] then table.insert(result,{kind='blueprint',id=row[f]}) end
            end end
            for _,domain in ipairs(domains) do local row=g.units[domain] or {}; for _,f in ipairs(factions) do
                local slots=row[f]
                if type(slots)=='string' then table.insert(result,{kind='blueprint',id=slots})
                elseif type(slots)=='table' then for _,tier in ipairs(unitSlotOrder) do
                    if slots[tier] then table.insert(result,{kind='blueprint',id=slots[tier]}) end
                end end
            end end
            if preferred then
                local byKey={}; local buildingKeys={}; local orderedBuildings={}; local ordered={}; local used={}
                for _,entry in ipairs(result) do byKey[entry.kind..':'..entry.id]=entry end
                for _,row in ipairs(g.buildings) do for _,f in ipairs(factions) do
                    local id=row[f]
                    if id then
                        local key='blueprint:'..id
                        buildingKeys[key]=true
                        table.insert(orderedBuildings,byKey[key])
                    end
                end end
                local nextBuilding=1
                for _,entry in ipairs(preferred) do
                    local key=entry.kind..':'..entry.id
                    if buildingKeys[key] and nextBuilding<=table.getn(orderedBuildings) then
                        local building=orderedBuildings[nextBuilding]
                        local buildingKey=building.kind..':'..building.id
                        if not used[buildingKey] then
                            table.insert(ordered,building); used[buildingKey]=true
                        end
                        nextBuilding=nextBuilding+1
                    elseif byKey[key] and not used[key] then
                        table.insert(ordered,byKey[key]); used[key]=true
                    end
                end
                for _,entry in ipairs(result) do
                    local key=entry.kind..':'..entry.id
                    if not used[key] then table.insert(ordered,entry) end
                end
                return ordered
            end
            return result
        end
        local function CandidateForBinding(binding,currentGrid)
            local candidate=Clone(binding)
            local candidateGrid=Clone(currentGrid)
            while table.getn(candidateGrid.buildings)>0 and Empty(candidateGrid.buildings[table.getn(candidateGrid.buildings)]) do
                RemoveBuildingRow(candidateGrid.buildings,table.getn(candidateGrid.buildings))
            end
            candidate.grid=candidateGrid; candidate.entries=Entries(candidateGrid,binding.entries)
            return candidate
        end
        local function ImportLegacy(entries)
            local result={buildings={},units={LAND={},AIR={},NAVAL={},GATE={}}}
            local issue
            for _,entry in ipairs(entries) do
                local r=entry.kind=='blueprint' and catalog:Get(entry.id)
                if not r or not (r.faction=='UEF' or r.faction=='AEON' or r.faction=='CYBRAN' or r.faction=='SERAPHIM') then
                    issue='hotbuild.editor.status.legacy_action'
                elseif r.kind=='STRUCTURE' then
                    local row=result.buildings[table.getn(result.buildings)]
                    if not row or row[r.faction] or row._key~=eq:Key(r.id) then
                        row={_key=eq:Key(r.id)}; table.insert(result.buildings,row)
                    end
                    row[r.faction]=r.id
                elseif r.kind=='SACU' then
                    local row=result.units.GATE
                    if row[r.faction] then issue='hotbuild.editor.status.legacy_duplicate'
                    else row[r.faction]=r.id end
                elseif result.units[r.kind] then
                    local tier=UnitSlot(r.tech) or 'LEGACY'
                    local slots=result.units[r.kind][r.faction] or {}
                    if slots[tier] then issue='hotbuild.editor.status.legacy_duplicate'
                    else slots[tier]=r.id; result.units[r.kind][r.faction]=slots end
                else issue='hotbuild.editor.status.legacy_unsupported' end
            end
            for _,row in ipairs(result.buildings) do row._key=nil end
            local exported=Entries(result,entries)
            if table.getn(exported)~=table.getn(entries) then issue=issue or 'hotbuild.editor.status.legacy_grid' end
            if not issue then for i,e in ipairs(exported) do
                if entries[i].kind~=e.kind or entries[i].id~=e.id then issue='hotbuild.editor.status.legacy_order'; break end
            end end
            return result,issue
        end
        local name=Controls.Field(frame,L,ratio,344,80,354,64)
        local nameWarning=Text(frame,'',440,58,Theme.Metrics.label,C.danger)
        local function InvalidName(value)
            return type(value)=='string' and string.find(value,'[^ -~]')~=nil
        end
        local function RefreshNameWarning(value)
            local invalid=InvalidName(value)
            name:SetInvalid(invalid)
            nameWarning:SetText(invalid and T('hotbuild.editor.status.invalid_name') or '')
        end
        Load=function(binding)
            loading=true; draft=binding; dirty=false; legacyIssue=nil; buildingTop=1
            memory.bindingId=binding and binding.id or nil
            if binding then
                if binding.grid then grid=Clone(binding.grid) else grid,legacyIssue=ImportLegacy(binding.entries) end
                name:SetText(binding.name)
            else grid={buildings={},units={LAND={},AIR={},NAVAL={},GATE={}}}; name:SetText('') end
            grid.units.GATE=grid.units.GATE or {}
            for _,domain in ipairs(domains) do
                local row=grid.units[domain] or {}; grid.units[domain]=row
                for _,faction in ipairs(factions) do
                    local value=row[faction]
                    if domain~='GATE' and type(value)=='string' then
                        local record=catalog:Get(value)
                        if record and record.kind=='SACU' and not grid.units.GATE[faction] then
                            grid.units.GATE[faction]=value; row[faction]=nil; value=nil
                        end
                    end
                    if domain~='GATE' and type(value)=='table' then
                        for _,tier in ipairs(unitSlotOrder) do
                            local record=value[tier] and catalog:Get(value[tier])
                            if record and record.kind=='SACU' and not grid.units.GATE[faction] then
                                grid.units.GATE[faction]=value[tier]; value[tier]=nil
                            end
                        end
                    end
                    if type(value)=='string' and domain~='GATE' then
                        local record=catalog:Get(value); local tier=record and UnitSlot(record.tech)
                        if tier then row[faction]={[tier]=value} end
                    end
                end
            end
            loading=false
            if s then s.grid=grid; s.draft=draft; s.legacyIssue=legacyIssue; s.buildingTop=buildingTop end
            RefreshNameWarning(binding and binding.name or '')
            if saveButton then saveButton:SetEnabled(false) end
        end
        local previousNameChanged=name.OnTextChanged
        name.OnTextChanged=function(self,value,previous)
            if previousNameChanged then previousNameChanged(self,value,previous) end
            RefreshNameWarning(value)
            if draft and not loading then draft.name=value; Change() end
        end
        local function Writable()
            if not draft then Status(T('hotbuild.common.create_or_select'),true); return false end
            if legacyIssue then Status(T(legacyIssue)..' '..T('hotbuild.editor.status.create_binding'),true); return false end
            return true
        end
        Panel(frame, 24, 20, 4, 24, C.accent):DisableHitTest()
        Text(frame, 'hotbuild.page.hotbuild.title', 40, 16, Theme.Metrics.title)
        Text(frame,T('hotbuild.editor.binding'),24,58,Theme.Metrics.secondaryText,C.text,Theme.Fonts.heading)
        Text(frame,T('hotbuild.editor.name'),344,58,Theme.Metrics.secondaryText,C.text,Theme.Fonts.heading)
        local selectorButton=Button(frame,'',24,80,304,function() end)
        local selectorLabel=Text(selectorButton,'',12,7,Theme.Metrics.buttonText)
        Text(selectorButton,'▼',276,8,Theme.Metrics.label,C.muted)
        Tooltip.AddAutoUpdatedControlTooltip(selectorButton,function() return draft and draft.name or '' end,function() return '' end)
        local listPanel, listOverlay, listTop, deleteIntent = nil, nil, 1, nil
        local deleteReceipt
        local visibleRows, rowHeight = 9, 38
        local function CloseList()
            deleteIntent=nil; deleteReceipt=nil
            if listPanel then listPanel:Destroy(); listPanel=nil end
            if listOverlay then listOverlay:Destroy(); listOverlay=nil end
        end
        local function BuildList()
            if listPanel then listPanel:Destroy(); listPanel=nil end
            if listOverlay then listOverlay:Destroy(); listOverlay=nil end
            local bindings=service.model:List()
            local listHeight=12+visibleRows*rowHeight
            listTop=math.max(1,math.min(listTop,math.max(1,table.getn(bindings)-visibleRows+1)))
            listOverlay=Panel(frame,0,0,1080,920,C.transparent)
            listOverlay.Depth:Set(function() return frame.Depth()+80 end)
            listOverlay.HandleEvent=function(self,e)
                if e.Type=='ButtonPress' then CloseList() end
                return true
            end
            listPanel=Group(frame); local panel=listPanel
            L(listPanel):AtLeftTopIn(frame,24,120):Width(372):Height(listHeight)
            Theme.AnimateAnchored(listPanel,frame,L,24,120)
            listPanel.Depth:Set(function() return frame.Depth()+100 end)
            local background=Panel(listPanel,0,0,372,listHeight,C.canvas); background.Depth:Set(listPanel.Depth)
            Theme.Outline(background,L,372,listHeight)
            local slots={}
            local function PaintDelete(slot)
                local armed=slot.record and deleteIntent==slot.record.id
                slot.delete:SetSolidColor(armed and C.selected or C.danger)
                slot.deleteOutline(armed and C.accentText or C.border)
                slot.deleteLabel:SetColor(armed and C.accentText or C.text)
            end
            local function PaintSelect(slot,hovered)
                local selected=slot.record and draft and draft.id==slot.record.id
                if hovered then
                    slot.select:SetSolidColor(C.hover); slot.selectOutline(C.selectedBorder)
                else
                    slot.select:SetSolidColor(selected and C.selected or C.raised)
                    slot.selectOutline(selected and C.selectedBorder or C.border)
                end
            end
            local function RenderRows()
                for i=1,visibleRows do
                    local slot=slots[i]
                    local binding=bindings[listTop+i-1]
                    slot.record=binding
                    if binding then
                        slot.select:Show(); slot.delete:Show()
                        slot.label:SetText(Fitted(slot.label,binding.name,280))
                        PaintSelect(slot,false); PaintDelete(slot)
                    else
                        slot.select:Hide(); slot.delete:Hide()
                    end
                end
            end
            local function MoveTop(delta)
                listTop=math.max(1,math.min(math.max(1,table.getn(bindings)-visibleRows+1),listTop+delta))
                RenderRows()
            end
            for i=1,visibleRows do
                local slot={}
                slot.select=Panel(listPanel,8,6+(i-1)*rowHeight,300,34,C.raised)
                slot.selectOutline=Theme.Outline(slot.select,L,300,34)
                slot.label=Text(slot.select,'',10,0,Theme.Metrics.secondaryText); L(slot.label):AtCenterIn(slot.select)
                slot.delete=Panel(listPanel,314,6+(i-1)*rowHeight,34,34,C.danger)
                slot.deleteOutline=Theme.Outline(slot.delete,L,34,34)
                slot.deleteLabel=Text(slot.delete,'×',0,0,19); L(slot.deleteLabel):AtCenterIn(slot.delete)
                slot.select.HandleEvent=function(self,e)
                    if e.Type=='MouseEnter' then PaintSelect(slot,true)
                    elseif e.Type=='MouseExit' then PaintSelect(slot,false)
                    elseif e.Type=='WheelRotation' then MoveTop(e.WheelRotation>0 and -1 or 1)
                    elseif e.Type=='ButtonPress' and slot.record then
                        local id=slot.record.id
                        if not MayLeave('select:'..id) then return true end
                        Load(service.model:Get(id)); CloseList(); SyncSelector(); Refresh()
                    end
                    return true
                end
                Tooltip.AddAutoUpdatedControlTooltip(slot.select,function() return slot.record and slot.record.name or '' end,function() return '' end)
                slot.delete.HandleEvent=function(self,e)
                    if listPanel~=panel or IsDestroyed(self) then return true end
                    local binding=slot.record
                    if not binding then return true end
                    if e.Type=='MouseEnter' then
                        self:SetSolidColor(deleteIntent==binding.id and C.selected or C.hover)
                        slot.deleteOutline(C.selectedBorder)
                    elseif e.Type=='MouseExit' then
                        PaintDelete(slot)
                    elseif e.Type=='ButtonPress' and e.Modifiers and e.Modifiers.Left
                        and not e.Modifiers.Right and not e.Modifiers.Middle then
                        if dirty then Status(T('hotbuild.editor.status.save_or_confirm'),true); return true end
                        if deleteIntent~=binding.id then
                            local receipt,why=service:PrepareDelete('preset',binding.id)
                            if not receipt then deleteIntent=nil; deleteReceipt=nil; RenderRows(); Status(why,true); return true end
                            deleteIntent=binding.id; deleteReceipt=receipt
                            RenderRows()
                            local names=table.concat(receipt.assignments.keys,', ')
                            Status(names=='' and T('hotbuild.editor.status.delete_confirm',receipt.record.name)
                                or T('hotbuild.editor.status.delete_confirm_keys',receipt.record.name,names),true)
                            return true
                        end
                        local receipt=deleteReceipt
                        deleteIntent=nil; deleteReceipt=nil
                        local saved,msg=service:Commit(nil,binding.id,receipt)
                        if saved then
                            if draft and draft.id==binding.id then Load(service.model:List()[1]) end
                            SyncSelector(); Refresh()
                        end
                        Status(saved and T('hotbuild.editor.status.deleted') or msg,not saved)
                        BuildList()
                    end
                    return true
                end
                Tooltip.AddAutoUpdatedControlTooltip(slot.delete,function() return T('hotbuild.editor.delete_binding') end,function()
                    if deleteReceipt and slot.record and slot.record.id==deleteIntent then
                        return deleteReceipt.record.name..' · '..table.concat(deleteReceipt.assignments.keys,', ')
                    end
                    return slot.record and slot.record.name or ''
                end)
                slots[i]=slot
            end
            function listPanel:GetScrollValues()
                local total=table.getn(bindings)
                return 1,math.max(visibleRows,total),listTop,math.max(listTop,math.min(total,listTop+visibleRows-1))
            end
            function listPanel:IsScrollable() return table.getn(bindings)>visibleRows end
            function listPanel:ScrollSetTop(axis,value)
                listTop=math.max(1,math.min(math.max(1,table.getn(bindings)-visibleRows+1),math.floor(value)))
                RenderRows()
            end
            function listPanel:ScrollLines(axis,delta) self:ScrollSetTop(axis,listTop+delta) end
            function listPanel:ScrollPages(axis,delta) self:ScrollSetTop(axis,listTop+delta*visibleRows) end
            local function ScrollList(self,e)
                if e.Type=='WheelRotation' then MoveTop(e.WheelRotation>0 and -1 or 1) end
                return true
            end
            background.HandleEvent=ScrollList
            listPanel.HandleEvent=ScrollList
            RenderRows()
            if listPanel:IsScrollable() then Controls.Scrollbar(listPanel,L,-20) end
        end
        local function OpenList()
            CloseList()
            BuildList()
        end
        local selectorButtonHandle=selectorButton.HandleEvent
        selectorButton.HandleEvent=function(self,e)
            if e.Type=='ButtonPress' and not (e.Modifiers and e.Modifiers.Right) then
                if listPanel then CloseList() else deleteIntent=nil; OpenList() end
                return true
            end
            return selectorButtonHandle(self,e)
        end
        SyncSelector=function()
            local suffix=(dirty and '  •' or '')..(draft and not service.model:Get(draft.id) and ' *' or '')
            local width=252-selectorLabel:GetStringAdvance(suffix)/scale
            selectorLabel:SetText(draft and Fitted(selectorLabel,draft.name,width)..suffix or T('hotbuild.editor.no_bindings'))
        end
        Button(frame,T('hotbuild.editor.create_new'),714,80,162,function()
            if not MayLeave('new') then return end
            CloseList()
            local id, reason=service:NextBindingId('preset')
            if not id then s.statusFn(reason,true); return end
            Load({id=id,name=T('hotbuild.editor.status.new_binding'),key='',entries={}}); Change(); SyncSelector(); Refresh()
        end)
        frame.RequestClose=function()
            if MayLeave('close',function(allowed) if allowed then frame:Destroy() end end) then frame:Destroy() end
        end
        frame.CanLeave=MayLeave
        if not embedded then Button(frame,'×',1038,8,30,frame.RequestClose) end
        Text(frame,T('hotbuild.editor.buildings'),24,132,Theme.Metrics.heading,C.text,Theme.Fonts.heading)
        Text(frame,T('hotbuild.editor.build_order_hint'),152,135,Theme.Metrics.secondaryText,C.muted)
        local function FactionHeaders(y)
            for col,f in ipairs(factions) do
                local faction=f
                local texture,pixels=Theme.FactionIcon(faction,32*scale)
                local size=math.min(32,pixels/scale)
                local icon=Bitmap(frame); icon:SetTexture(texture)
                -- The lower header sits above the mask covering the fifth building row.
                icon.Depth:Set(function() return frame.Depth()+30 end)
                L(icon):AtLeftTopIn(frame,190+(col-1)*247-size/2,y-size/2):Width(size):Height(size)
                Tooltip.AddAutoUpdatedControlTooltip(icon,function() return faction end,function() return '' end)
            end
        end
        FactionHeaders(176)
        local styles=Controls.FactionStyles()
        local function OpenOverview(units)
            if CloseOverview then return end
            local bindings=service.model:List()
            -- Work on the model's copies. Replace the saved version of this
            -- preset, including removals, without committing the draft.
            if dirty and draft and not legacyIssue then
                local index=table.getn(bindings)+1
                for i,binding in ipairs(bindings) do
                    if binding.id==draft.id then index=i; break end
                end
                local current={id=draft.id,name=draft.name,entries=Entries(grid),draft=true}
                if index>table.getn(bindings) then table.insert(bindings,current) else bindings[index]=current end
            end
            local keyboard=service.keyboardBindings
            local overview=import('/mods/ClaretHotbuild/modules/AssignmentOverview.lua')
            CloseOverview=overview.Open({
                frame=frame,L=L,Theme=Theme,T=T,Panel=Panel,Text=Text,Button=Button,Controls=Controls,
                Tooltip=Tooltip,Escape=Escape,UI=UI,Bitmap=Bitmap,scale=scale,ratio=ratio,fit=Fitted,
                styles=styles,factions=factions,catalog=catalog,fold=Fold,bindings=bindings,
                keys=keyboard and keyboard:PresetKeys() or {},lesson=lesson,
                onClose=function() CloseOverview=nil end,
            },units)
        end
        Button(frame,T('hotbuild.overview.buildings'),892,124,164,function() OpenOverview(false) end)
        local cells,unitCells={},{}
        local visibleRows=4
        local peekHeight=14
        local viewport
        local Pick
        local function PaintCell(cell)
            local style=cell.style
            local fill=cell.filled and style.filled or style.empty
            cell.control:SetSolidColor(cell.pressed and style.pressed or cell.hovered and style.hover or fill)
            cell.outline(cell.hovered and style.edge or cell.template and C.accentText or style.border)
        end
        local function CellFeedback(cell,event)
            if event=='MouseEnter' then cell.hovered=true
            elseif event=='MouseExit' then cell.hovered=false; cell.pressed=false
            elseif event=='ButtonPress' then cell.pressed=true
            elseif event=='ButtonRelease' then cell.pressed=false
            else return end
            PaintCell(cell)
        end
        local function Tile(owner,x,y,kind,rowIndex,faction)
            local tile=Panel(owner,x,y,232,59,C.surface); local outline=Theme.Outline(tile,L,232,59)
            local icon=Panel(tile,8,8,42,42,C.canvas); icon:DisableHitTest()
            local title=Text(tile,'+',0,0,24,C.muted); L(title):AtCenterIn(tile)
            local label=Text(tile,'',58,29,Theme.Metrics.buttonText)
            local tech=Text(tile,'',58,8,Theme.Metrics.secondaryText,styles[faction].label,Theme.Fonts.heading)
            local badge=Panel(tile,58,7,70,18,C.selected); badge:DisableHitTest()
            local badgeOutline=Theme.Outline(badge,L,70,18,C.selectedBorder)
            local badgeText=Text(badge,T('hotbuild.editor.template'),0,0,Theme.Metrics.caption,C.accentText); L(badgeText):AtCenterIn(badge)
            badge:Hide()
            local data={control=tile,icon=icon,title=title,label=label,tech=tech,badge=badge,badgeOutline=badgeOutline,
                kind=kind,rowIndex=rowIndex,faction=faction,outline=outline,style=styles[faction]}
            tile.HandleEvent=function(self,e)
                CellFeedback(data,e.Type)
                if e.Type=='ButtonPress' then
                    if not Writable() then return true end
                    local idx=data.kind=='STRUCTURE' and (buildingTop+data.rowIndex-1) or nil
                    local row=data.kind=='STRUCTURE' and grid.buildings[idx]
                        or (grid.units[data.kind] and grid.units[data.kind][faction])
                    if e.Modifiers and e.Modifiers.Right then
                        if data.kind=='STRUCTURE' and row and row[faction] then
                            row[faction]=nil; Change(); Refresh()
                        elseif data.kind~='STRUCTURE' and row and row[data.tier] then
                            row[data.tier]=nil; Change(); Refresh()
                        end
                    else
                        if data.kind=='STRUCTURE' then
                            BuildingLog('open',idx,faction,row and row[faction],table.getn(grid.buildings),visibleRows)
                        end
                        Pick(data.kind,idx,faction,data.tier)
                    end
                    return true
                end
                return true
            end
            Tooltip.AddAutoUpdatedControlTooltip(tile,function() return data.full or '' end,function() return '' end)
            data.kind=kind; data.rowIndex=rowIndex; data.tier=nil
            return data
        end
        local function UnitTile(owner,x,y,kind,faction)
            local tile=Panel(owner,x,y,232,64,C.canvas)
            local slots={}
            local tiers=kind=='GATE' and {'SACU'} or visibleUnitTiers
            for index,tier in ipairs(tiers) do
                local slotTier=tier
                local slotX=kind=='GATE' and 79 or (index-1)*79
                local cell=Panel(tile,slotX,0,74,64,C.surface)
                local outline=Theme.Outline(cell,L,74,64,C.border)
                local tierLabel=Text(cell,slotTier,0,0,Theme.Metrics.label,C.muted,Theme.Fonts.heading)
                L(tierLabel):AtCenterIn(cell,-22)
                local icon=Bitmap(cell); icon:DisableHitTest()
                L(icon):AtCenterIn(cell,8):Width(42):Height(42)
                local empty=Text(cell,'+',0,0,24,C.muted); L(empty):AtCenterIn(cell,8)
                local data={control=cell,tier=slotTier,tierLabel=tierLabel,icon=icon,empty=empty,outline=outline,style=styles[faction]}
                cell.HandleEvent=function(self,e)
                    CellFeedback(data,e.Type)
                    if e.Type=='ButtonPress' then
                        if not Writable() then return true end
                        if e.Modifiers and e.Modifiers.Right then
                            local row=grid.units[kind] or {}; local assigned=row[faction]
                            if kind=='GATE' and type(assigned)=='string' then
                                row[faction]=nil; Change(); Refresh()
                            elseif type(assigned)=='table' and assigned[slotTier] then
                                assigned[slotTier]=nil; Change(); Refresh()
                            end
                        else
                            local pickerTier
                            if kind~='GATE' then pickerTier=slotTier end
                            Pick(kind,nil,faction,pickerTier)
                        end
                        return true
                    end
                    return true
                end
                Tooltip.AddAutoUpdatedControlTooltip(cell,function() return data.full or slotTier end,function() return '' end)
                slots[slotTier]=data
            end
            return {control=tile,slots=slots,kind=kind,faction=faction}
        end
        viewport=Panel(frame,74,195,985,260+peekHeight,C.canvas)
        for row=1,6 do
            cells[row]={}
            for col,f in ipairs(factions) do cells[row][col]=Tile(viewport,0+(col-1)*247,(row-1)*65,'STRUCTURE',row,f) end
        end
        local peekMask=Panel(viewport,0,260+peekHeight,985,59-peekHeight,C.canvas)
        peekMask.Depth:Set(function() return viewport.Depth()+20 end)
        peekMask.HandleEvent=function(self,e)
            if e.Type=='WheelRotation' then return viewport.HandleEvent(viewport,e) end
            return true
        end
        local rowControls={}
        local function MoveBuildingRow(index,delta)
            local target=index+delta
            local count=table.getn(grid.buildings)
            if not Writable() or target<1 or target>count or index<1 or index>count then return end
            grid.buildings[index],grid.buildings[target]=grid.buildings[target],grid.buildings[index]
            Change(); Refresh()
        end
        local hoveredRowArrow
        local function RowArrow(owner,glyph,x,y,delta)
            local button=Panel(owner,x,y,24,24,C.raised)
            local outline=Theme.Outline(button,L,24,24)
            local label=Text(button,glyph,0,-1,18,C.muted); L(label):AtCenterIn(button)
            button.enabled=true
            local hovered=false
            local function ApplyStyle()
                button:SetSolidColor(not button.enabled and C.canvas or (hovered and C.hover or C.raised))
                outline(not button.enabled and C.canvas or (hovered and C.selectedBorder or C.border))
                label:SetColor(not button.enabled and C.disabledText or (hovered and C.text or C.muted))
            end
            button.ClearHover=function()
                hovered=false
                button.hovered=false
                ApplyStyle()
            end
            button.applyStyle=ApplyStyle
            button.HandleEvent=function(self,e)
                if e.Type=='MouseEnter' and self.enabled then
                    if hoveredRowArrow and hoveredRowArrow~=button then hoveredRowArrow.ClearHover() end
                    hovered=true
                    button.hovered=true
                    hoveredRowArrow=button
                    ApplyStyle()
                elseif e.Type=='MouseExit' then
                    hovered=false
                    button.hovered=false
                    if hoveredRowArrow==button then hoveredRowArrow=nil end
                    ApplyStyle()
                elseif e.Type=='ButtonPress' and not (e.Modifiers and e.Modifiers.Right) then
                    if not self.enabled then return true end
                    local index=(s and s.buildingTop or buildingTop)+self.row
                    MoveBuildingRow(index,delta); return true
                end
                return true
            end
            Tooltip.AddAutoUpdatedControlTooltip(button,function()
                return T(delta<0 and 'hotbuild.editor.move_row_up' or 'hotbuild.editor.move_row_down')
            end,function() return '' end)
            return {control=button,label=label,outline=outline,delta=delta}
        end
        for row=1,6 do
            local num=Text(frame,'',28,195+(row-1)*65+20,13,C.muted)
            local up=RowArrow(frame,'↑',48,195+(row-1)*65+8,-1)
            local down=RowArrow(frame,'↓',48,195+(row-1)*65+34,1)
            rowControls[row]={number=num,up=up,down=down}
        end
        viewport.HandleEvent=function(self,e)
            if e.Type=='WheelRotation' then
                local max=math.max(1,table.getn(grid.buildings)-visibleRows+1)
                buildingTop=math.max(1,math.min(max,buildingTop+(e.WheelRotation>0 and -1 or 1)))
                -- Refresh reads the state stored on s; keep it in sync before redraw.
                if s then s.buildingTop=buildingTop end
                Refresh(); return true
            end
            return true
        end
        function viewport:GetScrollValues()
            local count=table.getn(grid.buildings)
            local top=s and s.buildingTop or buildingTop
            return 1,math.max(visibleRows,count),top,math.min(count,top+visibleRows-1)
        end
        function viewport:IsScrollable() return table.getn(grid.buildings)>visibleRows end
        function viewport:ScrollSetTop(axis,value)
            local count=table.getn(grid.buildings)
            local max=math.max(1,count-visibleRows+1)
            buildingTop=math.max(1,math.min(max,math.floor(value)))
            if s then s.buildingTop=buildingTop end
            Refresh()
        end
        function viewport:ScrollLines(axis,delta) self:ScrollSetTop(axis,buildingTop+delta) end
        function viewport:ScrollPages(axis,delta) self:ScrollLines(axis,delta*math.max(1,visibleRows-1)) end
        for row=1,6 do for col=1,4 do
            local tile=cells[row][col].control; local handle=tile.HandleEvent
            tile.HandleEvent=function(self,e)
                if e.Type=='WheelRotation' then return viewport.HandleEvent(viewport,e) end
                return handle(self,e)
            end
        end end
        local buildingScrollbar
        local unitHeading=Text(frame,T('hotbuild.editor.unit_orders'),24,484,Theme.Metrics.heading,C.text,Theme.Fonts.heading)
        unitHeading.Depth:Set(function() return viewport.Depth()+30 end)
        local allUnits=Button(frame,T('hotbuild.overview.units'),892,480,164,function() OpenOverview(true) end)
        allUnits.Depth:Set(function() return viewport.Depth()+30 end)
        FactionHeaders(534)
        for index,domain in ipairs(domains) do
            -- Each 92-unit row owns its caption band (28) and cells (64).
            local y=524+(index-1)*92
            local heading=Group(frame); L(heading):AtLeftTopIn(frame,74,y):Width(973):Height(28)
            heading:DisableHitTest()
            local caption=T('hotbuild.domain_header.'..string.lower(domain))
            local label=Text(heading,caption,0,0,Theme.Metrics.buttonText,C.text,Theme.Fonts.heading)
            L(label):AtCenterIn(heading)
            local lineWidth=math.floor((973-label:GetStringAdvance(caption)/scale)/2)-12
            for _,x in ipairs({lineWidth-40,973-lineWidth}) do
                local line=Panel(heading,x,14,40,1,C.border)
                line.Height:Set(math.max(1,L:ScaleNumber(1))); line:DisableHitTest()
            end
            unitCells[domain]={}
            for col,f in ipairs(factions) do
                unitCells[domain][col]=UnitTile(frame,74+(col-1)*247,y+28,domain,f)
            end
        end
        SaveDraft=function()
            if not Writable() then return end
            if not dirty then Status(T('hotbuild.common.no_changes')); return end
            if InvalidName(draft.name) then Status(T('hotbuild.common.name_ascii'),true); return end
            local candidate=CandidateForBinding(draft,grid)
            if compatibility then
                local checked,valid,message,details
                if service.ValidatePreset then checked,valid,message,details=pcall(service.ValidatePreset,service,candidate)
                else checked,valid,message,details=pcall(compatibility.ValidateBinding,candidate,service.contextModel,catalog) end
                if not checked then Status(T('hotbuild.editor.status.validate_failed'),true); return false end
                if checked and not valid then ShowCompatibilityDialog(tostring(message)); return false end
            end
            draft.grid=Clone(candidate.grid); draft.entries=Clone(candidate.entries)
            local saved,msg=service:Commit(draft)
            if saved then Load(service.model:Get(draft.id)); SyncSelector(); Refresh() end
            Status(saved and (msg or T('hotbuild.editor.status.saved_hint')) or msg,not saved)
            return saved
        end
        saveButton=Button(frame,T('hotbuild.common.save'),892,80,164,function() SaveDraft() end,true)
        saveButton:SetEnabled(false)
        local keyHint,keyList
        local function ShowKeys(assigned)
            local keys=table.concat(assigned,', ')
            if keys==keyList then return end
            keyList=keys
            if keyHint then keyHint:Destroy() end
            keyHint=Panel(frame,0,18,1,28,C.transparent)
            local count=table.getn(assigned)
            local caption=T('hotbuild.common.used_keys',count==0 and '—' or '')
            local label=Text(keyHint,caption,0,5,Theme.Metrics.secondaryText,C.muted)
            local width=math.ceil(label:GetStringAdvance(caption)/scale)
            -- Bound the header even for presets assigned to many modifier combinations.
            for i=1,math.min(count,6) do
                local value=i==6 and count>6 and ('+'..(count-5)) or assigned[i]
                local shown=Fitted(label,value,100)
                local w=math.max(32,math.ceil(label:GetStringAdvance(shown)/scale)+16)
                local cap=Panel(keyHint,width+8,0,w,28,C.raised); cap:DisableHitTest()
                Theme.Outline(cap,L,w,28,C.border,2)
                local key=Text(cap,shown,0,0,Theme.Metrics.secondaryText,C.text)
                L(key):AtCenterIn(cap)
                width=width+8+w
            end
            L(keyHint):AtLeftTopIn(frame,(embedded and 1056 or 1024)-width,18):Width(width)
            if count>0 then
                Tooltip.AddAutoUpdatedControlTooltip(keyHint,function() return caption end,function() return keys end)
            end
        end
        -- Picker is created once per click and destroyed on selection/close.
        local popup, pickerOverlay, pickerPreview
        ClosePopup=function()
            if pickerPreview then pickerPreview:Destroy(); pickerPreview=nil end
            if popup then popup:Destroy(); popup=nil end
            if pickerOverlay then pickerOverlay:Destroy(); pickerOverlay=nil end
        end
        local pickerApplyState={
            eq=eq,catalog=catalog,entries=Entries,visibleRows=visibleRows,
            getGrid=function() return grid end,
            change=Change,closePopup=ClosePopup,status=Status,
            refresh=function() if Refresh then Refresh() end end,
        }
        local function PickCategory(r)
            if r.templateData then return T('hotbuild.editor.picker.templates') end
            if r.unitTemplate then return T('hotbuild.editor.picker.unit_templates') end
            local labels={'hotbuild.editor.picker.production','hotbuild.editor.picker.economy','hotbuild.editor.picker.defense','hotbuild.editor.picker.other_buildings','hotbuild.editor.picker.units'}
            return T(labels[Categories(r)])
        end
        Pick=function(kind,index,faction,tier)
            ClosePopup()
            local refreshTemplates=rawget(catalog,'RefreshTemplates')
            if refreshTemplates then catalog:RefreshTemplates() end
            pickerOverlay=Panel(frame,0,0,1080,920,'00000000'); pickerOverlay.Depth:Set(function() return frame.Depth()+90 end)
            pickerOverlay.HandleEvent=function(self,e)
                if e.Type=='ButtonPress' then ClosePopup() end
                return true
            end
            popup=Group(frame); L(popup):Width(720):Height(610):AtCenterIn(frame); popup.Depth:Set(function() return frame.Depth()+100 end)
            Theme.AnimateCentered(popup,frame,L)
            local backdrop=Panel(popup,0,0,720,610,C.surface); backdrop.Depth:Set(popup.Depth); backdrop.HandleEvent=function() return true end
            Theme.Outline(backdrop,L,720,610,C.selectedBorder)
            Text(popup,T('hotbuild.editor.choose_object',faction,tier and (' · '..tier) or ''),18,12,18)
            Text(popup,T(kind=='GATE' and 'hotbuild.editor.gate_hint' or 'hotbuild.editor.tier_hint'),18,39,12,C.muted)
            Button(popup,'×',682,8,30,ClosePopup)
            local search=Controls.Field(popup,L,ratio,18,64,684,80,T('hotbuild.common.search'))
            local container=Panel(popup,18,105,662,478,C.canvas)
            local scrollbar
            local pool,found,top={}, {},1
            local ShowPreview, HidePreview
            local function Render()
                if HidePreview then HidePreview() end
                local q=search.GetText and search:GetText() or ''
                local candidates=catalog:List({search='',faction=faction,kind=kind})
                found={}; q=Fold(q)
                for _,record in ipairs(candidates) do
                    if (not tier or UnitSlot(record.tech)==tier)
                        and (q=='' or string.find(Fold(TileName(record,displayCatalog)),q,1,true)
                        or string.find(Fold(record.search or record.name),q,1,true)
                        or ((record.templateData or record.unitTemplate) and string.find(Fold(record.name),q,1,true))) then
                        table.insert(found,record)
                    end
                end
                table.sort(found,function(a,b)
                    local left=a.templateData~=nil or a.unitTemplate==true
                    local right=b.templateData~=nil or b.unitTemplate==true
                    if left~=right then return left end
                    local ta,tb=techRank[a.tech] or 5,techRank[b.tech] or 5
                    if ta~=tb then return ta<tb end
                    local ca,cb=Categories(a),Categories(b)
                    if ca~=cb then return ca<cb end
                    if a.name~=b.name then return a.name<b.name end
                    return a.id<b.id
                end)
                top=math.max(1,math.min(top,math.max(1,table.getn(found)-10)))
                if scrollbar then
                    if container:IsScrollable() then scrollbar:Show() else scrollbar:Hide() end
                end
                for i,slot in ipairs(pool) do
                    local r=found[top+i-1]; slot.record=r
                    if r then
                        slot.control:Show(); slot.control:SetSolidColor(C.raised)
                        if slot.outline then slot.outline((r.templateData or r.unitTemplate) and C.accent or C.border) end
                        slot.icon:SetTexture(UI.UIFile(r.icon,true)); slot.title:SetText(TileName(r,displayCatalog))
                        slot.title:SetColor((r.templateData or r.unitTemplate) and C.accentText or C.text)
                        if r.templateData then
                            slot.meta:SetText(T('hotbuild.editor.template_count',table.getn(r.templateData)-2))
                        elseif r.unitTemplate then
                            slot.meta:SetText(T('hotbuild.editor.unit_template_count',r.unitCount or 0))
                        else
                            slot.meta:SetText(r.tech..' · '..r.id)
                        end
                        slot.meta:SetColor((r.templateData or r.unitTemplate) and C.accentText or C.muted)
                    else slot.control:Hide() end
                end
            end
            function container:GetScrollValues(axis) return 1,math.max(11,table.getn(found)),top,top+10 end
            function container:IsScrollable() return table.getn(found)>11 end
            function container:ScrollSetTop(axis,value) top=math.floor(value); Render() end
            function container:ScrollLines(axis,delta) self:ScrollSetTop(axis,top+delta) end
            function container:ScrollPages(axis,delta) self:ScrollLines(axis,delta*11) end
            container.HandleEvent=function(self,e)
                if e.Type=='WheelRotation' then self:ScrollLines(nil,e.WheelRotation>0 and -1 or 1) end
                return true
            end
            scrollbar=Controls.Scrollbar(container,L,8)
            -- Hover preview: a template row shows its composition without leaving the list.
            local LayerTexture={LAND='/textures/ui/common/icons/units/land_up.dds',
                NAVAL='/textures/ui/common/icons/units/sea_up.dds',
                AIR='/textures/ui/common/icons/units/air_up.dds'}
            -- Skirt size and centre offset exactly as the game's own template maths
            -- (lua/ui/templateUtils.lua, ReUI.Construction.Templates): icons are
            -- centred on their anchor and sized by the skirt, so neighbours tile.
            local function SkirtOf(member)
                local bp=member and member.blueprint
                local foot=type(bp)=='table' and rawget(bp,'Footprint') or nil
                local phys=type(bp)=='table' and rawget(bp,'Physics') or nil
                local fx=type(foot)=='table' and tonumber(rawget(foot,'SizeX')) or nil
                local fz=type(foot)=='table' and tonumber(rawget(foot,'SizeZ')) or nil
                fx=fx or (type(bp)=='table' and tonumber(rawget(bp,'SizeX'))) or 1
                fz=fz or (type(bp)=='table' and tonumber(rawget(bp,'SizeZ'))) or 1
                local sx=type(phys)=='table' and tonumber(rawget(phys,'SkirtSizeX')) or nil
                local sz=type(phys)=='table' and tonumber(rawget(phys,'SkirtSizeZ')) or nil
                local ox=type(phys)=='table' and tonumber(rawget(phys,'SkirtOffsetX')) or 0
                local oz=type(phys)=='table' and tonumber(rawget(phys,'SkirtOffsetZ')) or 0
                local w=math.max(1,sx or fx)
                local h=math.max(1,sz or fz)
                return w,h,((ox+((w+ox)-fx))/2),((oz+((h+oz)-fz))/2)
            end
            -- Terrain under a building follows its layer, as the game's preview does.
            local function LayerOf(member)
                local kind=member and member.kind or nil
                if kind~='STRUCTURE' then
                    if kind=='AIR' then return 'AIR' end
                    if kind=='NAVAL' then return 'NAVAL' end
                    return 'LAND'
                end
                local bp=member.blueprint
                local hash=type(bp)=='table' and rawget(bp,'CategoriesHash') or nil
                if type(hash)=='table' and hash.NAVAL then return 'NAVAL' end
                local list=type(bp)=='table' and rawget(bp,'Categories') or nil
                if type(list)=='table' then
                    for _,value in ipairs(list) do if value=='NAVAL' then return 'NAVAL' end end
                end
                return 'LAND'
            end
            local function PreviewTile(owner,x,y,w,h,member,count,cell,layer)
                local tile=Panel(owner,x,y,w,h,C.raised)
                local background=layer and LayerTexture[layer] or nil
                if background then tile:SetTexture(background) end
                if member and member.icon then
                    if background then
                        -- Terrain stays visible around the building silhouette.
                        local icon=Panel(tile,0,0,w,h,C.canvas)
                        icon:SetTexture(UI.UIFile(member.icon,true))
                    else
                        tile:SetTexture(UI.UIFile(member.icon,true))
                    end
                end
                -- A cell outline makes every building read as one grid slot.
                if cell then Theme.Outline(tile,L,w,h,C.border) end
                if count and count>1 then
                    local text=tostring(count)
                    local font=math.min(15,math.max(11,math.floor(math.min(w,h)*0.42)))
                    local plateW=math.floor(font*0.6)*string.len(text)+5
                    local plateH=font+3
                    Panel(tile,w-plateW-1,h-plateH-2,plateW,plateH,'b3000000')
                    local badge=Text(tile,text,w-plateW,h-plateH-4,font,'ffffffff')
                    if badge.SetDropShadow then badge:SetDropShadow(true) end
                end
                return tile
            end
            local function PreviewCells(record)
                local cells={}
                if record.unitTemplate then
                    for _,entry in ipairs(record.queueData or {}) do
                        local member=catalog:Get(entry[1])
                        if member then
                            local w,h,ox,oz=SkirtOf(member)
                            table.insert(cells,{member=member,count=entry[2],px=0,pz=0,w=w,h=h,ox=ox,oz=oz})
                        end
                    end
                    return cells
                end
                local data=record.templateData or {}
                for index=3,table.getn(data) do
                    local entry=data[index]
                    local member=catalog:Get(entry[1])
                    if member then
                        local w,h,ox,oz=SkirtOf(member)
                        table.insert(cells,{member=member,px=entry[3] or 0,pz=entry[4] or 0,w=w,h=h,ox=ox,oz=oz})
                    end
                end
                return cells
            end
            HidePreview=function()
                if pickerPreview then pickerPreview:Destroy(); pickerPreview=nil end
            end
            ShowPreview=function(record,slotIndex)
                HidePreview()
                if not (record and (record.templateData or record.unitTemplate)) then return end
                local cells=PreviewCells(record)
                if table.getn(cells)==0 then return end
                local pad,header,maxWidth,maxHeight=12,38,420,230
                local width,height,draw
                if record.unitTemplate then
                    -- Queues read best as one horizontal strip of icons.
                    local count=table.getn(cells)
                    local gap=4
                    local size=math.min(52,math.floor((maxWidth-(count-1)*gap)/count))
                    size=math.max(20,size)
                    local visible=count
                    if visible*(size+gap)-gap>maxWidth then
                        visible=math.max(1,math.floor((maxWidth+gap)/(size+gap)))
                    end
                    local contentW=visible*(size+gap)-gap
                    width=math.max(170,contentW+pad*2)
                    height=header+size+pad
                    draw=function()
                        for index=1,visible do
                            local cell=cells[index]
                            PreviewTile(pickerPreview,pad+(index-1)*(size+gap),header,size,size,
                                cell.member,cell.count,false,nil)
                        end
                        if visible<count then
                            Text(pickerPreview,'+'..(count-visible),pad+contentW+2,header+size-14,11,C.muted)
                        end
                    end
                else
                    -- One scale for the whole template, icons centred on their anchors:
                    -- this is how the game and ReUI lay a template out.
                    local minX,maxX,minZ,maxZ
                    for _,cell in ipairs(cells) do
                        local x0=cell.px-cell.w/2+cell.ox
                        local x1=cell.px+cell.w/2+cell.ox
                        local z0=cell.pz-cell.h/2+cell.oz
                        local z1=cell.pz+cell.h/2+cell.oz
                        minX=minX and math.min(minX,x0) or x0
                        minZ=minZ and math.min(minZ,z0) or z0
                        maxX=maxX and math.max(maxX,x1) or x1
                        maxZ=maxZ and math.max(maxZ,z1) or z1
                    end
                    local spanX=(maxX or 0)-(minX or 0)
                    local spanZ=(maxZ or 0)-(minZ or 0)
                    local midX=((minX or 0)+(maxX or 0))/2
                    local midZ=((minZ or 0)+(maxZ or 0))/2
                    local cell=math.min(44,math.floor(maxWidth/math.max(spanX,spanZ,1)),
                        math.floor(maxHeight/math.max(spanX,spanZ,1)))
                    if spanX<0.01 or spanZ<0.01 or cell<4 then
                        width,height=170,header+14
                        draw=function() end
                    else
                        cell=math.max(4,cell)
                        local contentW=spanX*cell
                        local contentH=spanZ*cell
                        width=math.max(170,math.min(444,contentW+pad*2))
                        height=header+contentH+pad
                        -- Cell outlines stay readable for normal templates; a wall
                        -- template with a hundred parts keeps only the grid gaps.
                        local outlines=table.getn(cells)<=64
                        draw=function()
                            for _,c in ipairs(cells) do
                                local w=c.w*cell
                                local h=c.h*cell
                                local x=pad+contentW/2+(c.px+c.ox-midX)*cell-w/2
                                local z=header+contentH/2+(c.pz+c.oz-midZ)*cell-h/2
                                PreviewTile(pickerPreview,math.floor(x),math.floor(z),
                                    math.max(1,math.floor(w-1)),math.max(1,math.floor(h-1)),
                                    c.member,nil,outlines,LayerOf(c.member))
                            end
                        end
                    end
                end
                local top=105+(slotIndex-1)*43+20-height/2
                top=math.max(107,math.min(math.max(107,583-height-4),top))
                local left=math.max(220,664-width-8)
                pickerPreview=Group(popup); L(pickerPreview):AtLeftTopIn(popup,left,top):Width(width):Height(height)
                pickerPreview.Depth:Set(function() return popup.Depth()+5 end)
                pickerPreview:DisableHitTest()
                Panel(pickerPreview,0,0,width,height,C.canvas)
                Theme.Outline(pickerPreview,L,width,height,C.selectedBorder)
                Text(pickerPreview,TileName(record,displayCatalog),pad,5,13,C.accentText)
                Text(pickerPreview,record.unitTemplate and T('hotbuild.editor.unit_template_count',record.unitCount or 0)
                    or T('hotbuild.editor.template_count',table.getn(record.templateData)-2),pad,21,10,C.muted)
                draw()
            end
            local selection={kind=kind,index=index,faction=faction,tier=tier}
            local function Choose(record)
                ApplyPickerChoice(pickerApplyState,selection,record)
            end
            for i=1,11 do
                local slotIndex=i; local row=Panel(container,0,(i-1)*43,662,41,C.raised)
                local icon=Panel(row,4,3,35,35,C.canvas); icon:DisableHitTest()
                local title=Text(row,'',48,4,13); local meta=Text(row,'',48,23,10,C.muted)
                pool[i]={control=row,icon=icon,title=title,meta=meta,
                    outline=Theme.Outline(row,L,662,41,C.border)}
                row.HandleEvent=function(self,e)
                    if e.Type=='WheelRotation' then HidePreview(); return container.HandleEvent(container,e) end
                    if e.Type=='MouseEnter' then
                        self:SetSolidColor(C.hover)
                        ShowPreview(pool[slotIndex].record,slotIndex)
                    elseif e.Type=='MouseExit' then
                        self:SetSolidColor(C.raised); HidePreview()
                    elseif e.Type=='ButtonPress' and not (e.Modifiers and e.Modifiers.Right) and pool[slotIndex].record then Choose(pool[slotIndex].record); return true end
                    return true
                end
            end
            local previousSearchChanged=search.OnTextChanged
            search.OnTextChanged=function(self,value,previous)
                if previousSearchChanged then previousSearchChanged(self,value,previous) end
                self:ShowSearchHint(value=='')
                top=1; Render()
            end
            if lesson then
                lesson.field=search
                lesson.results=pool
                lesson.preview=function(show)
                    if show then ShowPreview(pool[1].record,1) else HidePreview() end
                end
            end
            search:SetText(lesson and lesson.query or ''); Render()
        end
        local function Draw(cell,id)
            local r=id and catalog:Get(id)
            cell.filled=r~=nil; cell.template=r and r.templateData
            PaintCell(cell)
            cell.full=r and (r.name..' · '..r.id) or (id and T('hotbuild.common.unavailable',id) or T('hotbuild.common.empty_cell'))
            if r then
                cell.icon:SetTexture(UI.UIFile(r.icon,true)); cell.icon:Show(); cell.title:Hide()
                cell.label:SetText(Fitted(cell.label,TileName(r,displayCatalog),166)); cell.label:Show()
                if r.templateData then
                    cell.tech:Hide(); cell.badge:Show()
                else
                    cell.badge:Hide(); cell.tech:SetText(r.tech=='EXPERIMENTAL' and 'T4' or (r.tech=='OTHER' and '' or r.tech))
                    cell.tech:Show()
                end
            else cell.badge:Hide(); cell.tech:Hide(); cell.label:Hide(); cell.icon:Hide(); cell.title:SetText(id and '?' or '+'); cell.title:Show() end
        end
        local function DrawUnit(cell,id)
            local record=id and catalog:Get(id)
            cell.filled=record~=nil; cell.template=record and record.unitTemplate
            PaintCell(cell)
            if record then
                cell.icon:SetTexture(UI.UIFile(record.icon,true)); cell.icon:Show(); cell.empty:Hide()
                cell.tierLabel:SetColor(record.unitTemplate and C.accentText or cell.style.label)
                if record.unitTemplate then
                    cell.tierLabel:SetText('▧ '..cell.tier)
                    cell.full=cell.tier..' · '..T('hotbuild.editor.template')..' · '..TileName(record,displayCatalog)..' · '..record.id
                else
                    cell.tierLabel:SetText(cell.tier)
                    cell.full=cell.tier..' · '..TileName(record,displayCatalog)..' · '..record.id
                end
            else
                cell.tierLabel:SetText(cell.tier); cell.tierLabel:SetColor(C.muted)
                cell.icon:Hide(); cell.empty:SetText(id and '?' or '+'); cell.empty:Show()
                cell.full=cell.tier..' · '..(id and T('hotbuild.common.unavailable',id) or T('hotbuild.common.empty_cell'))
            end
        end
        s={tooltip=Tooltip,grid=grid,empty=Empty,visibleRows=visibleRows,buildingScrollbar=buildingScrollbar,
            layout=L,frame=frame,unitCells=unitCells,unitTiers=visibleUnitTiers,
            service=service,colors=C,compatibility=compatibility,draft=draft,
            buildingTop=buildingTop,rowControls=rowControls,writable=Writable,change=Change,draw=Draw,drawUnit=DrawUnit,
            cells=cells,domains=domains,factions=factions,legacyIssue=legacyIssue,statusFn=Status}
        Refresh=function()
            s.tooltip.DestroyMouseoverDisplay()
            -- Keep exactly one trailing empty build row; additional rows appear as choices are made.
            local count=table.getn(s.grid.buildings)
            while count>1 and s.empty(s.grid.buildings[count]) do RemoveBuildingRow(s.grid.buildings,count); count=count-1 end
            if count==0 then EnsureBuildingRow(s.grid.buildings,1); count=1 end
            if not s.empty(s.grid.buildings[count]) and count<16 then EnsureBuildingRow(s.grid.buildings,count+1); count=count+1 end
            local keyboard=s.service.keyboardBindings
            local assigned=s.draft and keyboard and keyboard.KeysFor and keyboard:KeysFor({kind='preset',id=s.draft.id}) or {}
            ShowKeys(assigned)
            s.buildingTop=math.max(1,math.min(s.buildingTop,math.max(1,count-s.visibleRows+1))); buildingTop=s.buildingTop
            if count>s.visibleRows then
                if s.buildingScrollbar and s.buildingScrollbar.Show then s.buildingScrollbar:Show() end
            elseif s.buildingScrollbar and s.buildingScrollbar.Hide then
                s.buildingScrollbar:Hide()
            end
            for row=1,6 do
                local data=s.grid.buildings[s.buildingTop+row-1] or {}
                local index=s.buildingTop+row-1
                local peek=row==s.visibleRows+1 and index<=16
                if row<=s.visibleRows then
                    s.layout(s.rowControls[row].number):AtLeftTopIn(s.frame,28,195+(row-1)*65+20)
                    s.rowControls[row].number:Show()
                elseif peek then
                    s.layout(s.rowControls[row].number):AtLeftTopIn(s.frame,28,195+(row-1)*65)
                    s.rowControls[row].number:Show()
                else
                    s.rowControls[row].number:Hide()
                end
                s.rowControls[row].number:SetText(string.format('%02d',index))
                s.rowControls[row].number:SetColor(s.empty(data) and s.colors.disabled or s.colors.accentText)
                local movable=row<=s.visibleRows
                for _,arrow in ipairs({s.rowControls[row].up,s.rowControls[row].down}) do
                    local target=index+arrow.delta
                    local enabled=movable and index<=table.getn(s.grid.buildings)
                        and target>=1 and target<=table.getn(s.grid.buildings)
                    local control=arrow.control
                    if movable then control:Show() else control:Hide() end
                    control.row=row-1
                    control.enabled=enabled
                    if not enabled and control==hoveredRowArrow then
                        hoveredRowArrow=nil
                        control.ClearHover()
                    end
                    control.applyStyle()
                end
                for col,f in ipairs(s.factions) do
                    if row<=s.visibleRows or peek then s.cells[row][col].control:Show(); s.draw(s.cells[row][col],data[f]) else s.cells[row][col].control:Hide() end
                end
            end
            for _,domain in ipairs(s.domains) do
                for col,faction in ipairs(s.factions) do
                    local tile=s.unitCells[domain][col]
                    local assigned=(s.grid.units[domain] or {})[faction]
                    for _,tier in ipairs(domain=='GATE' and {'SACU'} or s.unitTiers) do
                        local slot=tile.slots[tier]
                        slot.tier=tier
                        s.drawUnit(slot,domain=='GATE' and assigned or (type(assigned)=='table' and assigned[tier] or nil))
                    end
                end
            end
            if s.legacyIssue then s.statusFn(T(s.legacyIssue)..' '..T('hotbuild.editor.status.create_binding'),true) end
        end
        local initial=memory.bindingId and service.model:Get(memory.bindingId)
        if not initial then
            local id=service:NextBindingId('preset')
            initial=id and {id=id,name=T('hotbuild.editor.status.new_binding'),key='',entries={}} or service.model:List()[1]
        end
        Load(initial)
        buildingScrollbar=Controls.Scrollbar(viewport,L,0)
        s.buildingScrollbar=buildingScrollbar
        SyncSelector(); Refresh()
        local problems=service.model:GetQuarantine()
        if table.getn(problems)>0 then
            s.statusFn(T('hotbuild.problems.summary',table.getn(problems),problems[1].reason),true)
        end
        frame.AfterParentShow=function() Refresh() end
        if lesson then
            if lesson.enterName then lesson.field=name end
            if lesson.dirty then Change() end
            if lesson.picker then Pick(lesson.picker,1,'UEF',lesson.tier) end
            if lesson.overview then OpenOverview(false) end
        end
    end)
    if not ok then frame:Destroy(); error(err) end
    return frame
end
