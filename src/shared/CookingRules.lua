local Rules={}
function Rules.heat(item,now)
    local a,b=item.heat[1],item.heat[2]
    local dt=item.since and math.max(0,now-item.since) or 0
    if item.side==1 then a+=dt else b+=dt end
    return a,b
end
function Rules.evaluate(item,now,def,level)
    if not def.seconds then return "Ready",1,1 end
    local a,b=Rules.heat(item,now)
    -- Quantize elapsed seconds to 1 µs before inclusive threshold comparisons.
    a=math.round(a*1e6)/1e6/def.seconds
    b=math.round(b*1e6)/1e6/def.seconds
    if math.max(a,b)>level.high then return "Burnt",a,b end
    if math.min(a,b)>=level.low then return "Ready",a,b end
    return if a+b==0 then "Raw" else "Cooking",a,b
end
function Rules.stop(item,now)
    item.heat={Rules.heat(item,now)}
    item.since=nil
end
return Rules
