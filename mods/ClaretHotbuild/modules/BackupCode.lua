-- One printable line for the native FAF clipboard and Edit control.
-- Keys and values use a bounded data grammar, never the Lua parser.
MaxLength=1048576
local maxItems=100000
local function Checksum(body)
    -- Bounded sums detect accidental edits and truncated pastes.
    local a,b=1,0
    for i=1,string.len(body) do
        a=math.mod(a+string.byte(body,i),65521)
        b=math.mod(b+a,65521)
    end
    return 'CHB1-'..string.format('%04X%04X',a,b)..'-'
end

local function Escape(c)
    return string.format('~%02X',string.byte(c))
end

local function Number(n)
    assert(type(n)=='number' and n==n and math.abs(n)<1000000000)
    return n
end

function Encode(data)
    local chunks,strings,active={},{},{}
    local items,index,bytes=0,0,0
    local function Add(text)
        bytes=bytes+string.len(text)
        assert(bytes+14<=MaxLength)
        table.insert(chunks,text)
    end
    local function Put(value,depth)
        assert(depth<=32)
        local kind=type(value)
        if kind=='string' then
            assert(string.len(value)<=4096 and not string.find(value,'%z'))
            if strings[value] then Add('r'..strings[value]..';'); return end
            index=index+1
            strings[value]=index
            Add('s'..string.gsub(value,'[^a-zA-Z0-9_%.%-]',Escape)..';')
        elseif kind=='number' then
            Add('n'..string.format('%.17g',Number(value))..';')
        elseif kind=='boolean' then Add(value and 't' or 'f')
        else
            assert(kind=='table' and not active[value])
            active[value]=true
            local keys={}
            for key in pairs(value) do
                items=items+1
                assert(items<=maxItems and (type(key)=='string' or type(key)=='number'))
                table.insert(keys,key)
            end
            table.sort(keys,function(a,b)
                if type(a)==type(b) then return a<b end
                return type(a)=='number'
            end)
            Add('{')
            for n,key in ipairs(keys) do
                if key==n then Add('+') else Put(key,depth+1) end
                Put(value[key],depth+1)
            end
            Add('}')
            active[value]=nil
        end
    end
    Put(data,0)
    local body=table.concat(chunks)
    return Checksum(body)..body
end

local function Unescape(digits)
    local byte=tonumber(digits,16)
    assert(byte and byte>0)
    return string.char(byte)
end

function Decode(code)
    assert(type(code)=='string' and string.len(code)<=MaxLength)
    local body=string.sub(code,15)
    assert(string.sub(code,1,14)==Checksum(body))
    local pos,items,strings,expanded=1,0,{},0
    local function Read(depth)
        assert(depth<=32)
        local tag=string.sub(body,pos,pos)
        pos=pos+1
        if tag=='t' then return true end
        if tag=='f' then return false end
        if tag=='{' then
            local value,count={},0
            while string.sub(body,pos,pos)~='}' do
                items=items+1
                count=count+1
                assert(items<=maxItems)
                local key
                if string.sub(body,pos,pos)=='+' then key=count; pos=pos+1
                else key=Read(depth+1) end
                assert((type(key)=='string' or (type(key)=='number' and key==math.floor(key)
                    and key>=0 and key<=maxItems)) and value[key]==nil)
                value[key]=Read(depth+1)
            end
            pos=pos+1
            return value
        end
        assert(tag=='s' or tag=='n' or tag=='r')
        local stop=assert(string.find(body,';',pos,true))
        assert(stop-pos<=12288)
        local text=string.sub(body,pos,stop-1)
        pos=stop+1
        if tag=='n' then
            assert(string.len(text)<=32 and string.find(text,'^[%d%.eE%+%-]+$'))
            return Number(tonumber(text))
        end
        if tag=='r' then
            text=assert(strings[tonumber(text)])
        else
            assert(not string.find(text,'[^a-zA-Z0-9_%.%-~]'))
            text=string.gsub(text,'~(%x%x)',Unescape)
            assert(string.len(text)<=4096)
            table.insert(strings,text)
        end
        expanded=expanded+string.len(text)
        assert(expanded<=4194304)
        return text
    end
    local data=Read(0)
    assert(pos==string.len(body)+1 and type(data)=='table')
    return data
end
