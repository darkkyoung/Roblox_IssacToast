return function(round,catalog,customers,score,items,newId,record)
    local pending,seq,nextAt={},0,round.start
    local receipts={}
    local function expire(order)
        order.state="Expired"
        customers.depart(order)
        pending[order.orderId]=nil
        score.fail("expired")
        record("OrderExpired",{orderId=order.orderId,customerId=order.customerId})
    end
    local function tick(now)
        local count=0
        for _,order in pairs(pending) do
            if not round.practice and not round.untimed and now>=order.deadline then expire(order) else count+=1 end
        end
        if (round.practice and seq>0) or (not round.practice and not round.untimed and now>=round.finish) or count>=round.cap or (now<nextAt and count>0) then return end
        seq+=1
        local key=newId("o")
        local customer,slot=customers.arrive(key)
        local recipe=round.menuPool[(seq-1)%#round.menuPool+1]
        pending[key]={orderId=key,customerId=customer,slot=slot,recipeId=recipe,number=seq,
            arrived=now,deadline=if round.untimed then nil else math.min(now+round.limit,round.finish),state="Pending"}
        nextAt=now+round.interval
        record("OrderCreated",{orderId=key,customerId=customer})
    end
    local function serve(actor,request,now)
        local order=pending[request.order]
        if not order or (not round.practice and not round.untimed and now>=order.deadline) or order.state~="Pending" then return false,"Expired" end
        local recipe=catalog.recipe(order.recipeId)
        local valid,quality,id=items.check(actor,recipe,now)
        if not valid then
            if id and not round.practice then score.fail("wrong");record("OrderRejected",{orderId=order.orderId,itemId=id}) end
            return false,if id then "Wrong" else "NeedWrap"
        end
        -- Single non-yielding commit. No observer runs until every owner has updated.
        items.consume(actor)
        order.state="Served"
        receipts[tostring(order.slot)]=order.orderId
        customers.depart(order)
        pending[order.orderId]=nil
        order.scoreAwarded=if round.practice then 0 else score.serve(actor,recipe.baseScore,quality,if round.untimed then 0 else (order.deadline-now)/round.limit)
        record("OrderServed",{orderId=order.orderId,customerId=order.customerId,itemId=id})
        return true,"Served"
    end
    local function view()
        local out={}
        for _,order in pairs(pending) do table.insert(out,table.clone(order)) end
        table.sort(out,function(a,b) return a.number<b.number end)
        return out
    end
    return {tick=tick,serve=serve,view=view,receipts=function() return table.clone(receipts) end,clear=function() table.clear(receipts);table.clear(pending);customers.clear() end}
end
