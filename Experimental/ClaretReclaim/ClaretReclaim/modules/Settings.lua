-- Stable experiment keys. ReUI stores this mod's values separately from Core.
Schema = {
    {key='claret_exact_auto', text='auto', default='off', choices={
        {id='off', text='auto_off'}, {id='icons', text='auto_icons'}, {id='full', text='auto_full'},
    }},
    {key='claret_exact_markers', text='markers', default=256, min=32, max=1024, step=32, legacy=true},
    {key='claret_exact_min', text='minimum', default=0, min=0, max=500, step=10, legacy=true},
    {key='claret_exact_font', text='font', default=11, min=8, max=40, step=1, legacy=true},
    {key='claret_exact_marker_scale', text='marker_scale', default=100, min=50, max=250, step=10, unit='%'},
    {key='claret_exact_probe', text='probe', default=true, toggle=true, legacy=true},
    {key='claret_exact_command', text='command', default=true, toggle=true, legacy=true},
}

-- Native FAF hooks may load well before ReUI.Main. Do not import a provider
-- from its installed directory or assume an active entry means it started.
function Eligible()
    local mods = rawget(_G, '__active_mods')
    if type(mods) ~= 'table' then return false end
    local core, own = 0, 0
    for _, m in pairs(mods) do
        if type(m) ~= 'table' then return false end
        local name, uid = rawget(m,'name'), rawget(m,'uid')
        if type(name) ~= 'string' or type(uid) ~= 'string' then return false end
        if name == 'ReUI.Reclaim' or string.find(uid, '^reui%-reclaim%-') then return false end
        if name == 'Claret Core' or string.find(uid, '^claret%-core%-') then
            if name ~= 'Claret Core' or uid ~= 'claret-core-067' then return false end
            core = core + 1
        end
        if uid == '90ab7e28-0295-46e7-9fec-79582b6c1acc' then own = own + 1 end
    end
    return core == 1 and own == 1
end

function Value(spec, value)
    if spec.choices then
        for _,choice in ipairs(spec.choices) do if value==choice.id then return value end end
        return spec.default
    end
    if spec.toggle then
        if value == true or value == 1 then return true end
        if value == false or value == 0 then return false end
        return spec.default
    end
    if type(value) ~= 'number' or value-value ~= 0 then return spec.default end
    return math.max(spec.min, math.min(spec.max, math.floor(value)))
end

Strings = {
    en={title='Reclaim', auto='Auto display', auto_off='Off', auto_icons='Icons', auto_full='Full', markers='Maximum dots per view', minimum='Minimum mass for dots',
        font='Mass label size', marker_scale='Marker size', probe='Inspect wrecks under the pointer', command='Show for reclaim orders',
        failed='Could not save this setting.', inactive='The stock reclaim display is in use.', moving='Reclaim: moving view…',
        area='Area: %s M  |  dots %d/%d', area_edge='Area: %s M | ground %d | dots %d', partial='  |  partial since replay reset',
        unavailable='Reclaim: view unavailable', ground='Ground box: %d / %s M',
        noGround='Ground box: unavailable', painted='Pointer: %d dots', largest='Pointer: ground, largest'},
    ru={title='Реклейм', auto='Автопоказ', auto_off='Выкл.', auto_icons='Иконки', auto_full='Полный', markers='Максимум точек на вид', minimum='Минимум массы для точек',
        font='Размер цифр массы', marker_scale='Размер маркеров', probe='Обломки под курсором', command='Показ при команде реклейма',
        failed='Не удалось сохранить настройку.', inactive='Используется штатный показ реклейма.', moving='Реклейм: движение камеры…',
        area='В области: %s M  |  точек %d/%d', area_edge='В области: %s M | обломков %d | точек %d', partial='  |  только данные после сброса повтора',
        unavailable='Реклейм: область не определена', ground='Участок земли: %d / %s M',
        noGround='Участок земли: не определён', painted='Курсор: точек %d', largest='Курсор: на земле, по массе'},
}

function Session(api, options)
    local theme=api.GetTheme()
    if type(theme)~='table' or type(theme.Colors)~='table' or type(theme.Fonts)~='table'
        or type(theme.Metrics)~='table' or type(theme.Fonts.body)~='string' then error('Incomplete Core theme') end
    for _,k in ipairs({'text','hudValue','success','warning','danger','surface','border','hover','pressed','transparent','selected','selectedBorder','accentText'}) do
        if type(theme.Colors[k])~='string' then error('Missing Core color: '..k) end
    end
    for _,k in ipairs({'caption','secondaryText','coreCardWidth','coreRowHeight','rowHeight'}) do
        if type(theme.Metrics[k])~='number' then error('Missing Core metric: '..k) end
    end
    for _,s in ipairs(Schema) do
        local o=options[s.key]
        if not o or type(o.Get)~='function' or type(o.Set)~='function' or type(o.Save)~='function'
            or not o.OnChanged or type(o.OnChanged.Add)~='function' or type(o.OnChanged.Remove)~='function' then
            error('Missing reclaim option: '..s.key)
        end
    end
    local c = {api=api, options=options, theme=theme, version=0}
    function c.text(key) return api.Localization.Text('reclaim_exact.' .. key) end
    -- Register cleanups before subscribing. Native driver teardown and Core
    -- scope teardown can occur in either order; both run the same cleanup.
    function c.bind(scope,wake)
        local cleanup,closed={},false
        local function release()
            if closed then return end
            closed=true
            for i=table.getn(cleanup),1,-1 do
                local ok,err=pcall(cleanup[i]); if not ok then WARN('[Claret Reclaim] option cleanup: '..tostring(err)) end
            end
            cleanup={}
        end
        scope:Defer(release)
        local function changed() if not closed then c.version=c.version+1; wake() end end
        for _, spec in ipairs(Schema) do
            local s = spec
            local option=options[s.key]
            local function refresh()
                if closed then return end
                local v=Value(s,option:Get())
                if s.toggle then v=v and 1 or 0 end
                if c[s.key]~=v then c[s.key]=v; changed() end
            end
            local guarded=scope:Guard(refresh)
            table.insert(cleanup,function() option.OnChanged:Remove(guarded) end)
            option.OnChanged:Add(guarded); refresh()
        end
        local key={}
        table.insert(cleanup,function() api.Localization.Unsubscribe(key) end)
        api.Localization.Subscribe(key,scope:Guard(changed))
        return release
    end
    return c
end
