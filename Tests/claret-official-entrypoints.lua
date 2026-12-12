-- Both current and old-Core fallback paths register exactly once.
local function run(module, modern)
    local features, sections = {}, {}
    local core={
        Localization={Register=function() return true end},
        RegisterFeature=function(id) features[#features+1]=id; return true end,
        RegisterSettingsSection=function(definition) sections[#sections+1]=definition.id; return true end,
    }
    if modern then core.HasCapability=function(name) return name=='module_registry_v1' end end
    local official={
        RegisterUIFeature=function() features[#features+1]='claret.ui'; return true end,
        RegisterUI=function() sections[#sections+1]='claret.ui'; return true end,
        RegisterCinema=function() sections[#sections+1]='claret.cinema'; return true end,
    }
    local env=setmetatable({
        LOG=function() end,
        ReUI={
            Require=function() end,ClaretCore=core,
            Options={Mods={ClaretUI={enabled={}}}},
            Core={OnPostCreateUI=function() end},
        },
        import=function(path)
            if path=='/mods/ClaretCore/modules/OfficialModules.lua' then return official end
            if path=='/mods/ClaretUI/modules/LocalizationStrings.lua' then return {Strings={}} end
            if path=='/mods/ClaretCinema/modules/Localization.lua' then return {Strings={}} end
            if path=='/mods/ClaretUI/modules/features/AllRings.lua' then return {Install=function() end} end
            if path=='/mods/ClaretUI/modules/features/UpgradeIndicators.lua' then return {Install=function() end} end
            if path=='/mods/ClaretUI/modules/features/Mexes.lua' then return {InstallKeys=function() end} end
            if path=='/mods/ClaretUI/modules/Runtime.lua' or path=='/mods/ClaretUI/modules/UiSection.lua' then return {} end
            error('unexpected import '..path)
        end,
    }, {__index=_G})
    assert(loadfile('../mods/'..module..'/Main.lua','t',env))()
    env.Main(false)
    if module=='ClaretUI' then
        assert(#features==1 and features[1]==(modern and 'claret.ui' or 'claretui'), 'UI feature uses exactly one path')
        assert(#sections==1 and sections[1]==(modern and 'claret.ui' or 'ui'), 'UI page uses exactly one path')
    else
        assert(#features==0 and #sections==1 and sections[1]==(modern and 'claret.cinema' or 'cinema'),
            'Cinema page uses exactly one path')
    end
end
run('ClaretUI',false); run('ClaretUI',true)
run('ClaretCinema',false); run('ClaretCinema',true)
print('PASS: UI and Cinema modern and legacy entry points')
