-- checks: engineer built damaged selected hp_label
-- frames: engineer
-- evidence: engineer selected damaged hp_label
-- Run on the damaged-engineer recipe. Read the actual unit and stock HUD, not Sim's HP.
function Run(qa)
    import('/lua/ui/dialogs/eschandler.lua').HandleEsc(false)
    local id = qa.ids and qa.ids.engineer
    local deadline = GetSystemTimeSeconds() + 12
    local unit, previous
    -- StartupSequence uses wall-time waits before selecting the ACU. A fixed
    -- sim time of 5.2s can still race it, even after the HUD becomes visible.
    repeat
        WaitFrames(2)
        unit = id and GetUnitById(id)
        previous = GetSelectedUnits() or {}
    until (unit and ((previous[1] and previous[1]:GetUnitId() == 'uel0001')
        or GetGameTimeSeconds() >= 9)) or GetSystemTimeSeconds() >= deadline
    if not qa.check('engineer', unit and unit:GetEntityId() == id and unit:GetArmy() == GetFocusArmy()
        and unit:GetUnitId() == 'uel0105') then return end
    qa.check('built', unit:GetFractionComplete() == 1)
    qa.check('damaged', unit:GetMaxHealth() == 150 and unit:GetHealth() == 75)
    SelectUnits({unit})
    UIZoomTo({unit}, 1)
    WaitSeconds(1.2)
    -- The stock frame chooses rollover before selected-unit fallback. Observe
    -- the most recent actual writer; equal HP on another unit is not evidence.
    local module = import('/lua/ui/game/unitview.lua')
    local update, observed = module.UpdateWindow, false
    local function observe(info)
        update(info)
        observed = info.entityId == id and info.userUnit == unit
    end
    module.UpdateWindow = observe
    WaitFrames(2)
    if module.UpdateWindow == observe then
        module.UpdateWindow = update
    else
        observed = false -- do not overwrite a newer observer
    end
    local selected = GetSelectedUnits() or {}
    qa.check('selected', table.getn(selected) == 1 and selected[1] == unit)
    local view = module.controls
    LOG('FAF QA engineer id=' .. id .. ' hp=' .. unit:GetHealth() .. ' label=' .. view.health:GetText())
    qa.check('hp_label', observed and view.bg:GetAlpha() > 0 and not view.healthBar:IsHidden()
        and string.find(view.health:GetText(), '^75 / 150%s*$'))
    qa.capture('engineer', qa.rect('engineer_panel', view.bg))
    SelectUnits(previous)
end
