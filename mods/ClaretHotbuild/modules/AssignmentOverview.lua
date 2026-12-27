-- Read-only snapshot. Use the same catalogs as the picker: engineer-built
-- experimentals belong to buildings, and gates use SACUs rather than T1-T3.
local ranks={T1=1,T2=2,T3=3,EXPERIMENTAL=4}
local columns={UEF=1,AEON=2,CYBRAN=3,SERAPHIM=4}

local function Collect(ctx,units)
    local catalog,T,fold=ctx.catalog,ctx.T,ctx.fold
    local items,byId,used={},{},{}
    local groups={free={},assigned={}}
    local kinds=units and {'LAND','AIR','NAVAL','GATE'} or {'STRUCTURE'}
    for domain,kind in ipairs(kinds) do
        for _,r in ipairs(catalog:List({kind=kind,faction='ALL'})) do
            local rank=ranks[r.tech] or 5
            local eligible=not units or kind=='GATE' or rank<=3
            if eligible and columns[r.faction] and not byId[r.id] and not r.templateData and not r.unitTemplate then
                local name=catalog:DisplayName(r.name,r.id,r.blueprint)
                local tier=rank==4 and 'T4' or rank==5 and T('hotbuild.overview.other') or r.tech
                local title=units and T('hotbuild.domain_header.'..string.lower(kind)) or tier
                local detail=units and (kind=='GATE' and 'SACU' or tier..' · '..title) or tier
                local item={id=r.id,name=name,icon=r.icon,col=columns[r.faction],detail=detail,
                    section=title,order=units and domain or rank,rank=rank,
                    search=fold(name..' '..r.id..' '..detail..' '..r.faction..' '..(r.search or r.name))}
                table.insert(items,item)
                byId[r.id]=item
            end
        end
    end
    local function Group(list,title,detail)
        local group={title=title,detail=detail,search=fold(title..' '..detail),items={}}
        table.insert(list,group)
        return group
    end
    for _,binding in ipairs(ctx.bindings) do
        local group
        for _,entry in ipairs(binding.entries) do
            local item=entry.kind=='blueprint' and byId[entry.id]
            if item then
                if not group then
                    local title=binding.name~='' and binding.name or T('hotbuild.keyboard_editor.s028')
                    local keys=table.concat(ctx.keys[binding.id] or {},', ')
                    if keys=='' then keys=T('hotbuild.overview.no_key') end
                    if binding.draft then keys=T('hotbuild.overview.draft')..' · '..keys end
                    group=Group(groups.assigned,title,keys)
                end
                table.insert(group.items,item)
                used[item.id]=true
            end
        end
    end
    table.sort(items,function(a,b)
        if a.order~=b.order then return a.order<b.order end
        if a.rank~=b.rank then return a.rank<b.rank end
        if a.name~=b.name then return a.name<b.name end
        return a.id<b.id
    end)
    local group
    for _,item in ipairs(items) do
        if not used[item.id] then
            if not group or group.title~=item.section then group=Group(groups.free,item.section,'') end
            table.insert(group.items,item)
        end
    end
    return groups
end

-- Pack each preset independently. A blueprint can appear under multiple
-- presets but contributes only one to the counter.
local function Rows(groups,query)
    local rows,seen,count={},{},0
    for _,group in ipairs(groups) do
        local match=query=='' or string.find(group.search,query,1,true)
        local first=table.getn(rows)
        local offsets={0,0,0,0}
        for _,item in ipairs(group.items) do
            if match or string.find(item.search,query,1,true) then
                local col=item.col
                offsets[col]=offsets[col]+1
                local index=first+offsets[col]
                if not rows[index] then table.insert(rows,{group=group}) end
                rows[index][col]=item
                if not seen[item.id] then seen[item.id]=true; count=count+1 end
            end
        end
    end
    return rows,count
end

