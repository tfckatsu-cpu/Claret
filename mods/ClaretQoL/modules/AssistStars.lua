local Group = import('/lua/maui/group.lua').Group
local Layout = import('/lua/maui/layouthelpers.lua')
local Game = import('/lua/ui/game/gamemain.lua')
local World = import('/lua/ui/game/worldview.lua')
local Links = import('/mods/ClaretQoL/modules/AssistLinks.lua')
local Display = import('/mods/ClaretQoL/modules/AssistDisplay.lua')
local StructureLinks = import('/mods/ClaretQoL/modules/AssistStructureLinks.lua')
local Scale = import('/mods/ClaretQoL/modules/AssistStarScale.lua')
local Markers = import('/mods/ClaretQoL/modules/AssistMarkers.lua')
local SYNC_KEY = 'ClaretQoL.AssistStars'
local SAMPLE_INTERVAL = 0.2
local ECONOMY_SAMPLE_INTERVAL = 0.3
local SAMPLE_BUDGET = 128
local cybranBuildBots = {ura0001=true, ura0001o=true, ura0002o=true, ura0003o=true}
local empty = {}
local selectHovered

function SelectHoveredGroup()
    if selectHovered then return selectHovered() end
    return false
end

local function Track(owner, id)
    if not id or owner.known[id] then return end
    owner.count = owner.count + 1
    owner.ids[owner.count], owner.known[id] = id, owner.count
end

local function TrackSync(owner, data)
    for id, record in pairs(data) do
        if type(record) == 'table' and (not record.army or record.army == owner.army) then
            Track(owner, tonumber(id))
        end
    end
end

local function Forget(owner, id)
    local index = owner.known[id]
    if not index then return end
    local last = owner.ids[owner.count]
    owner.ids[index], owner.known[last] = last, index
    owner.ids[owner.count], owner.known[id] = nil, nil
    owner.count = owner.count - 1
    -- If Sync removes an already visited slot, finish this sweep and
    -- catch the swapped entry in the next one rather than rescan the prefix.
    owner.gold[id], owner.silver[id], owner.nextGold[id], owner.nextSilver[id] = nil, nil, nil, nil
end

local function ClearView(state)
    if state.lines then state.lines:Destroy(); state.lines = nil end
    if state.layer and not IsDestroyed(state.layer) then state.layer:Destroy() end
    state.view, state.layer = nil, nil
    state.camera, state.opacity, state.projections = nil, nil, nil
    state.gold, state.silver, state.pool = {}, {}, {}
    state.goldCursor, state.silverCursor = 1, 1
end

local function Owned(unit, army)
    return unit and not unit:IsDead() and unit:GetArmy() == army
end

local function CanShowAssist(unit)
    local bp = unit:GetBlueprint()
    if cybranBuildBots[bp.BlueprintId] then return false end
    local hash = bp.CategoriesHash or empty
    return not hash.STRUCTURE or hash.FACTORY or hash.EXTERNALFACTORY or hash.SHIELD
        or hash.TACTICALMISSILEPLATFORM or (hash.SILO and hash.ANTIMISSILE) or hash.NUKE
end

local function TrackSelection(owner, selection)
    for _, unit in ipairs(selection or empty) do
        if Owned(unit, owner.army) then Track(owner, unit:GetEntityId()) end
    end
end

local function Reset(owner, army, keepViews)
    if not keepViews then
        ClearView(owner.left)
        ClearView(owner.right)
        owner.drawing = false
        if not IsDestroyed(owner.driver) then owner.driver:SetNeedsFrameUpdate(false) end
    end
    owner.army, owner.nextSample, owner.cursor, owner.count = army, 0, 1, 0
    owner.ids, owner.known = {}, {}
    owner.gold, owner.silver, owner.nextGold, owner.nextSilver = {}, {}, {}, {}
    owner.goldIds, owner.silverIds, owner.nextGoldIds, owner.nextSilverIds = {}, {}, {}, {}
    owner.groups, owner.parents, owner.nextGroups, owner.nextParents = {}, {}, {}, {}
    if owner.enabled and army > 0 then
        TrackSync(owner, UnitData or empty)
        TrackSelection(owner, GetSelectedUnits())
    end
end

local function UpdateDrawing(owner)
    local wanted = owner.enabled and ((owner.showGold and next(owner.gold) ~= nil)
        or (owner.showSilver and next(owner.silver) ~= nil)
        or (owner.showLinks and next(owner.groups) ~= nil))
    local visible = wanted or next(owner.left.gold) or next(owner.left.silver)
        or next(owner.right.gold) or next(owner.right.silver)
    if not visible and owner.left.layer then ClearView(owner.left) end
    if not visible and owner.right.layer then ClearView(owner.right) end
    visible = not not visible
    if owner.drawing ~= visible then
        owner.drawing = visible
        owner.driver:SetNeedsFrameUpdate(visible)
    end
