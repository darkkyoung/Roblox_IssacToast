-- Pure guidance and ticket text. Never changes a cooking decision.
local C={}
function C.list(G,recipe,sep)
    local names={}
    for _,k in ipairs(G.recipes[recipe].layers) do table.insert(names,G.names[k]) end
    return table.concat(names,sep or " · ")
end
function C.title(G,item)
    if G.Supply.hand(item) then return G.names[item.ingredient].." ×"..item.units end
    if item.recipe then return G.recipes[item.recipe].name..(item.kind=="Parcel" and " 포장" or "") end
    if item.layers then return (item.kind=="Parcel" and "포장" or "조립").." "..#item.layers.."층" end
    return G.names[item.kind] or ""
end
function C.hint(G,s,uid,now)
    local item=s.hands[uid]
    if s.mode[uid]=="Fridge" then return nil,"재료를 클릭  ·  보관한 묶음이 먼저 나와요" end
    local job=s.places.Prep
    if s.mode[uid]=="Prep" then
        if item and job then return nil,"도마가 사용 중이에요  ·  묶음을 반납하거나 나가세요" end
        if item then return "Prep","도마를 클릭해 "..G.names[item.ingredient].." 놓기" end
        if not job then return nil,"나가기  →  민트색 냉장고에서 재료 꺼내기" end
        if job.kind=="RawBundle" then return "Prep","재료를 한 번 클릭해 손질 시작" end
        if job.kind=="PreparedBundle" then return "Prep","완성! 묶음을 클릭해 회수하세요" end
        return nil,"손질 중  ·  자리를 비워도 계속 진행돼요"
    end
    if G.Supply.hand(item) then
        if item.kind=="RawBundle" then return "Prep","민트색 도마에서 "..G.names[item.ingredient].." 손질하기" end
        if not s.cooks[uid] then return nil,"불판 앞으로 가서 조리 시작  →  재료통 클릭" end
        if s.bins[item.ingredient]>=(s.binCap or G.binCap) then return nil,"통이 가득 찼어요  ·  보관을 누르면 남은 양을 돌려놔요" end
        return "Bin_"..item.ingredient,"같은 재료통을 클릭해 보충하세요"
    end
    if not s.cooks[uid] then
        if item and item.kind=="Parcel" then
            for i,o in ipairs(s.orders) do
                if o.recipe==item.recipe then return "Guest_"..i,"#"..o.id.." 손님에게 다가가 클릭하세요" end
            end
            return nil,"주문 번호를 확인하고 손님을 클릭하세요"
        end
        return nil,"철판 앞으로 이동해 E로 다시 조리하세요"
    end
    local board,stack,count="Board_1",nil,0
    for i=1,2 do
        local k="Board_"..i
        local obj=s.places[k]
        if obj and obj.kind=="Toast" and not item then return k,"완성한 토스트를 집어 오른쪽 포장지로 옮기세요" end
        if obj then
            local layers=G.layers(obj,now)
            if #layers>count then board,stack,count=k,layers,#layers end
        end
    end
    local free
    for i=1,12 do local k="Hot_"..i
        if G.active(s,k) and not s.places[k] and not s.locks[k] then free=k;break end
    end
    if item then
        if item.kind=="Parcel" then
            return nil,"‘나가기’를 누르고 손님에게 전달하세요"
        end
        if item.kind=="Toast" then
            for i=1,2 do local k="Pass_"..i
                if not s.places[k] and not s.locks[k] then return k,"오른쪽 줄무늬 포장지를 클릭하세요" end
            end
            return nil,"포장대가 찼어요  ·  포장된 주문부터 전달하세요"
        end
        if item.kind=="Stack" then return stack and board or s.sources[uid],"도마에 더 쌓거나 오른쪽 포장지를 누르세요" end
        local status=G.status(item,now)
        if status=="burnt" then return "Waste","탔어요!  Q로 버리고 다시 구워 주세요" end
        if status=="raw" or status=="flip" then return free or s.sources[uid],"빈 철판을 클릭해 "..G.names[item.kind].." 굽기" end
        if item.kind=="Bread" and stack and #stack==1 and stack[1]=="Bread" and not s.sources[uid]:match("^Board") then
            local spare=board=="Board_1" and "Board_2" or "Board_1"
            if not s.places[spare] then return spare,"다른 도마에 윗빵을 잠시 놓아두세요" end
        end
        return board,(stack and "왼쪽 도마의 빵 위에 " or "왼쪽 나무 도마에 ")..G.names[item.kind].." 올리기"
    end
    for i=1,2 do local k="Pass_"..i
        if s.places[k] then return k,"포장된 토스트를 집어 주세요" end
    end
    local order=s.orders[1]
    if not order then return nil,"다음 손님을 기다리는 중" end
    local recipe=G.recipes[order.recipe]
    local need="Bread"
    if stack then
        for _,kind in ipairs(recipe.layers) do
            if kind~="Bread" and not table.find(stack,kind) then need=kind;break end
        end
    end
    local pending,flip,ready,burnt
    for i=1,12 do
        local key="Hot_"..i
        local obj=s.places[key]
        if obj then
            local status=G.status(obj,now)
            if status=="burnt" then burnt=key
            elseif status=="flip" then flip=key
            elseif obj.kind==need then
                if status=="ready" then ready=key else pending=key end
            end
        end
    end
    if flip then return flip,"재료를 가리키고 E로 뒤집으세요" end
    if need=="Bread" and stack then
        local other=board=="Board_1" and "Board_2" or "Board_1"
        local top=s.places[other]
        if top and top.kind=="Bread" then return other,"다른 도마의 식빵을 집어 속재료 위에 덮으세요" end
    end
    if ready then return ready,"다 익은 "..G.names[need].." 클릭  →  왼쪽 도마 클릭" end
    if burnt then return burnt,"탄 재료를 집고 Q로 버려 주세요" end
    if pending then return pending,"노릇하게 굽는 중  ·  양면이 익으면 도마로 옮겨요" end
    if s.bins[need]==0 then return nil,G.names[need].." 소진  ·  나가기 → 민트색 냉장고" end
    return "Bin_"..need, G.names[need].." 클릭  →  "..(G.times[need] and "빈 철판 클릭" or "왼쪽 도마의 빵 클릭")
end
return C
