function Install(reui, canUse)
    local generation = 0
    local attempted = false
    local commands = import('/lua/ui/game/commandmode.lua')
    reui.Core.Hook('/lua/ui/game/commandmode.lua', 'OnCommandIssued', function(original)
        return function(command)
            generation = generation + 1
            return original(command)
        end
    end)
    reui.Core.Hook('/lua/ui/game/gamemain.lua', 'StartupSequence', function(original)
        return function(avatars)
            local ticket = generation
            local eligible = not attempted and canUse()
            attempted = true
            original(avatars)
            if not eligible or ticket ~= generation or not canUse() or GameTick() > 50 then return end
            local commander = avatars and avatars[1]
            if not commander or commander:IsDead() or not commander:IsInCategory('COMMAND')
                or commander:GetArmy() ~= GetFocusArmy() then return end
            local selected = GetSelectedUnits() or {}
            if table.getn(selected) ~= 1 or selected[1] ~= commander then return end
            local mode = commands.GetCommandMode()
            if not mode or mode[1] then return end
            local orders, toggles, buildable = GetUnitCommandData(selected)
            if not buildable then return end
            local possible = EntityCategoryGetUnitList(buildable * categories.STRUCTURE
                * categories.FACTORY * categories.LAND * categories.TECH1)
            if not possible or table.getn(possible) ~= 1 then return end
            commands.StartCommandMode('build', {name=possible[1]})
        end
    end)
    return function() generation = generation + 1 end
end