end

local function Sample(owner)
    if not owner.enabled then return end
    local army = GetFocusArmy()
    if army ~= owner.army then Reset(owner, army) end
    if army <= 0 then return end
    local now = GetSystemTimeSeconds()
    if now < owner.nextSample then return end
    owner.nextSample = now + (owner.economy and ECONOMY_SAMPLE_INTERVAL or SAMPLE_INTERVAL)
    local ids, cursor = owner.ids, owner.cursor
    for _ = 1, SAMPLE_BUDGET do
        local id = ids[cursor]
        if not id then break end
        local unit = GetUnitById(id)
        if unit and not Owned(unit, army) then
            Forget(owner, id)
        else
            cursor = cursor + 1
            local target = unit and unit:GetGuardedEntity()
            local kind = type(target)
            if (kind == 'userdata' or kind == 'table') and target ~= unit and not target:IsDead()
                and CanShowAssist(unit) and CanShowAssist(target) then
                -- Dense lists let each view resume its scan without keeping
                -- a key into a hash table that sync may have modified.
                table.insert(owner.nextSilverIds, id)
                owner.nextSilver[id] = unit
                local targetId = target:GetEntityId()
                if target:GetArmy() == army then
                    if not owner.nextGold[targetId] then table.insert(owner.nextGoldIds, targetId) end
                    owner.nextGold[targetId] = target
                    if owner.showLinks then
                        local group = owner.nextGroups[targetId]
                        if not group then
                            group = {target=target, helpers={}}
                            if EntityCategoryContains(categories.STRUCTURE, target) then
                                group.footprint, group.structures = StructureLinks.Footprint(target), {}
                            end
                            owner.nextGroups[targetId] = group
                        end
                        table.insert(group.helpers, unit)
                        if group.structures and EntityCategoryContains(categories.STRUCTURE, unit) then
                            group.structures[unit] = StructureLinks.Footprint(unit)
                        end
                        owner.nextParents[id] = targetId
                    end
                end
            end
        end
    end
    owner.cursor = cursor
    if cursor <= owner.count then return end
    owner.gold, owner.nextGold = owner.nextGold, owner.gold
    owner.silver, owner.nextSilver = owner.nextSilver, owner.silver
    owner.goldIds, owner.silverIds = owner.nextGoldIds, owner.nextSilverIds
    owner.nextGoldIds, owner.nextSilverIds = {}, {}
    owner.groups, owner.nextGroups = owner.nextGroups, owner.groups
    owner.parents, owner.nextParents = owner.nextParents, owner.parents
    for id in pairs(owner.nextGold) do owner.nextGold[id] = nil end
    for id in pairs(owner.nextSilver) do owner.nextSilver[id] = nil end
    for id in pairs(owner.nextGroups) do owner.nextGroups[id] = nil end
    for id in pairs(owner.nextParents) do owner.nextParents[id] = nil end
    owner.cursor = 1

    UpdateDrawing(owner)
end

local function DrawView(owner, state, view, markerScale, now, delta)
    if view and IsDestroyed(view) then view = nil end
    if state.layer and (state.view ~= view or IsDestroyed(state.layer)) then ClearView(state) end
    if not view or view:IsHidden() or Game.gameUIHidden or GetFocusArmy() ~= owner.army then
        if state.layer then ClearView(state) end
        return
    end
    if not state.layer then
        state.view = view
        state.layer = Group(view)
        Layout.FillParent(state.layer, view)
        state.layer:DisableHitTest()
        state.layer.Depth:Set(function() return view.Depth() + 2 end)
    end
    local hasStars = owner.showGold or owner.showSilver or next(state.gold) or next(state.silver)
    local scan = Display.UpdateView(state, view, owner.hideFar, owner.economy and hasStars, now, delta)
    if owner.enabled and owner.showLinks then
        if not state.lines then state.lines = Links.Attach(owner, view, state) end
    elseif state.lines then
        state.lines:Destroy()
        state.lines = nil
    end
    if state.opacity == 0 then
        Markers.Hide(state)
    elseif hasStars then
        Markers.Draw(owner, state, markerScale, delta, scan)
    end
end

