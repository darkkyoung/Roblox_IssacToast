return function(matchId,newId)
    local waiting={}
    local function arrive(orderId)
        local slot=1
        while waiting[slot] do slot+=1 end
        assert(slot<=6)
        local customer={customerId=newId("c"),orderId=orderId,matchId=matchId,slot=slot,status="Waiting",behaviorId="standard"}
        waiting[slot]=customer
        return customer.customerId,slot
    end
    local function depart(order)
        local c=waiting[order.slot]
        assert(c and c.customerId==order.customerId and c.orderId==order.orderId)
        c.status="Departed"
        waiting[order.slot]=nil
    end
    return {arrive=arrive,depart=depart,clear=function() table.clear(waiting) end}
end
