-- Drag transactions and ordinary carry use independent state. No yield during a transaction.
local Counter={}
Counter.__index=Counter
function Counter.new(c,catalog,rules,events)
    local self=setmetatable({c=c,catalog=catalog,rules=rules,events=events,bins={},places={},hands={},modes={},locks={},cargo={},selected={},serial=0,revision=0,served=0,level=1},Counter)
    for _,k in ipairs(c.ingredients) do self.bins[k]=c.initial[k] end
    local recipe=catalog.recipe("ham_cheese")
    self.layers={recipe.edge}
    for _,k in ipairs(recipe.guide) do for _=1,recipe.ingredients[k] do table.insert(self.layers,k) end end
    table.insert(self.layers,recipe.edge)
    return self
end
function Counter:item(kind,form)
    self.serial+=1
    return {id=self.serial,kind=kind,form=form or "piece",heat={0,0},side=1}
end
function Counter:status(item,now)
    local def=self.catalog.ingredient(item.kind)
    if not def or not def.seconds or item.layers then return "Ready" end
    return self.rules.evaluate(item,now,def,self.c.heat)
end
function Counter:resume(item,now)
    local def=self.catalog.ingredient(item.kind)
    if item.form=="piece" and not item.layers and def and def.seconds then item.since=now end
end
function Counter:available(key)
    if type(key)~="string" then return false end
    local hot=tonumber(key:match("^Hot_(%d+)$"))
    local rack=tonumber(key:match("^Rack_(%d+)$"))
    if hot then return hot>=1 and hot<=self.c.capacity[self.level] end
    if rack then return rack>=1 and rack<=self.c.traySize end
    local bin=key:match("^Bin_(%w+)$") or key:match("^Raw_(%w+)$")
    return (bin and self.bins[bin]~=nil) or self.c.tip[key]~=nil
end
function Counter:canTouch(uid,key)
    if not self:available(key) then return false end
    if not self.modes[uid] then return not key:match("^Hot_") end
    return key:match("^Bin_") or key:match("^Rack_") or key:match("^Hot_") or key=="Waste"
end
function Counter:reserved(bin)
    local count=0
    for _,h in pairs(self.hands) do if h.source=="Bin_"..bin then count+=1 end end
    return count
end
function Counter:acquire(uid,key,now,drag)
    if not self:canTouch(uid,key) then return nil,"이 모드에서는 사용할 수 없어요" end
    local raw=key:match("^Raw_(%w+)$")
    local bin=key:match("^Bin_(%w+)$")
    if raw then return self:item(raw,"raw") end
    if bin then
        if self.bins[bin]<=0 then return nil,"빈 바스켓이에요" end
        self.bins[bin]-=1
        return self:item(bin)
    end
    if self.locks[key] then return nil,"다른 사람이 이동 중이에요" end
    local item=self.places[key]
    if not item then return nil,"비어 있어요" end
    if item.prepAt then return nil,"손질 중이에요" end
    self.rules.stop(item,now)
    self.places[key]=nil
    if drag then self.locks[key]=uid end
    return item
end
function Counter:take(uid,key,token,now)
    if not self.modes[uid] or self.hands[uid] then return false,"조리 모드에서 한 개씩 이동하세요" end
    local item,msg=self:acquire(uid,key,now,true)
    if not item then return false,msg end
    self.hands[uid]={item=item,source=key,token=token}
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
            if src:match("^Hot_") then self:resume(h.item,now);h.item.flipToken=self.revision+1 end
        end
    elseif restore then
        local bin=src:match("^Bin_(%w+)$")
        if bin then self.bins[bin]+=1 end
    end
end
function Counter:finishPrep(now)
    local item=self.places.Prep
    if not item or not item.prepAt or now<item.prepAt then return false end
    item.prepAt=nil;item.form="batch";item.count=self.c.batch
    self.revision+=1
    return true
end
function Counter:canStack(base,item,now)
    if not base or base.kind~=self.layers[1] or item.form~="piece" or item.layers then return false end
    local nextLayer=(base.layers or 1)+1
    return self.layers[nextLayer]==item.kind and self:status(base,now)=="Ready" and self:status(item,now)=="Ready"
end
function Counter:stack(base,item,now)
    self.rules.stop(base,now)
    base.layers=(base.layers or 1)+1
    if base.layers==#self.layers then base.kind="Toast";base.form="toast" end
