local helpers={}

function helpers.MauiScrollbar(create)
    return {Scrollbar=function(parent,axis)
        assert(axis=='Vert','Hotbuild lists use a vertical scrollbar')
        local scrollbar=create(parent)
        function scrollbar:SetTextures(track,middle,top,bottom)
            self.scrollTextures={track,middle,top,bottom}
        end
        function scrollbar:SetScrollable(target)
            assert(target==parent and target.GetScrollValues and target.ScrollSetTop and target.ScrollLines
                and target.ScrollPages and target.IsScrollable,'scrollbar is attached to a complete list')
            self.scrollTarget=target
            target:GetScrollValues(axis)
        end
        return scrollbar
    end}
end

function helpers.Load(imports,createScrollbar)
    imports['/lua/maui/scrollbar.lua']=helpers.MauiScrollbar(createScrollbar)
    local env=setmetatable({import=function(path) return assert(imports[path],path) end},{__index=_G})
    assert(loadfile('../mods/ClaretHotbuild/modules/EditorControls.lua','t',env))()
    imports['/mods/ClaretHotbuild/modules/EditorControls.lua']=env
end

return helpers
