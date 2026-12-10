-- Read-only coach: derives the next useful real operation from the room snapshot.
-- No step counter, fake inventory, timer suspension or completion request.
return function(s,actor,now,catalog,rules,level)
    local o=s.objects;local held=o["hand:"..actor];local recipe=catalog.recipe(s.orders[1] and s.orders[1].recipeId or "ham_cheese")
    local stack,stackAt
    if held and held.layers then stack=held end
    local function find(pred)
        local keys={};for k in pairs(o) do if not k:match("^hand:") then table.insert(keys,k) end end
        table.sort(keys)
        for _,k in ipairs(keys) do if pred(o[k],k) then return k,o[k] end end
        return nil,nil
    end
    local function park()
        for _,k in ipairs({"RestA","RestB"}) do if not o[k] then return "GuideTray",k end end
        return "GuideTraysFull"
    end
    local function parked(id)
        return find(function(i,k) return (k=="RestA" or k=="RestB") and i.definitionId==id end)
    end
    if not stack then stackAt,stack=find(function(i) return i.layers~=nil end) end
    local need=recipe.edge;local counts={}
    if stack then
        for _,id in ipairs(stack.layers) do counts[id]=(counts[id] or 0)+1 end
        for id,n in pairs(counts) do
            if n>(recipe.ingredients[id] or 0) then return if held==stack then "GuideDiscard" else "GuideBadStack",stackAt end
        end
        for _,id in ipairs(recipe.guide) do if (counts[id] or 0)<recipe.ingredients[id] then need=id;break end end
        if stack.state~="Open" then
            for id,n in pairs(recipe.ingredients) do
                if counts[id]~=n then return if held==stack then "GuideDiscard" else "GuideBadStack",stackAt end
            end
            if held and held~=stack then return park() end
            if stack.state=="Wrapped" then return if held then "GuideServe" else "GuideRecover",if held then "ServeStation" else stackAt end
            if held then return "GuidePark","WrapStation" end
            return if stackAt=="WrapStation" then "GuideWrap" else "GuideRecover",stackAt
        end
    end
    local empty,greased
    for _,group in ipairs({"GrillA","GrillB"}) do for n=1,6 do
        local k=group..string.format("/Slot%02d",n)
        if not o[k] then empty=empty or k;if s.coated[k] then greased=greased or k end end
    end end
    local mold=find(function(i,k) return i.definitionId=="EggMold" and k:find("/Slot") end)
    local function stage(i) return rules.evaluate(i,now,catalog.ingredient(i.definitionId),level) end
    if held then
        local id=held.definitionId
        if held.layers then return "GuideBoard",if not o.PrepA then "PrepA" elseif not o.PrepB then "PrepB" else "RestA" end
        if id=="Greaser" then
            if not greased and empty then return "GuideCoat",empty end
            if need=="Bread" and greased then
                local tray=parked("Bread")
                if tray then return "GuideTrayPick",tray end
                return "GuideSwitch","IngredientBin_Bread"
            end
            return "GuideReturn","GreaserRack"
        elseif id=="EggMold" then
            if need=="CornEgg" and not mold and not find(function(i) return i.definitionId=="CornEgg" end) and empty then return "GuideMount",empty end
            return "GuideReturn","MoldRack"
        elseif id=="Batter" then
            if mold then return "GuidePour",mold end
            return park()
        end
        local st=stage(held)
        if st=="Burnt" then return "GuideDiscard" end
        if st~="Ready" then
            if id=="Bread" and not held.buttered and not greased then return park() end
            return "GuideHeat",greased or empty
        end
        if not stack and id~=recipe.edge then return park() end
        if stack and (counts[id] or 0)>=(recipe.ingredients[id] or 0) then return park() end
        return if id=="SweetSauce" then "GuideSauce" else "GuideStack",stackAt or "PrepA"
    end
    local k,i=find(function(v) return v.definitionId==need end)
    if i then
        if k:match("^Rest") and need=="Bread" and not i.buttered and not greased then return "GuidePad","GreaserRack" end
        if not k:find("/Slot") then return "GuideRecover",k end
        local def=catalog.ingredient(need)
        if i.moldId then return if rules.heat(i,now)>=def.seconds*def.setAt then "GuideUnmold" else "GuideSet",k end
        local st,a,b=stage(i)
        if st=="Ready" or st=="Burnt" then return "GuideRecover",k end
        local hot=if i.side==1 then a else b
        return if hot>=1 then "GuideFlip" else "GuideWait",k
    end
    if need=="Bread" and not greased then return "GuidePad","GreaserRack" end
    if need=="CornEgg" and not mold then return "GuideMold","MoldRack" end
    if need=="CornEgg" and mold and parked("Batter") then return "GuideRecover",parked("Batter") end
    return "GuideTake",(need=="SweetSauce" and "SauceBin_" or "IngredientBin_")..need
end
