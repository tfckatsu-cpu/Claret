-- Only compare the plain data in a proposed edit, never live UI objects.
function Same(a, b)
    if a == b then return true end
    if type(a) ~= 'table' or type(b) ~= 'table' then return false end
    for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

-- Immutable copy of serialized preference data. An invalid or cyclic value
-- is not evidence that the mutable source is still owned by this editor.
function PlainCopy(value)
    local seen,count={},0
    local function Copy(t,depth)
        local kind=type(t)
        if kind=='nil' or kind=='boolean' or kind=='string' or kind=='number' then return t,true end
        if kind~='table' or seen[t] or depth>64 then return nil,false end
        local result={}
        seen[t]=true
        for key,v in pairs(t) do
            local kt=type(key)
            if kt~='string' and kt~='number' and kt~='boolean' then return nil,false end
            count=count+1
            if count>100000 then return nil,false end
            local item,ok=Copy(v,depth+1)
            if not ok then return nil,false end
            result[key]=item
        end
        seen[t]=nil
        return result,true
    end
    return Copy(value,0)
end

