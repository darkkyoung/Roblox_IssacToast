-- Pure Luau. Only the server calls act/tick/leave in a live shift.
-- Positions and recipe IDs are public. Inventory, cooking and payouts live here.
local Supply=if script then require(script.Parent:WaitForChild("Supply")) else require("./Supply")
local Operations=if script then require(script.Parent:WaitForChild("Operations")) else require("./Operations")
local Economy=if script then require(script.Parent:WaitForChild("Economy")) else require("./Economy")
local G = {Supply=Supply,Operations=Operations,Economy=Economy}

G.ingredients = {"Bread", "Egg", "Ham", "Cheese", "Sauce", "Bacon", "Cabbage", "Pickle"}
G.names = {
    Bread="식빵", Egg="계란", Ham="햄", Cheese="치즈", Sauce="소스",
    Bacon="베이컨", Cabbage="양배추", Pickle="피클",
    Stack="조립 중", Toast="토스트", Parcel="포장 토스트",
}
G.times = {Bread=3, Egg=4, Ham=3, Bacon=3.5}
G.burn = 6  -- grace per side after cooking; moving food never resets this
G.warning = 3
G.startStock = Supply.initial
G.binCap = 12
G.duration = 180

local function menu(name, price, ...)
    local layers = {"Bread"}
    for _, kind in ipairs({...}) do table.insert(layers, kind) end
    table.insert(layers, "Sauce")
    table.insert(layers, "Bread")
    return {name=name, layers=layers, price=price}
end
G.recipes = {
    menu("햄치즈", 120, "Egg", "Ham", "Cheese"),
    menu("에그치즈", 100, "Egg", "Cheese"),
    menu("햄에그", 105, "Egg", "Ham"),
    menu("베이컨치즈", 115, "Bacon", "Cheese"),
    menu("에그샐러드", 125, "Egg", "Cabbage", "Pickle"),
    menu("피클베이컨", 135, "Bacon", "Cheese", "Pickle"),
    menu("햄 스페셜", 155, "Egg", "Ham", "Cheese", "Cabbage", "Pickle"),
    menu("더블미트", 175, "Egg", "Bacon", "Ham", "Cheese", "Cabbage"),
}

-- Recipe matching is informational until delivery.
G.maxLayers = 20
local function counts(layers)
    local result = {}
    for _, kind in ipairs(layers) do result[kind] = (result[kind] or 0) + 1 end
    return result
end
local needs = {}
for i, def in ipairs(G.recipes) do needs[i] = counts(def.layers) end

function G.layers(item, now)
    if item.layers then return item.layers, item.qualities end
    return {item.kind}, {(G.status(item,now))}
end

function G.match(layers,quality)
    for i,k in ipairs(layers) do
        if G.times[k] and quality[i]~="ready" then
            return nil,G.names[k]..(quality[i]=="burnt" and " 탄 상태" or " 덜 익음")
        end
    end
    if #layers<2 or layers[1]~="Bread" or layers[#layers]~="Bread" then
        return nil,"위아래 식빵 확인"
    end
    local actual=counts(layers)
    for i,recipe in ipairs(G.recipes) do
        if #recipe.layers==#layers then
            local matches=true
            for k,n in pairs(needs[i]) do
                if actual[k]~=n then matches=false;break end
            end
            if matches then return i end
        end
    end
    return nil,"재료 종류·수량 확인"
end

G.modes = {
    [0]={pool={1}, patience=1e9, gap={1e9,1e9}, max={1}, burn=6, wrong=0, miss=0},
    [1]={pool={1,2,3}, patience=75, gap={15,20}, max={2,3,4,5}, burn=6, wrong=50, miss=30},
    [2]={pool={1,4,2,5,3,6}, patience=45, gap={8,12}, max={3,4,5,7}, burn=5, wrong=80, miss=50},
    [3]={pool={7,6,8,5,1,4,3,2}, patience=20, gap={4,7}, max={4,6,8,10}, burn=4, wrong=120, miss=75},
}
local function roll(s,n)
    s.seed=(s.seed*48271)%2147483647
    return s.seed%n
