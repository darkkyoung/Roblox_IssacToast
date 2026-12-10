-- Match-local post-commit notifications. Never let a listener yield in a transaction.
return function(matchId,report)
    local listeners,serial,closed={},0,false
    local function subscribe(kind,fn)
        assert(not closed and type(fn)=="function")
        local key={}
        listeners[key]={kind=kind,fn=fn}
        return function() listeners[key]=nil end
    end
    local function emit(kind,revision,time,payload)
        if closed then return end
        serial+=1
        local event=table.freeze({matchId=matchId,type=kind,revision=revision,serverTime=time,
            eventId=matchId.."/e"..serial,payload=table.freeze(table.clone(payload))})
        for _,entry in pairs(table.clone(listeners)) do
            if entry.kind==kind then
                local thread=coroutine.create(entry.fn)
                local ok,err=coroutine.resume(thread,event)
                if not ok then report(tostring(err))
                elseif coroutine.status(thread)~="dead" then
                    coroutine.close(thread)
                    report("Subscriber may not yield")
                end
            end
        end
    end
    return {subscribe=subscribe,emit=emit,close=function() closed=true;table.clear(listeners) end,
        empty=function() return next(listeners)==nil end}
end
