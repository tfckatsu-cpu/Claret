-- Temporary closed-test diagnostic. This module never issues orders or changes selection.
function Install(reui)
    local remaining = 0
    local sequence = 0
    reui.Core.Hook('/lua/ui/game/commandmode.lua', 'OnCommandIssued', function(original)
        return function(command)
            pcall(function()
                local kind = command and command.CommandType
                if kind == 'BuildMobile' or kind == 'Build' then
                    remaining = 4
                end
                if remaining > 0 and command then
                    remaining = remaining - 1
                    sequence = sequence + 1
                    local selected = GetSelectedUnits() or {}
                    local units = command.Units or {}
                    local target = command.Target or {}
                    local position = target.Position or {}
                    local function describe(list)
                        local result = {}
                        for _, unit in ipairs(list) do
                            if unit then
                                table.insert(result, tostring(unit:GetEntityId()) .. ':' .. tostring(unit:GetUnitId()))
                            end
                        end
                        return table.concat(result, ',')
                    end
                    LOG('[ClaretQoL][mixed-build-trace] seq=' .. tostring(sequence)
                        .. ' kind=' .. tostring(kind)
                        .. ' clear=' .. tostring(command.Clear)
                        .. ' blueprint=' .. tostring(command.Blueprint)
                        .. ' target=' .. tostring(target.Type)
                        .. ' entity=' .. tostring(target.EntityId)
                        .. ' pos=' .. tostring(position[1]) .. ',' .. tostring(position[2]) .. ',' .. tostring(position[3])
                        .. ' unitsMissing=' .. tostring(command.Units == nil)
                        .. ' units=[' .. describe(units) .. '] selected=[' .. describe(selected) .. ']')
                end
            end)
            return original(command)
        end
    end)
end
