-- Verify the actual UI declaration and its approved version boundary.
-- This is a source contract, not an execution of the ReUI loader in FAF.
local declared, calls
calls = 0
local env = {
    LOG = function() end,
    ReUI = { Require = function(spec)
        calls = calls + 1
        for _, requirement in ipairs(spec) do
            if string.find(requirement, 'ClaretCore', 1, true) then
                assert(not declared, 'exactly one Core version requirement')
                declared = requirement
            end
        end
    end },
}
assert(loadfile('../mods/ClaretUI/Main.lua', 't', env))()
assert(calls == 1 and declared == 'ClaretCore >= 0.10.45',
    'UI requires Core 0.10.45, the first checked Vault build with marker APIs and corrected lifecycle cleanup')

-- An independent boundary oracle using numeric major/minor/revision order.
-- ReUI's numeric >= comparison is documented in Context/reui-notes.md.
local function Tuple(version)
    local major, minor, revision = string.match(version, '^(%d+)%.(%d+)%.(%d+)$')
    assert(revision, 'version must have three numeric components')
    return {tonumber(major), tonumber(minor), tonumber(revision)}
end
local minimum = Tuple(assert(string.match(declared, '(%d+%.%d+%.%d+)$')))
local function Admitted(version)
    local parts = Tuple(version)
    for i = 1, 3 do
        if parts[i] ~= minimum[i] then return parts[i] > minimum[i] end
    end
    return true
end
for version, accepted in pairs({
    ['0.10.42'] = false, ['0.10.43'] = false, ['0.10.44'] = false,
    ['0.10.45'] = true, ['0.10.46'] = true,
}) do
    assert(Admitted(version) == accepted, 'unexpected admission at Core ' .. version)
end
print('PASS: UI declares the Core 0.10.45 minimum; older versions are below the numeric boundary')
