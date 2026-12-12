local env = setmetatable({}, {__index = _G})
local chunk = assert(loadfile('../mods/ClaretQoL/modules/SelectionModifiers.lua', 't', env),
    'modifier module loads')
chunk()

local choices = {
    {'none', false, false, false},
    {'shift', true, false, false},
    {'shift_ctrl', true, true, false},
    {'shift_alt', true, false, true},
    {'shift_ctrl_alt', true, true, true},
}
for _, choice in ipairs(choices) do
    assert(env.Normalize(choice[1]) == choice[1], 'canonical ID preserved: ' .. choice[1])
end
for _, old in ipairs({'ctrl', 'alt', 'ctrl_alt'}) do
    assert(not env.Normalize(old), 'old non-Shift choice is not offered')
    assert(env.Resolve(old, 'shift_ctrl', true, true, false) == 'factory',
        'old choice does not disable a valid counterpart')
    assert(env.Resolve('shift_alt', old, true, false, true) == 'engineer',
        'valid engineer choice survives a legacy factory choice')
end
for _, invalid in ipairs({'', 'SHIFT', 'control', 'ctrl_shift', ' shift', 'none '}) do
    assert(env.Normalize(invalid) == nil, 'invalid ID rejected: ' .. invalid)
    assert(env.Resolve(invalid, 'shift', true, false, false) == nil, 'invalid engineer disables both')
    assert(env.Resolve('shift', invalid, true, false, false) == nil, 'invalid factory disables both')
end
assert(env.Normalize(nil) == nil and env.Normalize(false) == nil and env.Normalize({}) == nil,
    'non-string IDs rejected')
assert(env.Resolve(nil, 'shift', true, false, false) == nil, 'missing ID disables both')

-- Exhaust every pair of configured IDs and every physical modifier mask.
for _, engineer in ipairs(choices) do
    for _, factory in ipairs(choices) do
        for _, physical in ipairs(choices) do
            local expected = nil
            if engineer[1] ~= factory[1] and physical[1] ~= 'none' then
                if physical[1] == engineer[1] then expected = 'engineer' end
                if physical[1] == factory[1] then expected = 'factory' end
            end
            local actual = env.Resolve(engineer[1], factory[1], physical[2], physical[3], physical[4])
            assert(actual == expected, 'exact match: engineer=' .. engineer[1] ..
                ' factory=' .. factory[1] .. ' physical=' .. physical[1])
        end
    end
end
assert(env.Resolve('shift', 'none', true, true, false) == nil, 'extra ctrl prevents shift match')
assert(env.Resolve('none', 'none', false, false, false) == nil, 'none does not match bare click')
assert(env.Resolve('shift', 'none', true, nil, false) == nil, 'unknown physical state fails closed')
assert(not env.Resolve('alt', 'ctrl', false, false, true), 'legacy Alt alone cannot activate')
assert(not env.ResolveDomain('none', 'alt', 'ctrl_alt', false, true, true), 'domains require Shift too')
print('PASS: modifier IDs, exhaustive exact masks, conflicts and disabled choices')
