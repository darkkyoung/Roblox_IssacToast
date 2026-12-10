-- One directory per sandbox session. Retired runtime keys are never allocated to another clone.
return function(P,catalog,onRetire)
    local nodes,byKey,used={}, {}, {}
    local function add(model)
        if nodes[model] then return nodes[model] end
        local s=P.inspect(model,catalog)
        local stem=s.id;local n=used[stem] or 0
        used[stem]=n+1
        -- '~' is reserved and not legal in an author StationId.
        local id=if n==0 then stem else stem.."~"..(n+1)
        s.runtimeId=id;nodes[model]=s
        for slot,p in pairs(s.slots) do
            local key=id.."/"..slot
            byKey[key]={type=s.type,ingredient=s.ingredient,product=s.product,enabled=true,stationId=id,
                capabilities=s.capabilities,part=p,model=model}
        end
        model:SetAttribute("RuntimeId",id)
        return s
    end
    local function remove(model)
        local s=nodes[model];if not s then return end
        nodes[model]=nil
        for slot in pairs(s.slots) do
            local key=s.runtimeId.."/"..slot;byKey[key]=nil
            if onRetire then onRetire(key) end
        end
        model:SetAttribute("RuntimeId",nil)
    end
    return {add=add,remove=remove,get=function(k) return byKey[k] end,all=function() return byKey end}
end
