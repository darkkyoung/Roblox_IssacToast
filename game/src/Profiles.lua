-- Account transactions. Receipt, balance, inventory and milestones commit on the same key.
local E=if script then require(script.Parent:WaitForChild("Economy")) else require("./Economy")
local P={schema=1,window=86400,limit=2048}
local function natural(n)
    return type(n)=="number" and n>=0 and n%1==0 and n<9007199254740991
end
function P.decode(raw)
    if raw==nil then raw={} elseif type(raw)~="table" then return nil end
    if raw.schemaVersion~=nil and raw.schemaVersion~=P.schema and raw.schemaVersion~=0 then return nil end
    local p=table.clone(raw)
    p.schemaVersion=P.schema
    if p.equipment~=nil and type(p.equipment)~="table" then return nil end
    p.equipment=table.clone(p.equipment or {})
    for _,key in ipairs(E.order) do
        local tier=p.equipment[key]
        if tier~=nil and not E.catalog[key].sizes[tier] then return nil end
        p.equipment[key]=tier or 1
    end
    for _,k in ipairs({"coins","revision","earned","spent","shifts","wins","bestStage","best"}) do
        if p[k]~=nil and not natural(p[k]) then return nil end
        p[k]=p[k] or 0
    end
    if p.receipts~=nil and type(p.receipts)~="table" then return nil end
    p.receipts=table.clone(p.receipts or {})
    p.trained=p.trained==true
    for k,v in pairs(p.receipts) do
        if type(k)~="string" or type(v)~="table" or type(v.at)~="number" or type(v.delta)~="number" then return nil end
    end
    return p
end
function P.apply(raw,tx,now)
    local p=P.decode(raw)
    if not p then return nil,"schema" end
    if tx.at<now-P.window or tx.at>now+5 then return nil,"expired" end
    if p.receipts[tx.id] then return p,"repeat" end
    local count=0
    for id,receipt in pairs(p.receipts) do
        if receipt.at<now-P.window then p.receipts[id]=nil else count+=1 end
    end
    if count>=P.limit then return nil,"full" end
    local delta=0
    if tx.kind=="reward" then
        local r=tx.reward
        if not r.active or not natural(r.amount) or r.amount<=0 then return nil,"ineligible" end
        delta=r.amount
        p.earned+=delta;p.shifts+=1
        p.wins+=r.victory and 1 or 0
        p.bestStage=math.max(p.bestStage,r.highStage)
        p.best=math.max(p.best,r.score)
    elseif tx.kind=="buy" then
        local spec=E.catalog[tx.key]
        if not spec or tx.level~=p.equipment[tx.key]+1 then return nil,"changed" end
        local price=spec.prices[tx.level-1]
        if not price then return nil,"max" end
        if p.coins<price then return nil,"poor" end
        delta=-price;p.spent+=price
        p.equipment[tx.key]=tx.level
    elseif tx.kind=="tutorial" then
        p.trained=true
    elseif tx.kind=="practice" then
        if p.practice then return nil,"claimed" end
        p.practice=true;delta=E.testCoins
    else return nil,"invalid" end
    p.coins+=delta;p.revision+=1
    if not natural(p.coins) then return nil,"overflow" end
    p.receipts[tx.id]={at=tx.at,delta=delta,kind=tx.kind}
    return p,"committed"
end
function P.open(store,clock,task,practice)
    local memory={}
    local api={temporary=store==nil,practice=practice==true and not store}
    local function request(fn)
        for attempt=1,3 do
            local ok,value=pcall(fn)
            if ok then return true,value end
            if attempt<3 and task.wait then task.wait(.4*attempt) end
        end
        return false,nil
    end
    function api.load(id)
        local key="p_"..id
        local ok,raw=request(function()
            if store then return store:GetAsync(key) end
            return memory[key]
        end)
        if not ok then return nil,"failed" end
        local p=P.decode(raw)
        return p,p and "ready" or "schema"
    end
    function api.commit(id,tx)
        if tx.kind=="practice" and not api.practice then return nil,"blocked" end
        local key="p_"..id
        local status,observed
        local function update(raw)
            local nextProfile,reason=P.apply(raw,tx,clock())
            status=reason;observed=nextProfile or P.decode(raw)
            if status=="repeat" then return nil end
            return nextProfile
        end
        local ok,v=request(function()
            if store then return store:UpdateAsync(key,update) end
            local value=update(memory[key])
            if value then memory[key]=value end
            return value
        end)
        if not ok then return nil,"failed" end
        return v or observed,status or "failed"
    end
    return api
end
function P.view(p,status,api)
    local q=p or P.decode()
    return {coins=q.coins,equipment=table.clone(q.equipment),earned=q.earned,spent=q.spent,shifts=q.shifts,
        wins=q.wins,bestStage=q.bestStage,practice=api.practice and not q.practice,temporary=api.temporary,
        revision=q.revision,status=status}
end
return P
