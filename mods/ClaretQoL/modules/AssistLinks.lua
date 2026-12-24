local Game = import('/lua/ui/game/gamemain.lua')
local Theme = import('/mods/ClaretCore/modules/Theme.lua')
local Layout = import('/lua/maui/layouthelpers.lua')
local StructureLinks = import('/mods/ClaretQoL/modules/AssistStructureLinks.lua')
local Display = import('/mods/ClaretQoL/modules/AssistDisplay.lua')
local SHAPE_ID = 'ClaretQoL.AssistLinks'
local LINE_LIMIT = 32
local lineTint = string.sub(Theme.Colors.text, 3)
local LINE_COLOR = '66' .. lineTint
local HOVER_COLOR = 'b3' .. lineTint

function IsHoveredView(view)
    return view and not IsDestroyed(view) and not view:IsHidden() and view.CursorOverWorld and not Game.gameUIHidden
end

local function GetHoveredGroup(owner)
    local info = GetRolloverInfo()
    local unit = info and info.userUnit
    if not unit or unit:IsDead() or unit:GetArmy() ~= owner.army then return end
    local id = unit:GetEntityId()
    local direct=owner.groups[id]
    if direct and direct.target==unit then return direct,unit end
    local group=owner.groups[owner.parents[id]]
    -- Parents and silver are published with the same sampled group. Reject
    -- a recycled handle or a helper whose guard changed since that sample.
    if not group or not owner.silver or owner.silver[id]~=unit
        or group.target:IsDead() or group.target:GetArmy()~=owner.army then return end
    local ok,target=pcall(unit.GetGuardedEntity,unit)
    if ok and target==group.target then return group,unit end
end

local function Owned(unit, army)
    return not unit:IsDead() and unit:GetArmy() == army
end

local function DrawGroup(shape, group, army, hovered, thickness, remaining)
    if not Owned(group.target, army) then return remaining end
    local target = group.target:GetInterpolatedPosition()
    if not target then return remaining end
    local structures = group.structures
    -- Keep normal order until the last available line. Reserve that slot for
    -- the hovered live helper only when the earlier prefix did not include it.
    local reserved=hovered and hovered~=group.target and Owned(hovered,army) and hovered:GetInterpolatedPosition()
    for _, helper in ipairs(group.helpers) do
        local candidate,position=helper,nil
        if helper==hovered then
            position,reserved=reserved,nil
        elseif remaining==1 and reserved then
            candidate,position,reserved=hovered,reserved,nil
        else
            position=Owned(helper,army) and helper:GetInterpolatedPosition()
        end
        if position then
            if structures and structures[candidate] then
                local focused = group == shape.structureFocus
                StructureLinks.Queue(shape.structures, group, structures[candidate], target, position, focused,
                    focused and (shape.focusedUnit == candidate or shape.focusedUnit == group.target))
            else
                UI_DrawLine(target, position, candidate == hovered and shape.hoverColor or shape.lineColor, thickness)
            end
            remaining = remaining - 1
            if remaining == 0 then break end
        end
    end
    return remaining
end

local function Render(shape)
    local owner, view = shape.owner, shape.view
    if not owner or not owner.enabled or not owner.showLinks or IsDestroyed(view)
        or view:IsHidden() or Game.gameUIHidden or GetFocusArmy() ~= owner.army then return end
    local opacity = shape.display.opacity
    if opacity == 0 then return end
    local hoverGroup, hovered
    if view.CursorOverWorld then hoverGroup, hovered = GetHoveredGroup(owner) end
    local group = owner.hoverLinks and hoverGroup
    if not group and not owner.alwaysLinks then return end
    -- In FAF's world-line renderer zero is a hairline, not zero opacity.
    local thickness = math.max(0, math.min(0.25, 0.25 * (Layout.GetPixelScaleFactor() - 1)))
    local remaining = LINE_LIMIT
    shape.lineColor, shape.hoverColor = Display.Color(LINE_COLOR, opacity), Display.Color(HOVER_COLOR, opacity)
    if hoverGroup and hoverGroup.structures and next(hoverGroup.structures)
        and (hovered == hoverGroup.target or hoverGroup.structures[hovered]) then
        shape.structureFocus, shape.focusedUnit = hoverGroup, hovered
    end
    if group then remaining = DrawGroup(shape, group, owner.army, hovered, thickness, remaining) end
    -- Both modes share one per-view budget. Draw the hovered group only once.
    if owner.alwaysLinks then
        for _, other in pairs(owner.groups) do
            if remaining == 0 then break end
            if other ~= group then remaining = DrawGroup(shape, other, owner.army, nil, thickness, remaining) end
        end
    end
    StructureLinks.Render(shape.structures, shape.structureFocus ~= nil, thickness, opacity, owner.economy)
    shape.structureFocus, shape.focusedUnit = nil, nil
end

local function Destroy(shape)
    local view = shape.view
    shape.owner, shape.view = nil, nil
    if view and not IsDestroyed(view) then view:RemoveShape(SHAPE_ID) end
end

function Attach(owner, view, display)
    local shape = {owner=owner, view=view, display=display, Render=Render, OnRender=Render, Destroy=Destroy,
        structures={count=0, lines={}}}
    view:AddShape(shape, SHAPE_ID)
    return shape
end

function Select(owner)
    if not owner.enabled or not owner.hoverLinks or GetFocusArmy() ~= owner.army then return false end
    local group, hovered = GetHoveredGroup(owner)
    if not group or not Owned(group.target, owner.army) then return false end
    local selection = {group.target}
    local includesHovered = hovered == group.target
    for _, helper in ipairs(group.helpers) do
        if Owned(helper, owner.army) and helper:GetGuardedEntity() == group.target then
            selection[table.getn(selection) + 1] = helper
            if helper == hovered then includesHovered = true end
        end
    end
    if not includesHovered or not selection[2] then return false end
    SelectUnits(selection)
    return true
end