end
function G.pressure(s,now)
    return (Operations.phase(s,now))
end
local function issue(s, now)
    local mode=G.modes[s.difficulty]
    s.issued+=1
    local id=s.issued
    local recipe=mode.pool[1+(id-1)%#mode.pool]
    local tier=math.max(0,s.difficulty-1)
    local pressure=G.pressure(s,now)
    local ramp=math.clamp((pressure-1)/4,0,1)
    if ramp>0 and roll(s,100)<ramp*48 then recipe=roll(s,2)==1 and 7 or 8 end
    local qty=1
    if id>1 and roll(s,100)<20*tier+ramp*22 then qty+=1+roll(s,math.max(1,tier)) end
    local deadline=now+math.max(Operations.minPatience,mode.patience/(1+.6*ramp))+Operations.extraPatience*(qty-1)
    local rider=roll(s,100)<15*tier+20*ramp
    Operations.observe(s,now)
    table.insert(s.orders,{id=id,recipe=recipe,created=now,expires=deadline,
        guest=rider and 4 or 1+(id-1)%3,left=qty,quantity=qty,rider=rider})
    s.metrics.issued+=1;s.metrics.maxQueue=math.max(s.metrics.maxQueue,#s.orders)
    local gap=mode.gap[1]+roll(s,mode.gap[2]-mode.gap[1]+1)
    gap/=pressure*(1+Operations.teamFactor*(s.players-1))
    -- Use a fixed schedule in battle, irrespective of either team's progress.
    -- Even ten longest-lived tickets must fit before ticket eleven arrives.
    if s.battle then gap=math.max(gap,(mode.patience+math.max(tier,1)*Operations.extraPatience)/s.capacity+.01) end
    s.arrival=now+math.max(Operations.minGap,gap)
end

local function counter()
    local lane={visualVersion=0,bins={},places={},locks={},supply=Supply.lane()}
    for _,kind in ipairs(G.ingredients) do lane.bins[kind]=G.startStock end
    return lane
end
-- Server profiles plug in at shift start. No purchases or permanent unlocks here.
function G.equipment(roster)
    local result={grill=1,basket=1,fridge=1,carry=1}
    for _,profile in ipairs(roster) do
        for key in pairs(result) do
            local value=profile[key]
            if type(value)=="number" and value%1==0 and value>result[key] then result[key]=value end
        end
    end
    return table.freeze(result)
end
function G.new(difficulty, now, playerCount, battle, seed, roster)
    local mode=assert(G.modes[difficulty],"Unknown shift difficulty")
    local n=math.clamp(math.floor(playerCount or 1),1,4)
    local s=counter()
    s.difficulty=difficulty
    if difficulty==0 then for _,k in ipairs(G.ingredients) do s.bins[k]=G.binCap end end
    s.reputation=100
    s.started=now
    s.battle=battle==true
    s.ends=s.battle and now+G.duration or nil
    s.seed=(seed or 12345)%2147483646+1
    s.players=n
    s.capacity=s.battle and 10 or mode.max[difficulty==0 and 1 or n]
    s.finished=false
    s.metrics=Operations.newMetrics(now)
    s.stage=1
    s.grade=""
    s.score,s.peak,s.served,s.missed,s.wrong,s.combo,s.bestCombo=0,0,0,0,0,0,0
    s.equipment=G.equipment(difficulty==0 and {} or roster or {})
    s.economy=Economy.new()
    s.binCap=Economy.size("basket",s.equipment.basket)
    s.bundle=Economy.size("carry",s.equipment.carry)
    s.level=math.clamp(s.equipment.grill,s.battle and 2 or 1,3)
    s.orders,s.hands,s.cooks,s.sources={},{},{},{}
    s.issued,s.serial,s.revision=0,0,0
    s.lanes,s.seats,s.mode,s.reserve={},{},{},{}
    for _=2,n do table.insert(s.lanes,counter()) end
    issue(s,now)
    return s
end

-- A chef holds a reservation on one physical counter. Other fields (including
-- order IDs, hands, score, item serials) belong to the team. Never yield in act.
function G.counter(s,i)
    if i==1 then return s end
    return assert(s.lanes[i-1])
end
local function work(s,uid)
    local lane=G.counter(s,s.seats[uid] or 1)
    if lane==s then return s end
    return setmetatable({},{
        __index=function(_,k)
            if k=="_team" then return s end
            if k=="places" or k=="locks" or k=="bins" or k=="supply" then return lane[k] end
            return s[k]
        end,
        __newindex=function(_,k,v)
            s[k]=v
        end,
    })
end
function G.seat(s,uid,i)
    if (s.hands[uid] and not Supply.hand(s.hands[uid])) or s.cooks[uid] or i<1 or i>s.players or i%1~=0 then return false end
    s.seats[uid]=i
    return true
end

-- Item.uid remains stable. Item.id is the public version for compare-and-set
-- on contested slots. A flip or move changes that version, not the heat.
local function touch(s, item)
    s.serial += 1
    item.id = s.serial
    item.uid = item.uid or item.id
end
local function fresh(s, kind)
    local item = {kind=kind}
    if G.times[kind] then
        item.burn = G.modes[s.difficulty].burn
        item.side = 1
        item.heat = {0, 0}
    end
    touch(s, item)
    return item
end

function G.status(item, now)
    local aim = item and G.times[item.kind]
    if not aim then return "cold", 0, 0 end
    local elapsed = item.since and math.max(0, now - item.since) or 0
    local a = item.heat[item.side] + elapsed
    local b = item.heat[3 - item.side]
    if item.charred or math.max(a,b) >= aim + (item.burn or G.burn) then return "burnt", a, b end
    if math.min(a,b) >= aim then return "ready", a, b end
    if a >= aim then return "flip", a, b end
    return "raw", a, b
end
local function cool(item, now)
    if item.since then
        item.heat[item.side] += math.max(0, now - item.since)
        item.since = nil
    end
end

local stations = {Prep="prep", Waste="waste"}
for _, kind in ipairs(G.ingredients) do stations["Bin_"..kind] = "bin" end
for i=1,12 do stations["Hot_"..i] = "hot" end
for i=1,2 do
    stations["Board_"..i] = "board"
    stations["Pass_"..i] = "pass"
end
for i=1,10 do stations["Guest_"..i] = "guest" end

function G.active(s, key)
    if stations[key] == nil then return false end
    local slot=tonumber(key:match("^Hot_(%d+)$"))
    if not slot then return true end
    if slot>8 then return s.level>=3 end
    return s.level>=2 or slot%4~=0
end

-- Reserve the origin of an item until the move commits. A disconnect,
-- cancel or early exit can always restore that item without displacing food.
local function release(s, uid, now, restore)
    local item = s.hands[uid]
    if not item then return end
    if Supply.hand(item) then Supply.release(s,uid,item,restore);return end
    local source = s.sources[uid]
    local station = stations[source]
    s.hands[uid], s.sources[uid] = nil, nil
    if station == "bin" then
        if restore then s.bins[item.kind] += 1 end
    else
        s.locks[source] = nil
        if restore then
            if station == "hot" then item.since = now end
            touch(s, item)
            s.places[source] = item
        end
    end
end

function G.leave(s, uid, now)
    release(work(s,uid), uid, now, true)
    G.counter(s,s.seats[uid] or 1).visualVersion+=1
    s.cooks[uid],s.mode[uid] = nil,nil
    s.revision += 1
end

local function finish(s,now,reason)
    -- A delivery can end the shift through a lane proxy. Resolve lane 1
    -- against the real team before returning reservations to all counters.
    s=s._team or s
    Operations.observe(s,math.max(now,s.started))
    local value=s.served/math.max(1,s.served+s.missed+s.wrong)
    s.grade=value>=.95 and "S" or value>=.8 and "A" or value>=.6 and "B" or value>0 and "C" or "D"
    s.finished=true
    s.closed=math.max(now,s.started)
    s.endReason=reason or "manual"
    local _,stage=Operations.phase(s,s.closed);s.stage=stage
    for uid in pairs(s.hands) do release(work(s,uid),uid,now,true) end
    s.cooks,s.mode={},{}
    s.revision+=1
end

local function reputation(s,delta,t)
    if s.difficulty==0 or s.battle then return end
    s.reputation=math.clamp(s.reputation+delta,0,100)
    if s.reputation==0 then s.forced=true;finish(s,t,"reputation") end
end

local function tickCounter(s,i,at)
    local lane=G.counter(s,i)
    local changed=false
    for key,item in pairs(lane.places) do
        if key:match("^Hot_") and not item.charred and G.status(item,at)=="burnt" then
            item.charred=true
            changed=true
        end
    end
    if Supply.advance(lane,at,touch,s) then changed=true end
    if changed then lane.visualVersion+=1 end
    return changed
end
function G.tick(s,now)
    if s.finished then return false end
    local at=math.min(now,s.ends or now)
    local changed=false
    for i=1,s.players do if tickCounter(s,i,at) then changed=true end end
    if s.difficulty>0 then
        -- A later, smaller order may expire before the first order.
        while true do
            local expires,index=math.huge,nil
            for i,o in ipairs(s.orders) do
                if o.expires<expires then expires,index=o.expires,i end
            end
            local arrives=#s.orders<s.capacity and s.arrival or math.huge
            if expires<=math.min(arrives,at) then
                Operations.observe(s,expires)
                local o=table.remove(s.orders,index)
                s.missed+=1;s.metrics.missed+=1
                s.combo=0
                s.score-=G.modes[s.difficulty].miss
                s.lastMiss=o.id
                reputation(s,-5,expires)
                if s.finished then return true end
                s.arrival=math.max(expires,s.arrival)
            elseif arrives<=at and arrives<(s.ends or math.huge) then
                issue(s,arrives)
            else break end
            changed=true
        end
        if s.ends and now>=s.ends then finish(s,s.ends,"battle");changed=true end
    end
    Operations.observe(s,math.min(at,s.closed or at))
    local _,stage=Operations.phase(s,at)
    if stage~=s.stage then s.stage=stage;changed=true end
    if changed then s.revision+=1 end
    return changed
end
function G.finish(s,now,reason)
    if s.finished or s.difficulty==0 then return false end
    G.tick(s,now)
    if not s.finished then finish(s,now,reason) end
    return true
end

local function take(s, uid, key, now)
    local item = s.places[key]
    if not item then
        if stations[key] == "board" then return false, "구운 식빵을 올려 주세요" end
        if stations[key] == "pass" then return false, "완성한 토스트를 올려 포장하세요" end
        return false, "재료를 먼저 선택하세요"
    end
    cool(item, now)
    s.places[key] = nil
    s.locks[key] = uid
    s.hands[uid], s.sources[uid] = item, key
    touch(s, item)
    return true
end

local function selectBin(s, uid, key, now)
    local kind = string.sub(key, 5)
    local prev = s.sources[uid]
    if prev and stations[prev] ~= "bin" then
        return false, "들고 있는 음식을 놓거나 원위치하세요"
    end
    if s.bins[kind] < 1 then return false, "민트색 냉장고에서 재료를 가져오세요" end
    release(s, uid, now, true)
    s.bins[kind] -= 1
    s.hands[uid], s.sources[uid] = fresh(s, kind), key
    return true
end

local function assemble(s, key, item, now)
    local base = s.places[key]
    if item.kind == "Parcel" then return false, "포장한 토스트는 손님에게 전달하세요" end
    if not base then
        s.places[key]=item
        touch(s,item)
        return true
    end
    local a,qa=G.layers(base,now)
    local b,qb=G.layers(item,now)
    if #a+#b>G.maxLayers then return false,"한 도마에 최대 "..G.maxLayers.."층까지 올릴 수 있어요" end
    local layers,quality=table.clone(a),table.clone(qa)
    for i,k in ipairs(b) do
        table.insert(layers,k)
        table.insert(quality,qb[i])
    end
    local result={uid=base.uid,layers=layers,qualities=quality}
    result.kind=layers[1]=="Bread" and layers[#layers]=="Bread" and "Toast" or "Stack"
    result.recipe=G.match(layers,quality)
    touch(s,result)
    s.places[key]=result
    return true
end

local function drop(s, uid, key, now)
    local item, dest = s.hands[uid], stations[key]
    local message
    if dest == "board" then
        local ok,msg=assemble(s,key,item,now)
        if not ok then return false,msg end
    elseif s.places[key] then
        return false, "비어 있는 자리를 선택하세요"
    elseif dest == "hot" then
        if G.status(item,now)=="burnt" then return false,"탄 재료는 다시 구울 수 없어요" end
        if not G.times[item.kind] then return false,"도마 위에서 조립하세요" end
        item.since=now
        touch(s,item)
        s.places[key]=item
    elseif dest == "pass" then
        if item.kind~="Parcel" then
            local layers,q=G.layers(item,now)
            item={uid=item.uid,kind="Parcel",layers=layers,qualities=q,recipe=G.match(layers,q)}
            message="포장 완료! 다시 집어 손님에게 전달하세요"
        end
        touch(s,item)
        s.places[key]=item
    else
        return false, "이곳에는 놓을 수 없어요"
    end
    release(s, uid, now, false)
    return true, message
end

local function serve(s, uid, order, index, now)
    local item = s.hands[uid]
    if not order then return false, "이미 마감된 주문이에요" end
    if not item or item.kind ~= "Parcel" then return false, "포장한 토스트를 먼저 집으세요" end
    local recipe,reason=G.match(item.layers,item.qualities)
    release(s,uid,now,false)
    if recipe~=order.recipe then
        local penalty=G.modes[s.difficulty].wrong
        s.combo=0
        s.wrong+=1;s.metrics.wrong+=1
        s.score-=penalty
        reputation(s,-8,now)
        return true,(reason or "주문 메뉴 불일치")..(penalty>0 and "  ·  −"..penalty.."점" or "  ·  다시 만들어 보세요")
    end
    Operations.observe(s,now)
    order.left-=1
    Operations.delivered(s.metrics,order,now)
    if order.left==0 then table.remove(s.orders,index) end
    reputation(s,2,now)
    s.served += 1
    s.combo += 1
    s.bestCombo = math.max(s.bestCombo, s.combo)
    local speed = math.floor(20 * math.clamp((order.expires - now) / (order.expires - order.created), 0, 1))
    local points = G.recipes[order.recipe].price + speed + math.min(50, 5 * (s.combo - 1))
    s.score += points
    s.peak=math.max(s.peak,s.score)
    if s.difficulty == 0 then
        finish(s, now,"tutorial")
        return true, "첫 주문 완료!"
    end
    if not s.battle and #s.orders<s.capacity and (#s.orders==0 or s.arrival<=now) then issue(s,now) end
    local expanded=math.min(3,s.equipment.grill+1)
    if s.served==1 and s.level<expanded then
        s.level=expanded
        return true, "+"..points.."점  ·  불판 "..Economy.size("grill",s.level).."칸으로 확장!"
    end
    return true, "+"..points.."점  ·  "..s.combo.."연속 성공!"
end

local function stationAction(s, uid, op, key, now, expected)
    local dest = stations[key]
    if not dest then return false, "작업할 곳을 선택하세요" end
    if not G.active(s, key) then return false, "첫 주문을 전달하면 열려요" end
    if s.cooks[uid] then
        if dest == "guest" then return false, "조리대를 나가 손님에게 전달하세요" end
    elseif dest ~= "pass" and dest ~= "guest" and dest ~= "prep" then
        return false, "먼저 조리 모드로 들어가세요"
    end

    local at = s.places[key]
    local index = dest == "guest" and tonumber(string.sub(key, 7)) or nil
    local target = index and s.orders[index] or at
    if expected ~= nil and expected ~= (target and target.id or -1) then
        return false, "이미 처리된 작업이에요"
    end
    if s.locks[key] and s.locks[key] ~= uid then
        return false, "다른 요리사가 사용 중이에요"
    end

    if op == "clear" then
        if not s.cooks[uid] or s.hands[uid] or not at then return false, "버릴 음식을 선택하세요" end
        s.places[key] = nil
        return true, "폐기했어요"
    elseif op == "flip" then
        if s.hands[uid] then return false, "재료를 내려놓고 뒤집으세요" end
        if dest ~= "hot" or not at then return false, "굽고 있는 재료를 가리키세요" end
        if G.status(at, now) == "burnt" then return false, "탄 재료는 버려 주세요" end
        cool(at, now)
        at.side = 3 - at.side
        at.since = now
        touch(s, at)
        return true
    end

    if dest == "guest" then return serve(s, uid, target, index, now) end
    if dest == "waste" then
        if not s.hands[uid] then return false, "버릴 음식을 집어 주세요" end
        release(s, uid, now, false)
        return true, "폐기했어요"
    end
    if s.sources[uid] == key then
        release(s, uid, now, true)
        return true
    end
    if dest == "bin" then return selectBin(s, uid, key, now) end
    if s.hands[uid] then return drop(s, uid, key, now) end
    return take(s, uid, key, now)
end

local function dispatch(s, uid, op, key, now, expected)
    if op == "enter" then
        if s.cooks[uid] then return false end
        if key~="" and key~="Prep" and key~="Fridge" then return false end
        local item=s.hands[uid]
        if key=="Fridge" and item then return false,"먼저 손에 든 묶음을 보관하거나 사용하세요" end
        if key=="Prep" and item and item.kind~="RawBundle" then return false,"손질 전 재료만 올릴 수 있어요" end
        s.mode[uid]=key~="" and key or nil
        s.cooks[uid] = true
        return true
    elseif op == "exit" then
        if not s.cooks[uid] then return false end
        if s.hands[uid] and not Supply.hand(s.hands[uid]) and s.hands[uid].kind ~= "Parcel" then release(s, uid, now, true) end
        s.cooks[uid],s.mode[uid] = nil,nil
        return true
    elseif op == "cancel" or op == "discard" then
        if not s.hands[uid] then return false, "집은 음식이 없어요" end
        local bundle=Supply.hand(s.hands[uid])
        release(s, uid, now, op == "cancel")
        if bundle and op=="cancel" then return true,"냉장고로 돌려보냈어요" end
        return true, op == "cancel" and "제자리에 놓았어요" or "폐기했어요"
    elseif op == "click" or op == "flip" or op == "clear" then
        if s.mode[uid] or key=="Prep" or key:match("^Cold_") or Supply.hand(s.hands[uid]) then
            return Supply.action(s,uid,op,key,now,expected,touch,s.binCap)
        end
        return stationAction(s, uid, op, key, now, expected)
    end
    return false, "지원하지 않는 동작이에요"
end

function G.act(s, uid, op, key, now, expected)
    if type(uid) ~= "string" or uid == "" then return false end
    G.tick(s, now)
    if s.finished then return false, "영업이 끝났어요" end
    local lane=G.counter(s,s.seats[uid] or 1)
    local oldPrep=lane.places.Prep
    local oldPrepKind=oldPrep and oldPrep.kind
    local kind=key:match("^Bin_(.+)$")
    local oldBin=kind and lane.bins[kind]
    local oldHand=s.hands[uid]
    local source,served=s.sources[uid],s.served
    local wasReady=op=="flip" and lane.places[key] and G.status(lane.places[key],now)=="flip"
    local ok, msg = dispatch(work(s,uid), uid, op, key, now, expected)
    if ok then
        Economy.work(s,uid,op,key,oldHand,source,oldPrepKind,oldBin,served,lane,wasReady)
        if op=="click" or op=="flip" then s.metrics.actions+=1 end
        local prep=lane.places.Prep
        if prep and prep.kind=="PrepJob" and oldPrepKind~="PrepJob" then s.metrics.prepStarts+=1 end
        if oldBin and lane.bins[kind]>oldBin and oldHand and oldHand.kind=="PreparedBundle" then s.metrics.refills+=1 end
        if op=="click" and not oldHand and s.hands[uid] and s.hands[uid].kind=="Parcel" and key:match("^Pass_") then s.metrics.transfers+=1 end
        s.revision += 1
        G.counter(s,s.seats[uid] or 1).visualVersion+=1
    end
    return ok, msg
end

return G
