local root = '/mods/ClaretHardcore/textures/'
local chances = 1000000
local frameCount = 14
local frameTime = 0.05
local animationDuration = 0.81
local soundDuration = 1.624

local function FramePath(frame)
    return string.format('%sfoxy-frames/frame-%02d.png', root, frame)
end

-- FAF's UI exposes simulation seconds, not the sim-only GetGameTick.
local function CurrentTick()
    return math.floor(GetGameTimeSeconds() * 10 + 0.5)
end

local function WinningRoll()
    -- Older Lua runtimes cannot draw a uniform integer across a million
    -- outcomes in one call. Comparing two draws gives a fair bit after rejecting ties.
    local roll
    repeat
        roll = 0
        for i = 1, 20 do
            local left, right
            repeat
                left, right = math.random(), math.random()
            until left ~= right
            roll = 2 * roll
            if left < right then roll = roll + 1 end
        end
    until roll < chances
    return roll == 0
end

function Create(scope, parent, canPlay, game)
    local lastTick
    local overlay
    local function hide()
        if overlay and not IsDestroyed(overlay) then overlay:Destroy() end
        overlay = nil
    end
    local function show()
        if scope.closed or IsDestroyed(parent) or not canPlay() or overlay then return false end
        local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
        local custom = root .. 'foxy.dds'
        local animated = DiskGetFileInfo(FramePath(1)) and DiskGetFileInfo(FramePath(frameCount))
        local texture = animated and FramePath(1) or DiskGetFileInfo(custom) and custom or root .. 'fox.dds'
        overlay = Bitmap(parent, texture)
        overlay:DisableHitTest()
        overlay.Depth:Set(function() return parent.Depth() + 10000 end)
        ReUI.UI.FloorLayoutFor(overlay):Fill(parent)
        local originalSound = DiskGetFileInfo('/sounds/ClaretHardcoreFoxy.xsb')
            and DiskGetFileInfo('/sounds/ClaretHardcoreFoxy.xwb')
        local sound = originalSound and Sound { Bank = 'ClaretHardcoreFoxy', Cue = 'Xscream2' }
            or Sound { Bank = 'Interface', Cue = 'UEF_Select_Radar' }
        PlaySound(sound)

        local elapsed, frame = 0, 1
        local length = animated and animationDuration or originalSound and soundDuration or 0.7
        overlay.OnFrame = function(self, delta)
            elapsed = elapsed + delta
            if elapsed >= length then
                hide()
                return
            end
            if animated then
                local nextFrame = math.min(frameCount, 1 + math.floor(elapsed / frameTime + 0.0001))
                if nextFrame ~= frame then
                    frame = nextFrame
                    self:SetTexture(FramePath(frame))
                end
            end
        end
        overlay:SetNeedsFrameUpdate(true)
        return true
    end
    local function onBeat()
        if scope.closed or not canPlay() then return end
        local tick = CurrentTick()
        local previousTick = lastTick
        lastTick = tick
        -- Beats can repeat at the same tick or cover several ticks at once.
        for i = previousTick + 1, tick do
            if WinningRoll() then show() end
        end
    end
    local function setEnabled(enabled)
        if not enabled then
            if lastTick ~= nil then
                game.RemoveBeatFunction(onBeat)
                lastTick = nil
            end
            hide()
            return
        end
        if lastTick ~= nil or scope.closed or not canPlay() then return end
        lastTick = CurrentTick()
        game.AddBeatFunction(onBeat)
    end
    scope:Defer(function() setEnabled(false) end)
    return setEnabled
end
