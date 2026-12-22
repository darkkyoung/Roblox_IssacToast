-- Only two milestones. Never access production keys in Studio.
local Records={}
function Records.open(run,storeProvider)
    local store
    if not run:IsStudio() then
        local ok,result=pcall(function() return storeProvider():GetDataStore("ToastRush_MorningClub_1") end)
        if ok then store=result end
    end
    local api={available=store~=nil}
    function api.load(id)
        if not store then return false,0,run:IsStudio() and "temporary" or "unavailable" end
        local ok,record=pcall(function() return store:GetAsync("chef_"..id) end)
        if not ok then return false,0,"failed" end
        if type(record)~="table" then return false,0,"missing" end
        return record.trained==true,math.max(0,tonumber(record.best) or 0),"loaded"
    end
    function api.save(id,trained,best)
        if not store then return false end
        local ok=pcall(function()
            store:UpdateAsync("chef_"..id,function(old)
                local prev=type(old)=="table" and old or {}
                return {trained=prev.trained==true or trained==true,best=math.max(best,tonumber(prev.best) or 0)}
            end)
        end)
        return ok
    end
    return api
end
return Records
