return function(roster)
    local stats={points=0,served=0,expired=0,wrong=0,combo=0,best=0,personal={}}
    for _,id in ipairs(roster) do stats.personal[id]={cooked=0,wrapped=0,served=0} end
    local function credit(id,key)
        stats.personal[id][key]+=1
    end
    local function serve(id,base,quality,timeLeft)
        credit(id,"served")
        stats.served+=1
        stats.combo+=1
        stats.best=math.max(stats.best,stats.combo)
        local points=base+math.floor(quality*30)+math.floor(20*math.clamp(timeLeft,0,1))
        stats.points+=points
        return points
    end
    local function fail(key)
        stats[key]+=1
        stats.combo=0
    end
    local function view()
        local copy=table.clone(stats)
        copy.personal={}
        for k,v in pairs(stats.personal) do copy.personal[k]=table.clone(v) end
        local total=stats.served+stats.wrong+stats.expired
        copy.accuracy=total>0 and math.round(stats.served*100/total) or nil
        return copy
    end
    return {join=function(id) stats.personal[id]=stats.personal[id] or {cooked=0,wrapped=0,served=0} end,credit=credit,serve=serve,fail=fail,view=view}
end
