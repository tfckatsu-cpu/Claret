-- Only gameplay data travels. FAF and the enabled mods register their own
-- actions on startup. Never serialize or install UserKeyActions scripts.
local prefs=import('/lua/user/prefs.lua')
local plain=import('/mods/ClaretHotbuild/modules/ProfileData.lua')
local codec=import('/mods/ClaretHotbuild/modules/BackupCode.lua')
local fields={'UserKeyMap','UserDebugKeyMap','ClaretHotbuild','ClaretHotbuildContexts',
    'ClaretHotbuildKeyboard','build_templates','build_templates_factory','hotbuildoverhaul'}
local allowed={}
for _,field in ipairs(fields) do allowed[field]=true end

local function Snapshot()
    local current=GetPreference('profile.current')
    assert(type(current)=='number' and current>=1)
    local data={}
    for _,field in ipairs(fields) do data[field]=prefs.GetFromCurrentProfile(field) end
    local copy,valid=plain.PlainCopy(data)
    assert(valid and current==GetPreference('profile.current'))
    return copy,current
end

local function Array(value)
    assert(type(value)=='table')
    local count=0
    for i in pairs(value) do
        assert(type(i)=='number' and i>=1 and i==math.floor(i))
        count=count+1
    end
    for i=1,count do assert(value[i]~=nil) end
    return count
end

local function Identifier(value)
    assert(type(value)=='string' and string.len(value)<=128 and string.find(value,'^[%w_%-]+$'))
end

local function Template(item,factory)
    assert(type(item)=='table' and type(item.name)=='string')
    if item.icon then Identifier(item.icon) end
    if item.key~=nil then assert(type(item.key)=='string' or type(item.key)=='number') end
    local data=item.templateData
    local count=Array(data)
    if factory then
        assert(count>0)
        for _,unit in ipairs(data) do
            assert(type(unit)=='table')
            Identifier(unit.id)
            local amount=unit.count or 1
            assert(type(amount)=='number' and amount>=1 and amount<=100000 and amount==math.floor(amount))
        end
    else
        assert(count>=3 and type(data[1])=='number' and type(data[2])=='number')
        for i=3,count do
            local row=data[i]
            assert(Array(row)>=4)
            Identifier(row[1])
            for j=2,4 do assert(type(row[j])=='number') end
        end
    end
end

local function OverhaulRow(row)
    assert(type(row)=='table')
    for faction,value in pairs(row) do
        assert(faction=='uef' or faction=='aeon' or faction=='cybran' or faction=='seraphim')
        if type(value)=='table' then Template(value,false) else Identifier(value) end
    end
end

local function Validate(data,kb)
    for field,value in pairs(data) do assert(allowed[field] and type(value)=='table') end
    local count,sets=0,0
    for _,field in ipairs({'UserKeyMap','UserDebugKeyMap'}) do
        for key,id in pairs(data[field]) do
            assert(type(key)=='string' and string.len(key)<=96 and string.find(key,'^[%w_%-]+$'))
            assert(type(id)=='string' and id~='' and not string.find(id,'%c'))
            count=count+1
        end
    end
    local model=import('/mods/ClaretHotbuild/modules/Model.lua').Create(data.ClaretHotbuild)
    local contexts=import('/mods/ClaretHotbuild/modules/ContextModel.lua').Create(data.ClaretHotbuildContexts,
        import('/mods/ClaretHotbuild/modules/ContextActions.lua'))
    assert(model:CanWrite() and contexts:CanSave() and not next(model:GetQuarantine()) and not next(contexts:GetQuarantine()))
    assert(kb:ValidBackupKeyboard(data.ClaretHotbuildKeyboard,data.UserKeyMap,data.UserDebugKeyMap))
    sets=table.getn(model:List())+table.getn(contexts:List())
    for name,group in pairs(data.hotbuildoverhaul) do
        assert(type(name)=='string' and type(group)=='table')
        for division,rows in pairs(group) do
            if division=='Construction' then
                Array(rows)
                for _,row in ipairs(rows) do OverhaulRow(row) end
            else
                assert(division=='Land' or division=='Air' or division=='Naval' or division=='Gate')
                OverhaulRow(rows)
            end
        end
        sets=sets+1
    end
    local buildings=Array(data.build_templates)
    local queues=Array(data.build_templates_factory)
    for _,item in ipairs(data.build_templates) do Template(item,false) end
    for _,item in ipairs(data.build_templates_factory) do Template(item,true) end
    return {keys=count,sets=sets,buildings=buildings,queues=queues}
end

local function Export(kb)
    local data=Snapshot()
    local mapper=import('/lua/keymap/keymapper.lua')
    data.UserDebugKeyMap=data.UserDebugKeyMap or mapper.GetUserDebugKeyMap()
    if not data.UserKeyMap then
        data.UserKeyMap=assert(plain.PlainCopy(mapper.GetCurrentKeyMap()))
        for key,id in pairs(data.UserDebugKeyMap) do
            if data.UserKeyMap[key]==id then data.UserKeyMap[key]=nil end
        end
    end
    data.build_templates=data.build_templates or {}
    data.build_templates_factory=data.build_templates_factory or {}
    data.hotbuildoverhaul=data.hotbuildoverhaul or {}
    local counts=Validate(data,kb)
    local code=codec.Encode(data)
    assert(plain.Same(data,codec.Decode(code)))
    return code,counts
end

function CreateCode(kb)
    local ok,code,counts=pcall(Export,kb)
    if ok then return code,counts end
    return nil,'hotbuild.backup.exportError'
end

local function Restore(data,before,current)
    local attempted={}
    local function Active() return current==GetPreference('profile.current') end
    local function Verify(expected)
        assert(Active() and plain.Same(Snapshot(),expected))
    end
    local ok=pcall(function()
        Verify(before)
        for _,field in ipairs(fields) do
            if not plain.Same(data[field],before[field]) then
                assert(Active() and plain.Same(prefs.GetFromCurrentProfile(field),before[field]))
                local copy,valid=plain.PlainCopy(data[field])
                assert(valid)
                table.insert(attempted,field)
                prefs.SetToCurrentProfile(field,copy)
            end
        end
        Verify(data)
        assert(SavePreferences()~=false)
        Verify(data)
    end)
    if ok then return true,'hotbuild.backup.done' end
    if not next(attempted) then return false,'hotbuild.transfer.changed' end
    local reverted=pcall(function()
        for i=table.getn(attempted),1,-1 do
            local field=attempted[i]
            assert(Active())
            if plain.Same(prefs.GetFromCurrentProfile(field),data[field]) then
                prefs.SetToCurrentProfile(field,before[field])
            end
        end
        assert(Active() and SavePreferences()~=false)
        Verify(before)
    end)
    return false,reverted and 'hotbuild.backup.reverted' or 'hotbuild.backup.uncertain'
end

local function Preview(kb,code)
    local data=codec.Decode(code)
    local result=Validate(data,kb)
    local before,current=Snapshot()
    local used=false
    function result:Apply()
        if used then return false,'hotbuild.transfer.changed' end
        used=true
        return Restore(data,before,current)
    end
    return result
end

function PreviewRestore(kb,code)
    local ok,result=pcall(Preview,kb,code)
    if ok then return result end
    return nil,'hotbuild.backup.invalid'
end
