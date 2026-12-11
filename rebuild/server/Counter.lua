-- One shared counter per session. A hold reserves its source until release.
local Counter = {}
Counter.__index = Counter

function Counter.new(config, catalog, rules, events)
    local self = setmetatable({}, Counter)
    self.c, self.catalog, self.rules, self.events = config, catalog, rules, events
    self.bins, self.places, self.hands, self.modes, self.locks = {}, {}, {}, {}, {}
    self.serial, self.revision, self.served, self.level = 0, 0, 0, 1
    for _,k in ipairs(config.ingredients) do self.bins[k] = config.initial[k] end
    local recipe = catalog.recipe("ham_cheese")
    self.layers = {recipe.edge}
    for _,k in ipairs(recipe.guide) do
        for _=1,recipe.ingredients[k] do table.insert(self.layers,k) end
    end
    table.insert(self.layers,recipe.edge)
    return self
end

function Counter:item(kind, form)
    self.serial += 1
    return {id=self.serial, kind=kind, form=form or "piece", heat={0,0}, side=1}
end

function Counter:status(item, now)
    local def = self.catalog.ingredient(item.kind)
    if not def or not def.seconds or item.layers then return "Ready" end
    return self.rules.evaluate(item,now,def,self.c.heat)
end

function Counter:resume(item, now)
    local def = self.catalog.ingredient(item.kind)
    if item.form=="piece" and not item.layers and def and def.seconds then item.since=now end
end

function Counter:available(key)
    if type(key)~="string" then return false end
    local hot = tonumber(key:match("^Hot_(%d+)$"))
    local rack = tonumber(key:match("^Rack_(%d+)$"))
    if hot then return hot>=1 and hot<=self.c.capacity[self.level] end
    if rack then return rack>=1 and rack<=self.c.traySize end
    local bin = key:match("^Bin_(%w+)$") or key:match("^Raw_(%w+)$")
    return (bin and self.bins[bin]~=nil) or self.c.tip[key]~=nil
end

function Counter:canTouch(uid,key)
    if not self:available(key) then return false end
    if not self.modes[uid] then return true end
    return key:match("^Bin_") or key:match("^Rack_") or key:match("^Hot_") or key=="Waste"
end

function Counter:take(uid,key,token,now)
    if self.hands[uid] then return false,"먼저 잡은 물건을 놓으세요" end
    if not self:canTouch(uid,key) then return false,"여기서는 집을 수 없어요" end
    local raw = key:match("^Raw_(%w+)$")
    local bin = key:match("^Bin_(%w+)$")
    local item
    if raw then item=self:item(raw,"raw")
    elseif bin then
        if self.bins[bin]<=0 then return false,"빈 바스켓이에요. 손질대에서 보충하세요" end
        self.bins[bin]-=1
        item=self:item(bin)
    else
        if self.locks[key] then return false,"다른 사람이 들고 있어요" end
        item=self.places[key]
        if not item then return false,"비어 있어요" end
        self.rules.stop(item,now)
        self.locks[key]=uid
        self.places[key]=nil
    end
    self.hands[uid]={item=item,source=key,token=token,
        started=if key=="Prep" and item.form=="unprepped" then now else nil}
    return true
end

function Counter:release(uid,restore,now)
    local h=self.hands[uid]
    if not h then return end
    self.hands[uid]=nil
    local src=h.source
    if self.locks[src]==uid then
        self.locks[src]=nil
        if restore then
            self.places[src]=h.item
            if src:match("^Hot_") then self:resume(h.item,now) end
        end
    elseif restore then
        local bin=src:match("^Bin_(%w+)$")
        if bin then self.bins[bin]+=1 end
    end
end

function Counter:finishPrep(uid,now)
    local h=self.hands[uid]
    if not h or not h.started or now-h.started<self.c.prepSeconds then return false end
    h.started=nil;h.item.form="batch";h.item.count=self.c.batch
    self.revision+=1
    return true
end

function Counter:reserved(bin)
    local count=0
    for _,h in pairs(self.hands) do if h.source=="Bin_"..bin then count+=1 end end
    return count
end

