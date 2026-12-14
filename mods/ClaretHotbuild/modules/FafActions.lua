-- Keep the two installed FAF catalogs separate. Some debug actions use
-- ordinary UI, chat or game categories, and category alone cannot route them.
local function Source(technical)
    if technical then return import('/lua/keymap/debugkeyactions.lua').debugKeyActions end
    return import('/lua/keymap/keyactions.lua').keyActions
end

local function Usable(id,definition)
    return type(id)=='string' and id~='' and not string.find(id,'-',1,true)
        and type(definition)=='table' and type(definition.action)=='string' and definition.action~=''
end

function Resolve(id)
    local debug=Source(true)[id]
    if debug then return Usable(id,debug),true end
    return Usable(id,Source(false)[id]),false
end

function Choices(technical,maps,mapper,translate)
    local categories=import('/lua/keymap/keycategories.lua')
    local names,order=categories.keyCategories,categories.keyCategoryOrder
    local assigned={}
    for _,map in ipairs(maps) do
        for key,id in pairs(map) do
            local keys=assigned[id] or {}
            keys[mapper.NormalizeKeyBinding(key)]=true
            assigned[id]=keys
        end
    end
    local buckets,headings,extra={},{},{}
    local debug=Source(true)
    for id,definition in pairs(Source(technical)) do
        if Usable(id,definition) and (technical or not debug[id]) then
            local category=definition.category or 'none'
            if not buckets[category] then
                buckets[category]={}
                -- FAF 3841 uses the same localization key for advanced and
                -- queue orders. Keep the two headings distinguishable.
                if category=='ordersAdvanced' then
                    headings[category]=translate('hotbuild.keyboard.native.advanced')
                else
                    headings[category]=names[category] and LOC(names[category]) or category
                end
            end
            local keys={}
            for key in pairs(assigned[id] or {}) do table.insert(keys,key) end
            table.sort(keys)
            local bindings=table.concat(keys,', ')
            table.insert(buckets[category],{
                ref={kind='native',id=id},label=mapper.GetActionName(id) or id,
                searchLabel=headings[category]..' '..category..' '..bindings,assigned=bindings~='',
                description=id..(bindings~='' and (' · '..bindings) or ''),
            })
        end
    end
    local result={}
    local function Append(category)
        local items=buckets[category]
        if not items then return end
        buckets[category]=nil
        table.sort(items,function(a,b)
            if a.label==b.label then return a.ref.id<b.ref.id end
            return a.label<b.label
        end)
        table.insert(result,{heading=headings[category],level=1})
        for _,item in ipairs(items) do table.insert(result,item) end
    end
    for _,category in ipairs(order) do Append(category) end
    for category in pairs(buckets) do table.insert(extra,category) end
    table.sort(extra)
    for _,category in ipairs(extra) do Append(category) end
    return result
end
