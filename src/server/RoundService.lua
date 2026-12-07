return function(config,difficulty,size,start)
    local level=config.levels[difficulty]
    local factor=config.sizes[size]
    local target=math.ceil(level.target*factor)
    return table.freeze({start=start,finish=start+config.duration,target=target,partySize=size,
        cap=math.max(1,math.ceil(level.cap*factor)),interval=config.duration/target,
        limit=level.limit,difficulty=difficulty,modeId=config.modeId,rulesVersion=config.rulesVersion,
        menuPool=table.freeze(table.clone(config.menuPool)),enabledIncidentIds=table.freeze(table.clone(config.enabledIncidentIds))})
end
