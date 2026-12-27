local legacyUid = '68badd4a-fca0-41e6-bfcb-51cb09334bed'

function RegisterOptions(options)
    local active = rawget(_G, '__active_mods')
    if type(active) == 'table' then
        for _, mod in pairs(active) do
            if type(mod) == 'table' and mod.uid == legacyUid then return end
        end
    end
    -- Keep the experimental profile paths even when its files are absent.
    local mods = options.Mods
    if not rawget(mods, 'ClaretRally') then
        mods.ClaretRally = {
            enabled = options.OptionValue(false),
            opacity = options.OptionValue(70),
            width = options.OptionValue(2),
            flow = options.OptionValue(true),
            style = options.OptionValue(1),
        }
    end
    return mods.ClaretRally
end

function Read(opts,minimap)
    local opacity=opts.opacity:Get()
    if opacity~=45 and opacity~=70 and opacity~=100 then opacity=70 end
    local width=opts.width:Get()
    if width~=1 and width~=2 and width~=3 then width=2 end
    local style=opts.style and opts.style:Get()
    if style~=2 then style=1 end
    return {opacity=opacity/100,width=width,flow=opts.flow:Get()==true,style=style,
        minimap=not minimap or minimap:Get()==true}
end
