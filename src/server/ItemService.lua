-- Each live object has exactly one location. Only this service changes occupancy.
return function(router,catalog,cooking,assembly,level,score,newId,record,stamp)
    local objects,versions={},{}
    local function hand(actor) return "hand:"..actor end
    local function put(where,item,actor)
        versions[where]=(versions[where] or 0)+1
        objects[where]=item
        if item then
            item.revision+=1
            item.locationRef=where
            item.heldBy=actor
        end
    end
    local function move(from,to,actor)
        local item=objects[from]
        put(from,nil)
        put(to,item,actor)
        record("ItemMoved",{itemId=item.itemId,locationRef=to})
    end
    local function version(actor,key)
        return stamp(objects,versions,actor,key)
    end
    local function register(id,fn)
        router.register(id,function(req) return req.order=="" end,fn)
    end
    register("Take",function(actor,_,_,station)
        local key=hand(actor)
        if objects[key] then return false,"HandsFull" end
        local item={itemId=newId("i"),definitionId=station.ingredient,kind="ingredient",revision=0,heat={0,0},side=1}
        put(key,item,actor)
        record("ItemMoved",{itemId=item.itemId,locationRef=key})
        return true,"Taken"
    end)
    register("Rest",function(actor,req,_,station)
        if objects[req.target] then return false,"Busy" end
        local held=objects[hand(actor)]
        if not held then return false,"Empty" end
        if station.type=="prep" and (not held.layers or held.state=="Wrapped") then return false,"Invalid" end
        if station.type=="wrap" and held.state~="Closed" and held.state~="Wrapped" then return false,"NeedClosed" end
        move(hand(actor),req.target)
        return true,"Placed"
    end)
    register("Place",function(actor,req,now)
        local item=objects[hand(actor)]
        if objects[req.target] then return false,"Busy" end
        if not item or item.kind~="ingredient" or not catalog.ingredient(item.definitionId).seconds then return false,"NoGrill" end
        item.since=now
        move(hand(actor),req.target)
        return true,"Placed"
    end)
    register("Flip",function(actor,req,now)
        if objects[hand(actor)] then return false,"HandsFull" end
        local item=objects[req.target]
        if not item then return false,"Empty" end
        cooking.stop(item,now)
        item.side=3-item.side
        item.since=now
        put(req.target,item)
        record("ItemFlipped",{itemId=item.itemId})
        return true,"Flipped"
    end)
    register("Pick",function(actor,req,now,station)
        if objects[hand(actor)] then return false,"HandsFull" end
        local item=objects[req.target]
        if not item then return false,"Empty" end
        if station.type=="grill" then
            cooking.stop(item,now)
            if not item.credited and cooking.evaluate(item,now,catalog.ingredient(item.definitionId),level)=="Ready" then
                item.credited=true
                score.credit(actor,"cooked")
            end
        end
        move(req.target,hand(actor),actor)
        return true,"Taken"
    end)
    local function stackIngredient(actor,req,now)
        local key=hand(actor)
        local item,stack=objects[key],objects[req.target]
        if not item or item.kind~="ingredient" then return false,"NeedIngredient" end
        local def=catalog.ingredient(item.definitionId)
        if (req.action=="ApplySauce")~=(def.sauce==true) then return false,"Invalid" end
        if cooking.evaluate(item,now,def,level)~="Ready" then return false,"NotReady" end
        if not stack then
            if item.definitionId~="Bread" then return false,"NeedBread" end
            stack={itemId=newId("s"),definitionId="sandwich",kind="sandwich",revision=0,layers={},state="Open"}
        elseif stack.state~="Open" or #stack.layers>=12 then return false,"Busy"
        elseif item.definitionId=="Bread" then stack.state="Closed" end
        put(key,nil)
        item.locationRef=stack.itemId
        item.heldBy=nil
        item.revision+=1
        table.insert(stack.layers,item)
        put(req.target,stack)
        record("ItemMoved",{itemId=item.itemId,locationRef=stack.itemId})
        return true,stack.state
    end
    register("Stack",stackIngredient)
    register("ApplySauce",stackIngredient)
    register("Wrap",function(actor,req)
        if objects[hand(actor)] then return false,"HandsFull" end
        local stack=objects[req.target]
        if not stack or stack.state~="Closed" then return false,"NeedClosed" end
        stack.state="Wrapped"
        put(req.target,stack)
        record("ItemWrapped",{itemId=stack.itemId,locationRef=req.target})
        score.credit(actor,"wrapped")
        return true,"Wrapped"
    end)
    local function discard(key)
        local item=objects[key]
        if not item then return false,"Empty" end
        put(key,nil)
        record("ItemDiscarded",{itemId=item.itemId})
        return true,"Discarded"
    end
    register("Discard",function(actor) return discard(hand(actor)) end)
    register("Clear",function(_,req) return discard(req.target) end)
    local function check(actor,recipe,now)
        local stack=objects[hand(actor)]
        if not stack or stack.state~="Wrapped" then return false end
        local valid,quality=assembly(stack.layers,recipe,catalog,cooking,level,now)
        return valid,quality,stack.itemId
    end
    local function view()
        local copy={}
        for key,item in pairs(objects) do
            local value=table.clone(item)
            if item.layers then
                value.layers={}
                for _,layer in ipairs(item.layers) do table.insert(value.layers,layer.definitionId) end
            else value.heat=table.clone(item.heat) end
            copy[key]=value
        end
        return copy,table.clone(versions)
    end
    return {check=check,version=version,view=view,consume=function(actor) put(hand(actor),nil) end,
        leave=function(actor) discard(hand(actor)) end,clear=function() table.clear(objects);table.clear(versions) end}
end