end
-- Return ok, explanation, keep item (partial refill).
function Counter:placeItem(uid,key,item,now,source)
    if not self:canTouch(uid,key) then return false,"놓을 자리를 선택하세요" end
    if source==key then return false,"제자리에 놓았어요" end
    if self.locks[key] then return false,"다른 사람이 이동 중인 자리예요" end
    if key=="Waste" then return true end
    local other=self.places[key]
    local bin=key:match("^Bin_(%w+)$")
    if bin then
        local fresh=item.form=="piece" and not item.layers and item.heat[1]==0 and item.heat[2]==0 and not item.since
        if bin~=item.kind or (item.form~="batch" and not fresh) then return false,"같은 재료만 보충하세요" end
        local space=self.c.binCap-self.bins[bin]-self:reserved(bin)
        if space<=0 then return false,"바스켓이 가득 찼어요" end
        local n=math.min(space,item.count or 1)
        self.bins[bin]+=n
        if item.form=="batch" then item.count-=n;return true,nil,item.count>0 end
        return true
    end
    local hot=key:match("^Hot_")
    local rack=key:match("^Rack_")
    if hot or rack then
        if other then
            if not self:canStack(other,item,now) then return false,"이미 물품이 있거나 조합이 맞지 않아요" end
            self:stack(other,item,now);return true
        end
        if hot then
            if item.form~="piece" and not item.layers then return false,"불판에 올릴 재료가 아니에요" end
            local def=self.catalog.ingredient(item.kind)
            if not (def and def.seconds) and not item.layers then return false,"작업대 또는 구운 빵 위에 놓으세요" end
            self:resume(item,now);item.flipToken=self.revision+1
        else
            self.rules.stop(item,now)
        end
        self.places[key]=item;return true
    end
    if other then return false,"이미 물품이 놓여 있어요" end
    if key=="Prep" and item.form=="raw" then item.form="unprepped"
    elseif key=="Wrap" and item.form=="toast" then item.kind="Parcel";item.form="parcel"
    elseif key=="Guest" and item.form=="parcel" then self.served+=1;return true,"주문 전달 완료"
    else return false,"이 물품을 놓을 수 없는 자리예요" end
    self.places[key]=item
    return true
end
function Counter:place(uid,key,now)
    local h=self.hands[uid]
    if not h then return false,"잡은 물품이 없어요" end
    local ok,msg,keep=self:placeItem(uid,key,h.item,now,h.source)
    if keep then self:release(uid,true,now);return true,msg end
    return ok,msg
end
function Counter:bag(uid)
    if not self.cargo[uid] then self.cargo[uid]={};self.selected[uid]=0 end
    return self.cargo[uid]
end
function Counter:removeCargo(uid,index)
    local bag=self:bag(uid)
    table.remove(bag,index)
    self.selected[uid]=math.min(index,#bag)
end
function Counter:interact(uid,key,now)
    if self.modes[uid] or not self:canTouch(uid,key) then return false,"일반 모드에서 사용하세요" end
    local bag=self:bag(uid)
    local i=self.selected[uid] or 0
    local item=bag[i]
    local other=self.places[key]
    if key=="Prep" and other and other.form=="unprepped" then
        if other.prepAt then return false,"손질 중이에요" end
        other.prepAt=now+self.c.prepSeconds;return true,"손질 시작"
    end
    local bin=key:match("^Bin_(%w+)$")
    local raw=key:match("^Raw_")
    local deposit=item and not raw and (key=="Guest" or key=="Waste" or
        (bin and item.kind==bin and item.form=="batch") or
        (not bin and not other) or (key:match("^Rack_") and self:canStack(other,item,now)))
    if deposit then
        local ok,msg,keep=self:placeItem(uid,key,item,now,nil)
        if ok and not keep then self:removeCargo(uid,i) end
        if ok and key=="Guest" and self.events then self.events.emit("OrderServed",self.revision+1,now,{orderId=self.served,itemId=item.id}) end
        return ok,msg
    end
    if #bag>=self.c.carryCap then return false,"운반 슬롯이 가득 찼어요" end
    local got,msg=self:acquire(uid,key,now,false)
    if not got then return false,msg end
    table.insert(bag,got);self.selected[uid]=#bag
    return true
end
function Counter:dispatch(uid,op,key,token,now)
    local ok,msg=false,nil
    if op=="interact" then ok,msg=self:interact(uid,key,now)
    elseif op=="select" and not self.modes[uid] then
        local bag=self:bag(uid)
        if token>=1 and token<=#bag then self.selected[uid]=token;ok=true end
    elseif op=="discardCargo" and not self.modes[uid] then
        local bag=self:bag(uid);local i=self.selected[uid] or 0
        if bag[i] then self:removeCargo(uid,i);ok=true end
    elseif op=="take" then ok,msg=self:take(uid,key,token,now)
    elseif op=="drop" or op=="discard" or op=="cancel" then
        local h=self.hands[uid]
        if not h or h.token~=token then return false,"지난 입력이에요" end
        if op=="drop" then ok,msg=self:place(uid,key,now)
        elseif op=="discard" then ok=true end
        self:release(uid,not ok,now)
        self.revision+=1
        return ok,msg
    elseif op=="enter" and not self.modes[uid] then self.modes[uid]=true;ok=true
    elseif op=="exit" or op=="reset" then
        self:release(uid,true,now);self.modes[uid]=nil
        if op=="reset" then self.cargo[uid]=nil;self.selected[uid]=nil end
        ok=true
    elseif op=="flip" and self.modes[uid] and self:available(key) then
        local item=self.places[key]
        if not key:match("^Hot_") or not item or not item.since or self.hands[uid] then return false,"굽는 재료를 가리키세요" end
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
    return {bins=self.bins,places=self.places,hands=self.hands,modes=self.modes,locks=self.locks,cargo=self.cargo,selected=self.selected,level=self.level,served=self.served,revision=self.revision,layers=self.layers}
end
return Counter
