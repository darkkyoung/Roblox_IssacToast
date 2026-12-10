-- Extra public kitchens and private practice rooms lease a separate physical location.
return function(world)
    local instances,used={},{}
    return {open=function(id,template)
        if id==template then return end
        assert(not instances[id] and not world:FindFirstChild(id))
        local n=1;while used[n] do n+=1 end
        local room=world[template]:Clone()
        room.Name=id
        local goal=Vector3.new((n%16)*76,0,-360-math.floor(n/16)*65)
        room:PivotTo(room:GetPivot()+(goal-room.Floor.Position))
        used[n]=true;instances[id]={room=room,index=n};room.Parent=world
    end,close=function(id)
        local entry=instances[id]
        if entry then entry.room:Destroy();used[entry.index]=nil;instances[id]=nil end
    end}
end
