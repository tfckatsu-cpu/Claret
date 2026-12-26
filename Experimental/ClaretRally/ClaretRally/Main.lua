Version = '0.1.11'
local BuildStamp = '20261226-12'
LOG('[Claret][build] rally='..Version..' stamp='..BuildStamp)
ReUI.Require {
    'ClaretCore >= 0.10.46', 'ReUI.Core >= 1.7.0', 'ReUI.UI >= 1.0.0', 'ReUI.Options >= 1.2.0',
    enabled=true, version=3816,
}

-- Public v1 names stay isolated. Core .46/.49's generic row controls
-- resolve labelKey through the legacy shared dictionary; bridge ONLY our
-- unique menu keys, never overwrite another registration.
local legacyOwner
local MENU='claretrally.'
local function RegisterMenuStrings(core,strings)
    local legacy=rawget(core,'Localization')
    if type(legacy)~='table' or type(legacy.Register)~='function' or type(legacy.Text)~='function'
        or type(legacy.SearchText)~='function' or type(legacy.GetLanguage)~='function' then return false end
    local keys={'enabled','explanation','flow','opacity','width','style','minimal','ribbon'}
    if legacyOwner==legacy then
        local lang=legacy.GetLanguage()
        if not strings[lang] then return false end
        for _,k in ipairs(keys) do if legacy.Text(MENU..k)~=strings[lang][k] then return false end end
        return true
    end
    local tables={en={},ru={}}
    for _,k in ipairs(keys) do
        local full=MENU..k
        if legacy.Text(full)~=full or legacy.SearchText(full)~=' ' then return false end
        tables.en[full],tables.ru[full]=strings.en[k],strings.ru[k]
    end
    local ok=legacy.Register('ClaretRally',tables)
    if ok then legacyOwner=legacy end
    return ok==true
end

function Main(isReplay)
    if isReplay ~= false then return end
    local core=ReUI.ClaretCore
    if type(core)~='table' or type(rawget(core,'HasCapability'))~='function'
        or not core.HasCapability('module_registry_v1') or not core.HasCapability('features')
        or not core.HasCapability('theme_tokens') or not core.HasCapability('localization_v1') then return end
    local api=rawget(core,'APIv1')
    if not api or api.Version~=1 then return end
    local opts=ReUI.Options.Mods['ClaretRally']
    local active=false
    local listener
    local control
    local retiring=false
    local gate
    gate={Get=function() return active and (opts.enabled:Get()==true or retiring) end,OnChanged={
        Add=function(_,fn)
            listener=fn
            local wrapped=function()
                local wanted=opts.enabled:Get()==true
                retiring=false
                if control then
                    local ok,lease=pcall(control,wanted)
                    retiring=not wanted and ok and lease==true
                end
                fn(gate,gate:Get())
            end
            gate.forward=wrapped
            opts.enabled.OnChanged:Add(wrapped)
        end,
        Remove=function(_,fn)
            if listener==fn then
                local wrapped=gate.forward
                listener,gate.forward=nil,nil
                if wrapped then opts.enabled.OnChanged:Remove(wrapped) end
            end
        end,
    }}
    local L=import('/mods/ClaretRally/modules/Settings.lua')
    local ok,err=api.Localization.Register('claretrally',L.Strings)
    if not ok then WARN('[Claret Rally] '..tostring(err));return end
    if not RegisterMenuStrings(core,L.Strings) then
        WARN('[Claret Rally] Menu localization is unavailable or already owned')
        return
    end
    local function run(scope)
        local current
        current=import('/mods/ClaretRally/modules/Runtime.lua').Start(scope,opts,api.GetTheme(),api.Localization,function()
            if control==current then
                retiring=false
                if listener then listener(gate,gate:Get()) end
            end
        end)
        control=current
        scope:Defer(function()
            if control==current then control=nil;retiring=false end
        end)
    end
    ok,err=api.RegisterFeature('rally.overlay',run,gate)
    if not ok then WARN('[Claret Rally] '..tostring(err));return end
    ok,err=api.RegisterModule {
        id='rally.overlay',title='Rally routes',titleKey='claretrally.title',
        toggles={{labelKey=MENU..'enabled',descriptionKey=MENU..'explanation',option=opts.enabled},
            {labelKey=MENU..'flow',option=opts.flow}},
        selectors={{labelKey=MENU..'opacity',option=opts.opacity,values={
            {id=45,label='45%'},{id=70,label='70%'},{id=100,label='100%'}},segmented=true},
            {labelKey=MENU..'width',option=opts.width,values={
            {id=1,label='1×'},{id=2,label='1.5×'},{id=3,label='2.25×'}},segmented=true},
            -- The generic segmented buttons are only 48–56 pixels wide
            -- and resolve literal text. A two-choice cycling row retains
            -- the full localized labels, including long Russian words.
            {labelKey=MENU..'style',option=opts.style,values={
            {id=1,labelKey=MENU..'minimal',label='Minimalism'},
            {id=2,labelKey=MENU..'ribbon',label='Ribbon'}}}},

    }
    if not ok then WARN('[Claret Rally] '..tostring(err));return end
    active=true
    if listener then listener(gate,gate:Get()) end
end
