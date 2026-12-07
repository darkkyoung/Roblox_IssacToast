local Router={}
local function bounded(s) return type(s)=="string" and #s<=80 end
function Router.valid(req)
    if type(req)~="table" then return false end
    local allowed={id=true,action=true,match=true,target=true,version=true,order=true}
    for k in pairs(req) do if not allowed[k] then return false end end
    return type(req.id)=="number" and req.id%1==0 and req.id>0 and req.id<2^52
        and bounded(req.action) and bounded(req.match) and bounded(req.target)
        and bounded(req.version) and bounded(req.order)
end
function Router.new(stations)
    local actions={}
    local function register(id,validate,handle)
        assert(not actions[id] and type(validate)=="function" and type(handle)=="function")
        actions[id]={validate=validate,handle=handle}
    end
    local function run(actor,req,now)
        local station=stations.get(req.target)
        local op=actions[req.action]
        if not op or not station or not station.enabled or not station.capabilities[req.action]
            or not op.validate(req,station) then return false,"Invalid" end
        return op.handle(actor,req,now,station)
    end
    local function validateLinks()
        for _,station in pairs(stations.all()) do
            for id in pairs(station.capabilities) do assert(actions[id],"unregistered action "..id) end
        end
    end
    return {register=register,run=run,validateLinks=validateLinks}
end
return Router
