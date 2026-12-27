-- The route owns the camera pose. Only Cinema's visual controls are driven here.
function Create(tracks)
    local director = import('/mods/ClaretCinema/modules/Runtime.lua').GetDirector()
    local specs = import('/mods/ClaretCinema/modules/Director.lua').Visual
    local controls = {}
    for _, spec in ipairs(specs) do
        if tracks[spec.id] then
            controls[spec.id] = {spec = spec, index = 0}
        end
    end

    local function Apply(control, value)
        if control.value == value then return end
        local spec = control.spec
        -- SetVisual skips a value already cached by the drawer. On first use
        -- the cache may still contain the default, independent of the renderer.
        local cached = control.value == nil and director.GetVisual(spec.id) == value
        assert(director.SetVisual(spec, value), 'Rejected Cinema setting ' .. spec.id)
        if cached then ConExecute(spec.command .. ' ' .. value) end
        control.value = value
    end

    return function(t)
        for id, keys in pairs(tracks) do
            local control = controls[id]
            assert(control, 'Missing Cinema setting ' .. id)
            local i = control.index
            while keys[i + 1] and t >= keys[i + 1][1] do
                i = i + 1
                local key = keys[i]
                Apply(control, key[2])
                LOG('FAF-CINE visual ' .. id .. ' ' .. key[1] .. ' ' .. key[2])
            end
            control.index = i
            local a, b = keys[i], keys[i + 1]
            -- Reallocating a shadow map on every frame can stall the renderer.
            if b and id ~= 'shadowSize' and a[2] ~= b[2] then
                local u = (t - a[1]) / (b[1] - a[1])
                local value = a[2] + (b[2] - a[2]) * u * u * (3 - 2 * u)
                if id == 'shadowLod' then value = math.floor(value + 0.5) end
                Apply(control, value)
            end
        end
    end
end