function Open(ctx,units)
    local groups=Collect(ctx,units)
    local frame,L,Theme,T=ctx.frame,ctx.L,ctx.Theme,ctx.T
    local C,M=Theme.Colors,Theme.Metrics
    local Panel,Text,Button=ctx.Panel,ctx.Text,ctx.Button
    local Tooltip,Escape=ctx.Tooltip,ctx.Escape
    local overlay=Panel(frame,0,0,1080,920,C.scrim)
    overlay.Depth:Set(function() return frame.Depth()+80 end)
    local dialog=Panel(overlay,0,0,1040,816,C.canvas)
    L(dialog):AtCenterIn(overlay)
    Theme.AnimateCentered(dialog,overlay,L)
    dialog.Depth:Set(function() return overlay.Depth()+10 end)
    dialog.HandleEvent=function() return true end
    Theme.Outline(dialog,L,1040,816,C.border)
    local closed=false
    local function Close()
        if closed then return end
        closed=true
        Escape.PopEscapeHandler()
        Tooltip.DestroyMouseoverDisplay()
        overlay:Destroy()
        ctx.onClose()
    end
    overlay.HandleEvent=function(self,e)
        if e.Type=='ButtonPress' then Close() end
        return true
    end
    Text(dialog,T(units and 'hotbuild.overview.units' or 'hotbuild.overview.buildings'),24,16,M.title)
    Button(dialog,'×',980,12,36,Close)
    local search=ctx.Controls.Field(dialog,L,ctx.ratio,536,64,480,80,T('hotbuild.overview.search'))
    local heading=Text(dialog,'',24,120,M.text,C.text,Theme.Fonts.heading)
    local viewport=Panel(dialog,24,160,976,600,C.canvas)
    local empty=Text(viewport,'',0,0,M.text,C.muted)
    L(empty):AtCenterIn(viewport)
    Text(dialog,T('hotbuild.overview.hint'),24,778,M.secondaryText,C.muted)
    local visible=10
    local tabs,pool={},{}
    local active='free'
    local Render,scrollbar
    for i,mode in ipairs({'free','assigned'}) do
        local key=mode
        local x=24+(i-1)*248
        local button,label=Button(dialog,'',x,64,236,function() active=key; Render() end)
        local mark=Panel(button,0,32,236,4,C.accentText); mark:DisableHitTest()
        tabs[key]={label=label,mark=mark,top=1,rows={}}
    end
    for col,faction in ipairs(ctx.factions) do
        local x=224+(col-1)*196
        local label=Text(dialog,faction,x,120,M.buttonText,ctx.styles[faction].label,Theme.Fonts.heading)
        local left=x+math.floor((188-32-label:GetStringAdvance(faction)/ctx.scale)/2)
        L(label):AtLeftTopIn(dialog,left+32,120)
        local icon=ctx.Bitmap(dialog); icon:DisableHitTest()
        local texture=Theme.FactionIcon(faction,24*ctx.scale)
        icon:SetTexture(texture)
        L(icon):AtLeftTopIn(dialog,left,118):Width(24):Height(24)
    end

    function viewport:GetScrollValues()
        local tab=tabs[active]
        return 1,math.max(visible,table.getn(tab.rows)),tab.top,tab.top+visible-1
    end
    function viewport:IsScrollable() return table.getn(tabs[active].rows)>visible end
    function viewport:ScrollSetTop(axis,value)
        local tab=tabs[active]
        tab.top=math.max(1,math.min(math.floor(value),table.getn(tab.rows)-visible+1))
        Render()
    end
    function viewport:ScrollLines(axis,delta) self:ScrollSetTop(axis,tabs[active].top+delta) end
    function viewport:ScrollPages(axis,delta) self:ScrollLines(axis,delta*visible) end
    local function Wheel(self,e)
        if e.Type=='WheelRotation' then viewport:ScrollLines(nil,e.WheelRotation>0 and -1 or 1) end
        return true
    end
    viewport.HandleEvent=Wheel
    scrollbar=ctx.Controls.Scrollbar(viewport,L,4)
    local function Cell(x,y,w,style)
        local control=Panel(viewport,x,y,w,54,style and style.filled or C.raised)
        local inset=style and 52 or 12
        local slot={control=control,width=w-inset-8,
            name=Text(control,'',inset,6,M.secondaryText,C.text,Theme.Fonts.heading),
            meta=Text(control,'',inset,28,M.label,style and style.label or C.accentText)}
        if style then
            Theme.Outline(control,L,w,54,style.border)
            slot.icon=ctx.Bitmap(control); slot.icon:DisableHitTest()
            L(slot.icon):AtLeftTopIn(control,6,7):Width(40):Height(40)
        end
        control.HandleEvent=Wheel
        Tooltip.AddAutoUpdatedControlTooltip(control,function() return slot.title end,function() return slot.body end)
        return slot
    end
    for i=1,visible do
        local y=(i-1)*60
        local row={header=Cell(0,y,188)}
        for col,faction in ipairs(ctx.factions) do
            row[col]=Cell(200+(col-1)*196,y,188,ctx.styles[faction])
        end
        pool[i]=row
    end
    local function Show(slot,title,meta,body)
        slot.title,slot.body=title,body
        slot.name:SetText(ctx.fit(slot.name,title,slot.width))
        slot.meta:SetText(ctx.fit(slot.meta,meta,slot.width))
        slot.control:Show()
    end
    Render=function()
        Tooltip.DestroyMouseoverDisplay()
        local tab=tabs[active]
        for key,other in pairs(tabs) do
            if key==active then other.mark:Show() else other.mark:Hide() end
        end
        heading:SetText(T(active=='assigned' and 'hotbuild.overview.preset' or
            units and 'hotbuild.overview.factory' or 'hotbuild.overview.tier'))
        if viewport:IsScrollable() then scrollbar:Show() else scrollbar:Hide() end
        if table.getn(tab.rows)==0 then
            empty:SetText(T(search:GetText()~='' and 'hotbuild.overview.empty' or
                active=='assigned' and 'hotbuild.overview.none' or 'hotbuild.overview.all_used'))
            empty:Show()
        else empty:Hide() end
        local previous
        for i,row in ipairs(pool) do
            local data=tab.rows[tab.top+i-1]
            local group=data and data.group
            if group and group~=previous then
                Show(row.header,group.title,group.detail,group.detail)
            else row.header.control:Hide() end
            previous=group
            for col=1,4 do
                local item=data and data[col]
                if item then
                    row[col].icon:SetTexture(ctx.UI.UIFile(item.icon,true))
                    Show(row[col],item.name,item.detail,item.id..' · '..group.title)
                else row[col].control:Hide() end
            end
        end
    end
    local function Filter(value)
        local query=ctx.fold(value)
        for key,tab in pairs(tabs) do
            local rows,count=Rows(groups[key],query)
            tab.top,tab.rows=1,rows
            tab.label:SetText(T('hotbuild.overview.'..key,count))
        end
        Render()
    end
    local changed=search.OnTextChanged
    search.OnTextChanged=function(self,value,previous)
        if changed then changed(self,value,previous) end
        self:ShowSearchHint(value=='')
        Filter(value)
    end
    Filter('')
    if ctx.lesson then
        ctx.lesson.showAssigned=function(assigned)
            active=assigned and 'assigned' or 'free'
            Render()
        end
    end
    Escape.PushEscapeHandler(Close)
    return Close
end
