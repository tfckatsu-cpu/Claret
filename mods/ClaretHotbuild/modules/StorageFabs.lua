local MAX_MEX_MOUSE_DISTANCE = 3
local selecting = false

-- FAF's ignore flag also prevents selection changes from ending command mode.
-- Do not cache/restart the mode: that resets the state of queued Shift orders.
local function WithTemporarySelection(selection, callback)
    if selecting then error('nested temporary selection') end
    local gameMain = import('/lua/ui/game/gamemain.lua')
    selecting = true
    local ignored, ignoreError = pcall(gameMain.SetIgnoreSelection, true)
    if not ignored or ignoreError == false then
        pcall(gameMain.SetIgnoreSelection, false)
        selecting = false
        error(ignored and 'selection suppression rejected' or ignoreError)
    end
    local ok, result = pcall(callback)
    local restored, restoreError = pcall(SelectUnits, selection)
    local resumed, resumeError = pcall(gameMain.SetIgnoreSelection, false)
    selecting = false
    if not ok then error(result) end
    if not restored then error(restoreError) end
    if not resumed or resumeError == false then
        error(resumed and 'selection suppression restore rejected' or resumeError)
    end
    return result
end

local function GetAxis(position, index, axis)
    return position[index] or position[axis]
end

local function IsNearMouse(unit, mousePosition)
    local position = unit:GetPosition()
    return VDist2(
        GetAxis(position, 1, 'x'),
        GetAxis(position, 3, 'z'),
        GetAxis(mousePosition, 1, 'x'),
        GetAxis(mousePosition, 3, 'z')
    ) <= MAX_MEX_MOUSE_DISTANCE
end

local function GetNearestIdleMexs()
    local mousePosition = GetMouseWorldPos()
    if not mousePosition then
        return {}
    end

    ConExecute('UI_SelectByCategory +nearest +idle +inview MASSEXTRACTION')
    local selectedMexs = GetSelectedUnits() or {}
    local nearbyMexs = {}
    for _, mex in ipairs(selectedMexs) do
        if IsNearMouse(mex, mousePosition) then
            table.insert(nearbyMexs, mex)
        end
    end
    return nearbyMexs
end

local function PrepareBuild(fabs)
    local selection = GetSelectedUnits()
    if not selection then
        return nil
    end

    local engineers
    if fabs then
        engineers = EntityCategoryFilterDown(categories.ENGINEER - (categories.COMMAND + categories.TECH1), selection)
    else
        engineers = EntityCategoryFilterDown(categories.ENGINEER - categories.COMMAND, selection)
    end
    if not engineers or table.getn(engineers) == 0 then
        return nil
    end

    -- Searching is not a user selection. Keep the whole original roster and
    -- command mode even when no eligible mex is found.
    local mexs = WithTemporarySelection(selection, GetNearestIdleMexs)
    if table.getn(mexs) == 0 then
        return nil
    end

    return { fabs=fabs, engineers=engineers, mexs=mexs }
end

local function IssueBuild(build)
    ForkThread(function()
        for _, mex in ipairs(build.mexs) do
            local originalSelection = GetSelectedUnits() or {}
            WithTemporarySelection(originalSelection, function()
                SelectUnits(build.engineers)
                if build.fabs then
                    SimCallback({ Func = 'RingWithFabricators', Args = { target = mex:GetEntityId(), allFabricators = true } }, true)
                else
                    SimCallback({ Func = 'RingWithStorages', Args = { target = mex:GetEntityId() } }, true)
                end
            end)
            WaitSeconds(0.1)
        end
    end)
end

local function BuildNearest(fabs)
    local build = PrepareBuild(fabs)
    if not build then
        return false
    end
    IssueBuild(build)
    return true
end

function buildStorageNearest()
    return BuildNearest(false)
end

function buildFabsNearest()
    return BuildNearest(true)
end