function Start(scope, options, localization, isKeyCaptureActive, markerLayout)
    local root = GetFrame(0)
    if not root then return end
    local driver = scope:Own(Group(root))
    driver:DisableHitTest()
    driver:SetNeedsFrameUpdate(false)
    local parent = options.selectionSkipAssist
    local scale = options.selectionAssistStarScale
    local targets, helpers, links = options.selectionAssistTargets, options.selectionAssistHelpers, options.selectionAssistLinks
    local alwaysLinks = options.selectionAssistLinksAlways
    local economy, hideFar = options.selectionAssistEconomy, options.selectionAssistHideFar
    local owner = {
        driver=driver, enabled=false, scale=Scale.Read(scale:Get()), markerLayout=markerLayout,
        left={geometry={}, gold={}, silver={}}, right={geometry={}, gold={}, silver={}},
    }
    local function sync(data)
        if not owner.enabled or owner.army ~= GetFocusArmy() then return end
        if data.UnitData then TrackSync(owner, data.UnitData) end
        if data.ReleaseIds then
            for id in pairs(data.ReleaseIds) do Forget(owner, tonumber(id)) end
        end
        if data.ArmyTransfer then TrackSync(owner, UnitData or empty) end
    end
    local function beat() Sample(owner) end
    local function onSelection(data)
        if owner.enabled and owner.army > 0 and owner.army == GetFocusArmy() then
            TrackSelection(owner, data.added)
        end
    end
    local function setEnabled(enabled)
        if owner.enabled == enabled then return end
        owner.enabled = enabled
        if enabled then
            local prefs = import('/lua/user/prefs.lua').GetFromCurrentProfile('options') or empty
            local stratScale = prefs.strat_icon_scale
            owner.strategicHalf = (stratScale == 1.5 or stratScale == 2) and 10 * stratScale or 10
            local army = GetFocusArmy()
            Reset(owner, army, army == owner.army and owner.drawing)
            AddOnSyncCallback(sync, SYNC_KEY)
            Game.ObserveSelection:AddObserver(onSelection, SYNC_KEY)
            Game.AddBeatFunction(beat, true)
            Sample(owner)
        else
            Game.RemoveBeatFunction(beat)
            Game.ObserveSelection:AddObserver(nil, SYNC_KEY)
            RemoveOnSyncCallback(SYNC_KEY)
            -- Only admitted markers need unit handles during the final fade.
            Reset(owner, owner.army, true)
            UpdateDrawing(owner)
        end
    end
    driver.OnFrame = function(_, delta)
        if not owner.drawing then return end
        local markerScale = Scale.Display(owner.scale) / 100
        local now = owner.economy and GetSystemTimeSeconds()
        DrawView(owner, owner.left, World.viewLeft, markerScale, now, delta)
        DrawView(owner, owner.right, World.viewRight, markerScale, now, delta)
        UpdateDrawing(owner)
    end
    local function applyVisibility()
        local previouslyLinked = owner.showLinks
        owner.showGold, owner.showSilver = targets:Get() == true, helpers:Get() == true
        owner.hoverLinks, owner.alwaysLinks = links:Get() == true, alwaysLinks:Get() == true
        owner.showLinks = owner.hoverLinks or owner.alwaysLinks
        local wasEnabled = owner.enabled
        setEnabled(parent:Get() == true and (owner.showGold or owner.showSilver or owner.showLinks))
        if wasEnabled and owner.enabled and owner.showLinks ~= previouslyLinked then
            owner.groups, owner.parents, owner.nextGroups, owner.nextParents = {}, {}, {}, {}
            owner.nextGold, owner.nextSilver = {}, {}
            owner.nextGoldIds, owner.nextSilverIds = {}, {}
            -- Revisit the prefix for the first complete link snapshot. Leave the
            -- beat interval intact, even if the user toggles the setting quickly.
            owner.cursor = 1
        end
        if owner.enabled then UpdateDrawing(owner) end
    end
    scope:Bind(parent.OnChanged, applyVisibility)
    scope:Bind(targets.OnChanged, applyVisibility)
    scope:Bind(helpers.OnChanged, applyVisibility)
    scope:Bind(links.OnChanged, applyVisibility)
    scope:Bind(alwaysLinks.OnChanged, applyVisibility)
    local function applyDisplay()
        owner.economy, owner.hideFar = economy:Get() == true, hideFar:Get() == true
    end
    scope:Bind(economy.OnChanged, applyDisplay)
    scope:Bind(hideFar.OnChanged, applyDisplay)
    scope:Bind(scale.OnChanged, function() owner.scale = Scale.Read(scale:Get()) end)
    local function onKey()
        if not owner.enabled or not owner.hoverLinks or (isKeyCaptureActive and isKeyCaptureActive()) or GetInputCapture() then return false end
        if not Links.IsHoveredView(World.viewLeft) and not Links.IsHoveredView(World.viewRight) then return false end
        return Links.Select(owner)
    end
    selectHovered = onKey
    scope:Defer(function()
        if selectHovered == onKey then selectHovered = nil end
        setEnabled(false)
        Reset(owner, 0)
    end)
    if localization then
        local descriptions = import('/lua/keymap/keydescriptions.lua').keyDescriptions
        local token = {}
        local function refreshKeyName()
            descriptions.ClaretQoL_SelectAssistGroup = localization.Text('claretqol.selection_assist_group_key')
        end
        localization.Subscribe(token, refreshKeyName)
        scope:Defer(function() localization.Unsubscribe(token) end)
        refreshKeyName()
    end
    applyDisplay()
    applyVisibility()
end
