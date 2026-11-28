-- Static ally marker from the current, identified world rollover.
-- Names come only from FAF's English localization module, never the active locale.
local english, englishTried

local function English()
    if not englishTried then
        englishTried=true
        local ok, result=pcall(import,'/loc/US/strings_db.lua')
        if ok and type(result)=='table' then english=result end
    end
    return english
end

local function Finite(value)
    return type(value)=='number' and value==value and (value-value)==0
end

local function EnglishText(value)
    local text=type(value)=='string' and value or ''
    local token=string.match(text,'^<LOC%s+([^%s>]+)>')
    local names=token and English()
    local name=names and rawget(names,token) or nil
    if type(name)~='string' or name=='' or string.find(name,'[^ -~]')
        or string.find(name,'<LOC',1,true) then return nil end
    return name
end

local function EnglishName(bp,id)
    local cats=bp.CategoriesHash or {}
    if cats.COMMAND then return 'ACU' end
    if cats.SUBCOMMANDER then return 'SACU' end
    local general=bp.General or {}
    local properName=EnglishText(general.UnitName)
    if cats.EXPERIMENTAL and properName and string.len(properName)<=32 then return properName end
    local tier=cats.TECH3 and 'T3 ' or cats.TECH2 and 'T2 ' or cats.TECH1 and 'T1 ' or ''
    if cats.STRUCTURE then
        if cats.MASSEXTRACTION then return tier..'MEX' end
        if cats.MASSFABRICATION then return tier..'MASS FAB' end
        if cats.ENERGYPRODUCTION and cats.HYDROCARBON then return 'HYDRO' end
        if cats.ENERGYPRODUCTION then return tier..'PGEN' end
        if cats.FACTORY then
            local domain=cats.LAND and 'LAND ' or cats.AIR and 'AIR ' or cats.NAVAL and 'NAVAL ' or ''
            local role=cats.SUPPORTFACTORY and 'SUPPORT FAC' or cats.RESEARCH and 'HQ' or 'FAC'
            return tier..domain..role
        end
        if cats.NUKE and cats.SILO then return 'NUKE' end
        if cats.ANTIMISSILE and cats.SILO then return tier..'SMD' end
        if cats.TACTICALMISSILEPLATFORM and cats.SILO then return 'TML' end
        if cats.ARTILLERY then return tier..'ARTY' end
        if cats.ANTIAIR then return tier..'AA' end
        if cats.DIRECTFIRE then return tier..'PD' end
        if cats.SHIELD then return tier..'SHIELD' end
        if cats.RADAR then return tier..'RADAR' end
        if cats.SONAR then return tier..'SONAR' end
    elseif cats.MOBILE and properName and string.len(properName)<=32 then
        return properName
    end
    local name=EnglishText(bp.Description)
    if name then return tier..name end
    return tier..(cats.STRUCTURE and 'Structure' or 'Unit')..' ['..id..']'
end

function Execute()
    local game=import('/lua/ui/game/gamemain.lua')
    local ping=import('/lua/ui/game/ping.lua')
    if SessionIsReplay() or game.supressExitDialog then return false end
    local focus=GetFocusArmy()
    local original=rawget(ping,'OriginalFocusArmy')
    if type(focus)~='number' or focus<1 or type(original)~='number' or original<1
        or not IsAlly(focus,original) then return false end
    local world=import('/lua/ui/game/worldview.lua')
    if not ((world.viewLeft and world.viewLeft.CursorOverWorld)
        or (world.viewRight and world.viewRight.CursorOverWorld)) then return false end
    local info=GetRolloverInfo()
    local id=info and info.blueprintId
    if type(id)~='string' or not string.find(id,'^[%w_]+$') or string.lower(id)=='unknown' then return false end
    local armies=GetArmiesTable()
    local army=armies and armies.armiesTable and armies.armiesTable[original]
    if not army or not army.color then return false end
    local unit=info.userUnit
    local bp
    if unit then
        if unit:IsDead() then return false end
        bp=unit:GetBlueprint()
        if not bp or type(bp.BlueprintId)~='string' or string.lower(bp.BlueprintId)~=string.lower(id) then return false end
    else
        -- Enemies may have a stock rollover without an accessible UserUnit.
        -- Only consume identity already shown by FAF's unit view; never look
        -- up an entity or read enemy position or progress.
        local index=info.armyIndex
        if not Finite(index) or index<0 or index~=math.floor(index)
            or not armies.armiesTable[index+1] then return false end
        bp=__blueprints[string.lower(id)]
        local cats=bp and bp.CategoriesHash
        if type(cats)~='table' or not (cats.MOBILE or cats.STRUCTURE or cats.COMMAND or cats.SUBCOMMANDER) then return false end
    end
    local position=GetMouseWorldPos()
    if not position or not Finite(position[1]) or not Finite(position[2]) or not Finite(position[3]) then return false end
    local marker=ping.PingTypes and ping.PingTypes.marker
    if type(marker)~='table' then return false end
    local name=EnglishName(bp,string.lower(id))
    local targetArmy=unit and unit:GetArmy()
    if unit and type(targetArmy)=='number' and targetArmy>0 and IsAlly(original,targetArmy)
        and type(unit.GetFractionComplete)=='function' then
        local ok,fraction=pcall(unit.GetFractionComplete,unit)
        if ok and Finite(fraction) and fraction>=0 and fraction<1 then
            name=name..' '..tostring(math.floor(fraction*100))..'%'
        end
    end
    local seconds=GetGameTimeSeconds()
    if not Finite(seconds) or seconds<0 then return false end
    seconds=math.floor(seconds)
    name=name..' '..string.format('%d:%02d',math.floor(seconds/60),math.mod(seconds,60))
    local data={}
    for key,value in pairs(marker) do data[key]=value end
    data.Owner=original-1
    data.Location=Vector(position[1],position[2],position[3])
    data.Name=name
    data.Color=army.color
    SimCallback({Func='SpawnPing',Args=data})
    return true
end
