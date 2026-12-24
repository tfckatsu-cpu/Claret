table.getn = function(items) return #items end
local installed = { 'T1', 'T2', 'T3', 'Gun' }
local icons = {}
local function property()
    return setmetatable({ Set = function(self, value) self.value = value end }, {
        __call=function(self)
            local value=self.value
            if type(value)=='function' or type(value)=='table' then return value() end
            return value
        end,
    })
end
local modules = {
    ['/lua/enhancementcommon.lua'] = { GetEnhancements = function() return installed end },
    ['/lua/ui/uiutil.lua'] = { UIFile = function(path) return path end },
    ['/lua/maui/bitmap.lua'] = { Bitmap = function()
        local icon = { Left = property(), Top = property(), Width = property(), Height = property(), Depth = property() }
        function icon:SetTexture(path) self.texture = path end
        function icon:DisableHitTest() self.passive = true end
        function icon:Destroy() self.destroyed = true end
        table.insert(icons, icon)
        return icon
    end },
}
local env = setmetatable({ import = function(path) return assert(modules[path]) end }, { __index = _G })
assert(loadfile('../mods/ClaretUI/modules/AcuUpgradeIcons.lua', 't', env))()
local blueprint = { BlueprintId = 'uel0001', Enhancements = {
    T1 = { Icon = 't1' }, T2 = { Icon = 't2', Prerequisite = 'T1' },
    T3 = { Icon = 't3', Prerequisite = 'T2' }, Gun = { Icon = 'gun' },
} }
local unit = { GetBlueprint = function() return blueprint end, GetEntityId = function() return 1 end }
local frameBottom, panelTop, panelWidth = 720, 690, 200
local frame = { Top=function() return 0 end, Bottom=function() return frameBottom end }
local panel = { Left=function() return 50 end, Top=function() return panelTop end,
    Width=function() return panelWidth end, Depth=function() return 10 end,
    Bottom=function() return panelTop + 30 end, GetRootFrame=function() return frame end }
local paint = env.Create(panel, 200)
paint(unit)
assert(#icons == 2 and icons[1].texture:match('/uef%-enhancements/gun_btn_up%.dds$'))
assert(icons[2].texture:match('/t3_btn_up%.dds$'), 'T3 replaces every prerequisite, keeping independent upgrades')
local function bottom(icon) return icon.Top() + icon.Height() end
assert(icons[1].passive and icons[2].passive)
assert(icons[1].Top.value() == 666 and bottom(icons[1]) == 688,
    'existing child icon must flip above an ACU panel at the lower screen edge')
frameBottom = 768
assert(icons[1].Top.value() == 722 and bottom(icons[1]) == 744,
    'when below fits again, restore the normal placement without rebuilding controls')
frameBottom, panelTop, panelWidth = 720, 690, 300
assert(icons[1].Top.value() == 654 and bottom(icons[1]) == 687
    and icons[2].Left.value() == 86, 'icon geometry scales once, including the edge-aware row')
paint(unit)
assert(#icons == 2, 'identical upgrade state reuses its icons')
paint(nil)
assert(icons[1].destroyed and icons[2].destroyed, 'clearing removes all icons')
print('PASS: ACU upgrade chains, independent upgrades, stable icons and cleanup')
