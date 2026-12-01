Version = '1.0.0'

ReUI.Require {
    'ClaretCore >= 0.10.41',
    'ReUI.UI >= 1.0.0',
    enabled = true,
    version = 1,
}

function Main(isReplay)
    local core = ReUI.ClaretCore
    local hasCapability = rawget(core, 'HasCapability')
    if type(hasCapability) ~= 'function' or not hasCapability('module_registry_v1') then
        WARN('[Claret example] Claret API v1 is unavailable')
        return
    end
    local api = core.APIv1
    local ok, message = api.Localization.Register('example_extension', {
        en = { title = 'Example extension', message = 'Hello from a separate mod.' },
        ru = { title = 'Пример расширения', message = 'Привет от отдельного мода.' },
    })
    if not ok then WARN('[Claret example] ' .. tostring(message)); return end
    ok, message = api.RegisterModule {
        id = 'example.extension',
        title = 'Example extension',
        titleKey = 'example_extension.title',
        inline = function(parent, layout)
            local Group = import('/lua/maui/group.lua').Group
            local UI = import('/lua/ui/uiutil.lua')
            local pixel = import('/lua/maui/layouthelpers.lua').GetPixelScaleFactor()
            local tokens = api.GetTheme()
            local page = Group(parent)
            page.Depth:Set(function() return parent.Depth()+1 end)
            local L = ReUI.UI.FloorLayouter(layout.scale)
            L(page):Fill(parent)
            local text = UI.CreateText(page, api.Localization.Text('example_extension.message'),
                tokens.Metrics.text * layout.scale / pixel, tokens.Fonts.body)
            text.Depth:Set(function() return page.Depth()+1 end)
            text:SetColor(tokens.Colors.text)
            L(text):AtLeftTopIn(page, 0, 0)
            page.OnLanguageChanged = function()
                text:SetText(api.Localization.Text('example_extension.message'))
            end
            return page
        end,
    }
    if not ok then WARN('[Claret example] ' .. tostring(message)) end
end
