-- Pure state machine. Slot versions change on every transition, including replenishment.
local P={initial=8,units=8,cooldown=1.4}
P.process={
    Bread={0,"포장 식빵","바로 보충"},
    Egg={2.2,"껍데기 깨기","계란 풀기","Whisk"},
    Ham={1.8,"포장 벗기기","햄 썰기","Knife"},
    Cheese={1.2,"포장 벗기기","한 장씩 분리"},
    Sauce={1.3,"뚜껑 열기","소스 담기"},
    Bacon={1.7,"포장 벗기기","베이컨 썰기","Knife"},
    Cabbage={2.5,"심 제거","채 썰기","Knife"},
    Pickle={1.6,"병 열기","피클 썰기","Knife"},
}
function P.lane()
    return {shelves={},versions={}}
end
function P.hand(item)
    return item and (item.kind=="RawBundle" or item.kind=="PreparedBundle")
end
function P.version(s,key)
    local k=key:match("^Cold_(%w+)$")
    if k then return s.supply.versions[k] or -1 end
    local at=s.places[key]
    return at and at.id or -1
end
function P.advance(lane,at,touch,s)
    local changed=false
    for k,t in pairs(lane.supply.shelves) do
        if at>=t then
            lane.supply.shelves[k]=nil
            s.serial+=1
            lane.supply.versions[k]=s.serial
            changed=true
        end
    end
    local item=lane.places.Prep
    if item and item.kind=="PrepJob" and at>=item.readyAt then
        item.kind="PreparedBundle"
        item.readyAt,item.started=nil,nil
        touch(s,item)
        changed=true
    end
    return changed
end
local function putHand(s,uid,item,touch)
    touch(s,item)
    s.sources[uid]="Supply"
    s.hands[uid]=item
end
function P.release(s,uid,item,restore)
    -- Team reserve is consumed before a new pack can be dispensed. Raw ingredients
    -- are free and return to the self-replenishing shelf on cancel.
    if restore and item.kind=="PreparedBundle" then
        local k=item.ingredient
        s.reserve[k]=(s.reserve[k] or 0)+item.units
    end
    s.hands[uid],s.sources[uid]=nil,nil
end
local function withdraw(s,uid,k,t,touch)
    if not P.process[k] or s.mode[uid]~="Fridge" or s.hands[uid] then return false,"냉장고에서 한 묶음씩 꺼내세요" end
    local p=s.supply
    if p.shelves[k] then return false,"선반을 채우는 중이에요" end
    local units=s.bundle or P.units
    local stored=math.min(s.reserve[k] or 0,units)
    if stored>0 then s.reserve[k]-=stored end
    local ready=stored>0 or P.process[k][1]==0
    local item={kind=ready and "PreparedBundle" or "RawBundle",ingredient=k,units=stored>0 and stored or units}
    putHand(s,uid,item,touch)
    p.shelves[k]=t+P.cooldown
    p.versions[k]=item.id
    s.cooks[uid],s.mode[uid]=nil,nil
    return true,ready and "보충 준비 완료  ·  불판으로 가세요" or "민트색 도마에서 손질하세요"
end
local function board(s,uid,t,touch)
    local held,job=s.hands[uid],s.places.Prep
    if s.mode[uid]~="Prep" then
        if held and held.kind~="RawBundle" then return false,"손질 전 묶음만 올릴 수 있어요" end
        s.mode[uid]="Prep"
        if not held then return true end
    end
    if held then
        if held.kind~="RawBundle" or job then return false,"도마에 자리가 없어요" end
        s.hands[uid],s.sources[uid]=nil,nil
        s.places.Prep=held
        touch(s,held)
        return true,"재료를 한 번 눌러 손질하세요"
    end
    if not job then return false,"민트색 냉장고에서 먼저 재료를 꺼내세요" end
    if job.kind=="RawBundle" then
        job.kind="PrepJob"
        job.started=t
        job.readyAt=t+P.process[job.ingredient][1]
        touch(s,job)
        return true
    end
    if job.kind=="PrepJob" then return false,"손질이 끝나면 집을 수 있어요" end
    s.places.Prep=nil
    putHand(s,uid,job,touch)
    s.mode[uid]=nil
    return true,"불판 위쪽에서 같은 재료통을 클릭하세요"
end
local function fill(s,uid,key,item,touch,cap)
    local k=item.ingredient
    if item.kind~="PreparedBundle" then return false,"먼저 민트색 도마에서 손질하세요" end
    if key~="Bin_"..k then return false,"같은 종류의 재료통을 선택하세요" end
    local free=cap-s.bins[k]
    for player,source in pairs(s.sources) do
        if source==key and (s.seats[player] or 1)==(s.seats[uid] or 1) then free-=1 end
    end
    if free<=0 then return false,"빈자리가 없어요  ·  남은 양은 보관할 수 있어요" end
    local n=math.min(free,item.units)
    s.bins[k]+=n
    item.units-=n
    if item.units==0 then P.release(s,uid,item,false) else touch(s,item) end
    return true,"+"..n.." 보충  ·  "..s.bins[k].." / "..cap..(item.units>0 and "  ·  남은 "..item.units.."개는 보관 가능" or "")
end
function P.action(s,uid,op,key,t,expected,touch,cap)
    if not s.cooks[uid] or op~="click" then return false,"시설에 들어가서 클릭하세요" end
    if expected~=nil and expected~=P.version(s,key) then return false,"이미 처리된 작업이에요" end
    if s.mode[uid]=="Fridge" then return withdraw(s,uid,key:match("^Cold_(%w+)$"),t,touch) end
    if key=="Prep" then return board(s,uid,t,touch) end
    if s.mode[uid]=="Prep" then return false,"도마 위 재료를 클릭하세요" end
    local held=s.hands[uid]
    if P.hand(held) then
        if key=="Waste" then P.release(s,uid,held,false);return true,"묶음을 폐기했어요" end
        return fill(s,uid,key,held,touch,cap)
    end
    return false
end
return P
