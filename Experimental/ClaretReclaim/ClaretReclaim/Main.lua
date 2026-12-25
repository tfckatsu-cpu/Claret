Version = '0.1.1'
local BuildStamp = '20261225-1'
LOG('[Claret][build] reclaim='..Version..' stamp='..BuildStamp)
ReUI.Require {
    'ClaretCore >= 0.10.46', 'ReUI.UI >= 1.0.0', 'ReUI.Options >= 1.2.0',
    enabled = true, version = 3816,
}

function Main(isReplay)
    local settings = import('/mods/ClaretReclaim/modules/Settings.lua')
    if not settings.Eligible() then return end
    local state = import('/mods/ClaretReclaim/modules/State.lua')
    local function register()
        local core = ReUI.ClaretCore
        local has = type(core)=='table' and rawget(core,'HasCapability')
        if type(has)~='function' or not has('module_registry_v1') or not has('features')
            or not has('theme_tokens') or not has('localization_v1') then return false,'Claret API v1 is unavailable' end
        local api=rawget(core,'APIv1')
        if type(api)~='table' or api.Version~=1 or type(api.RegisterModule)~='function'
            or type(api.RegisterFeature)~='function' or type(api.GetTheme)~='function'
            or type(api.Localization)~='table' or type(api.Localization.Register)~='function'
            or type(api.Localization.Text)~='function' or type(api.Localization.Subscribe)~='function'
            or type(api.Localization.Unsubscribe)~='function' then return false,'Incomplete Claret API v1' end
        local session = settings.Session(api,ReUI.Options.Mods['ClaretReclaim'])
        session.isActive=state.Active
        local ok, err=api.Localization.Register('reclaim_exact',settings.Strings)
        if not ok then return false,err end
        -- Core has no public unregister. Reserve this one private feature off;
        -- arm it only after the user-facing module is accepted. This also
        -- works if Core's registry already exists and binds the option now.
        local admitted,listener=false,nil
        local gate={Get=function() return admitted end,OnChanged={
            Add=function(_,fn) listener=fn end,
            Remove=function(_,fn) if listener==fn then listener=nil end end,
        }}
        ok,err=api.RegisterFeature('reclaim.exact',function(scope) state.Start(scope,session) end,gate)
        if not ok then return false,err end
        ok,err=api.RegisterModule {
            -- Public extensions may not claim Core's reserved claret.* IDs.
            id='reclaim.exact', title='Reclaim', titleKey='reclaim_exact.title',
            inline=function(parent,layout)
                return import('/mods/ClaretReclaim/modules/Page.lua').Create(parent,layout,session)
            end,
        }
        if ok then
            state.Prepared(); admitted=true
            if listener then listener(gate,true) end
        end
        return ok,err
    end
    local called,ok,err=pcall(register)
    if called and ok then return end
    state.Decline()
    WARN('[Claret Reclaim] Stock display retained: '..tostring(called and err or ok))
end
