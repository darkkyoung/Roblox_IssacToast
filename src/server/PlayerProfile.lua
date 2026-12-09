-- Only a monotonic tutorial flag is persisted. No sales, scores or private-room state.
local P={}
function P.memory()
    local rows={}
    return {read=function(id) return rows[id] end,write=function(id) rows[id]={version=1,tutorialComplete=true} end}
end
function P.data(source)
    local function store() return if type(source)=="function" then source() else source end
    return {read=function(id) return store():GetAsync("u:"..id) end,write=function(id)
        store():UpdateAsync("u:"..id,function(old)
            local v=if type(old)=="table" then table.clone(old) else {}
            v.version=v.version or 1;v.tutorialComplete=true;return v
        end)
    end}
end
function P.new(adapter,pause,report)
    local function attempt(id,op)
        for i=1,3 do
            local ok,v=pcall(adapter[op],id)
            if ok then return true,v end
            report("[TOAST] profile "..op.." failed ("..i.."/3): "..tostring(v))
            if i<3 then pause(i) end
        end
        return false
    end
    return {load=function(id)
        local ok,v=attempt(id,"read");return ok,ok and type(v)=="table" and v.tutorialComplete==true
    end,complete=function(id) return attempt(id,"write") end}
end
return P
