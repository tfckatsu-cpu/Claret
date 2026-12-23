-- Local-only diagnostic. Do not copy to a release mirror.
local used = false
local key = 'ClaretBuilderRuntimeCheck'

function Arm()
    if used then return end
    used = true
    local game = import('/lua/ui/game/gamemain.lua')
    local policy = rawget(ReUI.ClaretQoL, 'BuilderSelectionV1')
    local options = ReUI.Options.Mods.ClaretQoL
    LOG('[Claret][builder-check] provider=' .. type(policy)
        .. ' enabled=' .. tostring(options.builderEnabled:Get())
        .. ' engineer=' .. tostring(options.builderEngineerModifier:Get())
        .. ' factory=' .. tostring(options.builderFactoryModifier:Get()))
    if not policy or not options.builderEnabled:Get() then return end
    local active = true
    local function Close(message)
        if not active then return end
        active = false
        game.ObserveSelection:AddObserver(nil, key)
        LOG('[Claret][builder-check] ' .. message)
    end
    local function Size(value)
        return type(value) == 'table' and tostring(table.getn(value)) or type(value)
    end
    game.ObserveSelection:AddObserver(function(info)
        if not active or not info.added or table.getn(info.added) < 2 then return end
        local ok, message = pcall(function()
            local context = policy.Capture()
            local output = context and policy.Apply(info.newSelection, info.oldSelection, info.added, context)
            return 'keys=' .. tostring(IsKeyDown(16)) .. '/' .. tostring(IsKeyDown(17))
                .. '/' .. tostring(IsKeyDown(18)) .. ' mode=' .. tostring(context and context.mode)
                .. ' old=' .. Size(info.oldSelection) .. ' new=' .. Size(info.newSelection)
                .. ' added=' .. Size(info.added) .. ' filtered=' .. Size(output)
                .. ' hidden=' .. tostring(game.gameUIHidden)
                .. ' capture=' .. tostring(not not GetInputCapture())
                .. ' keyCapture=' .. tostring(ReUI.ClaretCore.IsKeyCaptureActive())
                .. ' command=' .. tostring(import('/lua/ui/game/commandmode.lua').GetCommandMode()[1])
        end)
        Close(ok and message or ('error=' .. tostring(message)))
    end, key)
    ForkThread(function()
        WaitSeconds(30)
        Close('timeout without a multi-unit addition')
    end)
end