function Counter:place(uid,key,now)
    local h=self.hands[uid]
    local item=h.item
    if not self:canTouch(uid,key) then return false,"놓을 자리를 겨냥하세요" end
    if key==h.source then return false,"제자리에 놓았어요" end
    if self.locks[key] then return false,"다른 사람이 쓰는 자리예요" end
    if key=="Waste" then return true end
    local other=self.places[key]
    local bin=key:match("^Bin_(%w+)$")
    if bin then
        if item.form~="batch" or bin~=item.kind then return false,"같은 재료의 손질 묶음을 넣으세요" end
        local space=self.c.binCap-self.bins[bin]-self:reserved(bin)
        if space<=0 then return false,"바스켓이 가득 찼어요" end
        local n=math.min(space,item.count)
        self.bins[bin]+=n
        item.count-=n
        if item.count>0 then self.places[h.source]=item end
        return true
    end
    if key:match("^Hot_") then
        if item.form~="piece" then return false,"바스켓에서 한 개씩 꺼내세요" end
        if not other then
            local def=self.catalog.ingredient(item.kind)
            if not (def and def.seconds) and not item.layers then return false,"구운 빵 위에 올리세요" end
            self:resume(item,now)
            item.flipToken=self.revision+1
            self.places[key]=item
            return true
        end
        if other.kind~=self.layers[1] or item.layers or self:status(other,now)~="Ready" then
            return false,"양면을 구운 아래 빵 위에 쌓으세요"
        end
        local nextLayer=(other.layers or 1)+1
        if item.kind~=self.layers[nextLayer] then
            return false,"다음 재료는 "..self.c.label[self.layers[nextLayer]].."예요"
        end
        if self:status(item,now)~="Ready" then return false,"재료 양면을 알맞게 구워 주세요" end
        self.rules.stop(other,now)
        other.layers=nextLayer
        if nextLayer==#self.layers then other.kind="Toast";other.form="toast" end
        return true
    end
    if other then return false,"이미 한 개가 놓여 있어요" end
    if key=="Prep" and item.form=="raw" then
        item.form="unprepped"
    elseif key:match("^Rack_") and item.form=="toast" then
        -- Each landing is a separate, capacity-one physical spot.
    elseif key=="Wrap" and item.form=="toast" and h.source:match("^Rack_") then
        item.kind="Parcel";item.form="parcel"
    elseif key=="Guest" and item.form=="parcel" then
        self.served+=1
        return true,"주문 전달 완료"
    else
        return false,"이 물건을 놓을 수 없는 자리예요"
    end
    self.places[key]=item
    return true
end

function Counter:dispatch(uid,op,key,token,now)
    local ok,msg=false,nil
    if op=="take" then ok,msg=self:take(uid,key,token,now)
    elseif op=="drop" or op=="discard" or op=="cancel" then
        local h=self.hands[uid]
        if not h or h.token~=token then return false,"지난 입력이에요" end
        if op=="drop" then ok,msg=self:place(uid,key,now)
        elseif op=="discard" then ok=true end
        self:release(uid,not ok,now)
        self.revision+=1
        if ok and key=="Guest" and op=="drop" and self.events then
            self.events.emit("OrderServed",self.revision,now,{orderId=self.served,itemId=h.item.id})
        end
        return ok,msg
    elseif op=="enter" and not self.modes[uid] then
        self.modes[uid]=true;ok=true
    elseif op=="exit" then
        self:release(uid,true,now);self.modes[uid]=nil;ok=true
    elseif op=="flip" and self.modes[uid] and self:available(key) then
        local item=self.places[key]
        if not key:match("^Hot_") or not item or not item.since or self.hands[uid] then
            return false,"불판에서 굽는 재료를 가리키세요"
        end
        if token~=item.flipToken then return false,"이미 옮기거나 뒤집은 재료예요" end
        self.rules.stop(item,now);item.side=3-item.side;item.since=now
        item.flipToken=self.revision+1;ok=true
    elseif op=="upgrade" and not self.modes[uid] then
        local cost=self.c.upgradeAt[self.level]
        if not cost then return false,"최대 크기예요" end
        if self.served<cost then return false,"누적 "..cost.."개를 전달하면 확장할 수 있어요" end
        self.level+=1;ok=true
    end
    if ok then self.revision+=1 end
    return ok,msg
end

function Counter:snapshot()
    -- RemoteEvent serializes once at send. String keys also support negative Studio player IDs.
    return {bins=self.bins,places=self.places,hands=self.hands,modes=self.modes,locks=self.locks,
        level=self.level,served=self.served,revision=self.revision,layers=self.layers}
end
return Counter
