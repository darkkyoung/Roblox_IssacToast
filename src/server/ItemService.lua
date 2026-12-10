-- Each live object has exactly one location. Only this service changes occupancy.
return function(router,catalog,cooking,assembly,level,score,newId,record,stamp)
    local objects,versions,coated,molds={},{},{},{}
    local edge=catalog.assembly.edge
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
        local prev=objects[key]
        if prev and (prev.kind~="tool" or prev.definitionId==station.ingredient) then return false,"HandsFull" end
        if prev then record("ToolReturned",{itemId=prev.itemId}) end
        local item={itemId=newId("i"),definitionId=station.ingredient,kind=if catalog.ingredient(station.ingredient).tool then "tool" else "ingredient",revision=0,heat={0,0},side=1}
        put(key,item,actor)
        record("ItemMoved",{itemId=item.itemId,locationRef=key})
        return true,"Taken"
    end)
    register("ReturnTool",function(actor,_,_,station)
        local key=hand(actor);local tool=objects[key]
        if not tool or tool.kind~="tool" or tool.definitionId~=station.ingredient then return false,"Invalid" end
        put(key,nil);record("ToolReturned",{itemId=tool.itemId});return true,"Returned"
    end)
    register("Grease",function(actor,req)
        local item=objects[hand(actor)]
        if not item or item.definitionId~="Greaser" or objects[req.target] or coated[req.target] then return false,"Busy" end
        coated[req.target]=true;put(req.target,nil)
        record("SurfaceCoated",{locationRef=req.target});return true,"Coated"
    end)
    register("Mount",function(actor,req)
        local key=hand(actor);local item=objects[key]
        if not item or item.definitionId~="EggMold" or objects[req.target] then return false,"Invalid" end
        move(key,req.target);return true,"Placed"
    end)
    register("Pour",function(actor,req,now)
        local key=hand(actor);local dose,mold=objects[key],objects[req.target]
        if not dose or dose.definitionId~="Batter" or not mold or mold.definitionId~="EggMold" then return false,"NeedMold" end
        molds[req.target]=mold
        dose.definitionId="CornEgg";dose.moldId=mold.itemId;dose.since=now
        move(key,req.target);return true,"Poured"
    end)
    register("Unmold",function(actor,req,now)
        local key=hand(actor);local egg,mold=objects[req.target],molds[req.target]
        if objects[key] or not egg or not mold then return false,"Invalid" end
        local def=catalog.ingredient(egg.definitionId)
        if cooking.heat(egg,now)<def.seconds*def.setAt then return false,"WaitSet" end
        molds[req.target]=nil;egg.moldId=nil;put(req.target,egg);put(key,mold,actor)
        record("ItemMoved",{itemId=mold.itemId,locationRef=key});return true,"Unmolded"
    end)
    register("Rest",function(actor,req,_,station)
        if objects[req.target] then return false,"Busy" end
        local held=objects[hand(actor)]
        if not held then return false,"Empty" end
        if (station.type=="grill" or station.type=="prep") and (not held.layers or held.state=="Wrapped") then return false,"Invalid" end
        if station.type=="wrap" and held.state~="Closed" and held.state~="Wrapped" then return false,"NeedClosed" end
        move(hand(actor),req.target)
        return true,"Placed"
    end)
    register("Place",function(actor,req,now)
        local item=objects[hand(actor)]
        if objects[req.target] then return false,"Busy" end
        if not item or item.kind~="ingredient" or not catalog.ingredient(item.definitionId).seconds then return false,"NoGrill" end
        if catalog.ingredient(item.definitionId).process=="coat" and not item.buttered then
            if not coated[req.target] then return false,"NeedGrease" end
            coated[req.target]=nil;item.buttered=true
        end
        item.since=now
        move(hand(actor),req.target)
        return true,"Placed"
    end)
    register("Flip",function(actor,req,now)
        if objects[hand(actor)] then return false,"HandsFull" end
        local item=objects[req.target]
        if not item or item.kind~="ingredient" or item.moldId or not item.since then return false,"Invalid" end
        cooking.stop(item,now)
        item.side=3-item.side
        item.since=now
        put(req.target,item)
        record("ItemFlipped",{itemId=item.itemId})
        return true,"Flipped"
    end)
    register("Pick",function(actor,req,now,station)
        local current=objects[hand(actor)]
        if current and (station.type~="rest" or current.kind~="tool") then return false,"HandsFull" end
        local item=objects[req.target]
        if not item then return false,"Empty" end
        if item.moldId then return false,"NeedUnmold" end
        if station.type=="grill" and item.since then
            cooking.stop(item,now)
            if not item.credited and cooking.evaluate(item,now,catalog.ingredient(item.definitionId),level)=="Ready" then
                item.credited=true
                score.credit(actor,"cooked")
            end
        end
        -- Removing a parked item can return a reusable tool in the same checked move.
        -- Only after all refusals, so a stale or empty tray never consumes a tool.
        if current then record("ToolReturned",{itemId=current.itemId}) end
        move(req.target,hand(actor),actor)
        return true,"Taken"
    end)
    local function stackIngredient(actor,req,now,station)
        local key=hand(actor)
        local item,stack=objects[key],objects[req.target]
        if not item or item.kind~="ingredient" then return false,"NeedIngredient" end
        local def=catalog.ingredient(item.definitionId)
        if def.dose or def.tool then return false,"Invalid" end
        if (req.action=="ApplySauce")~=(def.sauce==true) then return false,"Invalid" end
        if cooking.evaluate(item,now,def,level)~="Ready" then return false,"NotReady" end
        -- On the hot plate only a fully cooked base can be transferred onto the insulated board.
        if station.type=="grill" and not stack then return false,"NeedBread" end
        if station.type=="grill" and stack and not stack.layers then
            if stack.definitionId~=edge or cooking.evaluate(stack,now,catalog.ingredient(edge),level)~="Ready" then return false,"NeedBread" end
            local base=stack
            cooking.stop(base,now)
            if not base.credited then base.credited=true;score.credit(actor,"cooked") end
            stack={itemId=newId("s"),definitionId="sandwich",kind="sandwich",revision=0,layers={base},state="Open"}
            base.locationRef=stack.itemId;base.revision+=1
        end
        if not stack then
            if item.definitionId~=edge then return false,"NeedBread" end
            stack={itemId=newId("s"),definitionId="sandwich",kind="sandwich",revision=0,layers={},state="Open"}
        elseif stack.state~="Open" or #stack.layers>=12 then return false,"Busy"
        elseif item.definitionId==edge then stack.state="Closed" end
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
        return copy,table.clone(versions),table.clone(coated)
    end
    -- A removed sandbox prop releases its contents to FIFO recovery. No synthetic copies.
    local recovery={}
    local function retire(key,now)
        local item=objects[key]
        if item then
            if item.since then cooking.stop(item,now) end
            if item.moldId then
                local def=catalog.ingredient(item.definitionId)
                if cooking.heat(item,now)<def.seconds*def.setAt then
                    item.definitionId="Batter";item.heat={0,0};item.side=1
                end
            end
            item.moldId=nil;item.locationRef="recovery";table.insert(recovery,item)
        end
        if molds[key] then molds[key].locationRef="recovery";table.insert(recovery,molds[key]);molds[key]=nil end
        coated[key]=nil;put(key,nil)
    end
    local function restore(keys)
        for _,key in ipairs(keys) do
            if #recovery==0 then break end
            if not objects[key] then put(key,table.remove(recovery,1)) end
        end
    end
    return {retire=retire,restore=restore,drop=function(actor)
        local item=objects[hand(actor)]
        if item and item.kind=="tool" then
            put(hand(actor),nil);record("ToolReturned",{itemId=item.itemId});return true,"Returned"
        end
        return discard(hand(actor))
    end,check=check,version=version,view=view,consume=function(actor) put(hand(actor),nil) end,
        leave=function(actor) discard(hand(actor)) end,clear=function() table.clear(objects);table.clear(versions);table.clear(coated);table.clear(molds);table.clear(recovery) end}
end
