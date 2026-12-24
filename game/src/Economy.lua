-- The client reads the catalog. Only the server computes participation and awards.
local E={}
E.order={"grill","basket","carry"}
E.catalog={
    grill={name="불판",unit="칸",sizes={6,8,12},prices={60,180},hint="첫 납품 후 한 단계 확장 · 최대 12칸"},
    basket={name="재료통",unit="개",sizes={12,16,24},prices={30,100},hint="재료별 최대 보관량 · 시작 재고는 8개"},
    carry={name="운반",unit="개",sizes={8,12,16},prices={40,120},hint="냉장고에서 꺼내는 한 묶음의 수량"},
}
E.rate={10,14,20}
E.step={0,10,20,40}
E.winBonus=24
E.participation=6
E.testCoins=550
function E.size(key,tier)
    local a=E.catalog[key].sizes
    return a[math.clamp(tier or 1,1,#a)]
end
function E.new()
    return {active={},cleared={},stageCoins=0}
end
-- This hook only runs after a server-validated state transition. A reservation or
-- an undo never proves work. First heating, actual prep and successful delivery do.
function E.work(s,uid,op,key,held,source,oldPrep,oldBin,oldServed,lane,wasReady)
    local e=s.economy
    if s.difficulty==0 or not e then return end
    local served=s.served>oldServed
    local item=lane.places[key]
    local valid=served or (op=="flip" and wasReady)
    if op=="click" then
        local bin=key:match("^Bin_(%w+)$")
        valid=valid or (oldPrep=="RawBundle" and key=="Prep" and item and item.kind=="PrepJob")
            or (bin and oldBin and lane.bins[bin]>oldBin and held and held.kind=="PreparedBundle")
            or (held and source and source:match("^Bin_") and key:match("^Hot_") and item==held)
            or (held and key:match("^Board_") and item and item.layers and source~=key)
            or (held and held.kind~="Parcel" and key:match("^Pass_") and item and item.recipe)
    end
    if valid then e.active[uid]=true end
    if served and not e.cleared[s.stage] then
        e.cleared[s.stage]=true
        e.stageCoins+=E.step[s.stage]
    end
end
-- Integer split is deterministic across retries, including the remainder.
function E.split(pool,ids)
    local shares={}
    if #ids==0 then return shares end
    table.sort(ids)
    local each=math.floor(pool/#ids)
    for i,id in ipairs(ids) do shares[id]=each+(i<=pool%#ids and 1 or 0) end
    return shares
end
function E.plan(result,teams,left)
    local out={}
    if result.difficulty==0 then return out end
    for i,t in ipairs(result.teams) do
        local e=teams[i].economy
        local ids={}
        for _,p in ipairs(result.roster) do
            if p.side==i and e.active[p.id] and not left[p.id] then table.insert(ids,p.id) end
        end
        local sales=t.served*E.rate[result.difficulty]
        local stage=e.stageCoins
        local bonus=0
        if result.duel>0 and t.served>0 and result.forfeit==0 then
            bonus=E.participation+(i==result.winner and E.winBonus or 0)
        end
        local total=sales+stage+bonus
        local shares=E.split(total,ids)
        for _,p in ipairs(result.roster) do
            if p.side==i then
                out[p.id]=table.freeze({amount=shares[p.id] or 0,pool=total,sales=sales,stage=stage,bonus=bonus,
                    count=#ids,active=shares[p.id]~=nil,departed=left[p.id]==true,
                    victory=result.duel>0 and result.eligible and result.winner==i and result.forfeit==0,
                    delivered=t.served,highStage=t.stage,score=result.duel==0 and t.score or 0})
            end
        end
    end
    return table.freeze(out)
end
return E
