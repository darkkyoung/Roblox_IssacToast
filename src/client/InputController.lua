return function(net,actor,interaction)
    local serial=0
    return function(state,action,target,order)
        serial+=1
        local version=""
        if state and state.versions then
            version=interaction.version(state.objects,state.versions,actor,target)
        elseif state and state.room then
            version=tostring(state.rooms[state.room].revision)
        end
        net.ActionRequest:FireServer({action=action,id=serial,match=state and state.matchId or "",
            target=target or "",order=order or "",version=version})
    end
end
