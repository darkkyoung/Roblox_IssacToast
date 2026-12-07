-- One physical blockout per lane. Controls are authorized by server-assigned view.
return function(world,players)
    local assigned={}
    local function apply(actor,character)
        local root=character:FindFirstChild("HumanoidRootPart")
        if not root then return end
        local seat=assigned[actor]
        if seat then
            root.Anchored=true
            character:PivotTo(seat.marker.CFrame)
        else
            character:PivotTo(world.Lobby.Spawn.CFrame*CFrame.new(0,4,0))
            root.Anchored=false
        end
    end
    local function move(actor)
        local player=players[actor]
        if player and player.Character then apply(actor,player.Character) end
    end
    local function enter(actor,key,index)
        assigned[actor]={key=key,marker=world[key][string.format("Spawn%02d",index)]}
        move(actor)
    end
    local function active(actor,key)
        local slot=assigned[actor]
        local player=players[actor]
        local char=player and player.Character
        local root=char and char:FindFirstChild("HumanoidRootPart")
        local human=char and char:FindFirstChildOfClass("Humanoid")
        return slot and slot.key==key and root and root.Anchored and human and human.Health>0
            and (root.Position-slot.marker.Position).Magnitude<9
    end
    return {enter=enter,active=active,back=function(actor) assigned[actor]=nil;move(actor) end,
        remove=function(actor) assigned[actor]=nil end,apply=apply}
end
