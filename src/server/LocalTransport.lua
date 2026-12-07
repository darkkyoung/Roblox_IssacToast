-- Match assignment survives character replacement. Never lock movement.
return function(world,players,interaction)
    local assigned,stations={},{}
    local function apply(actor,character)
        local root=character:FindFirstChild("HumanoidRootPart")
        if not root then return end
        root.Anchored=false
        local seat=assigned[actor]
        character:PivotTo(if seat then seat.marker.CFrame else world.Lobby.Spawn.CFrame*CFrame.new(0,4,0))
    end
    local function move(actor)
        local player=players[actor]
        if player and player.Character then apply(actor,player.Character) end
    end
    local function enter(actor,key,index)
        stations[key]=stations[key] or interaction.resolve(world[key])
        assigned[actor]={key=key,marker=world[key][string.format("Spawn%02d",index)]}
        move(actor)
    end
    local function active(actor,key,target)
        local seat=assigned[actor]
        local part=seat and seat.key==key and stations[key][target]
        local player=players[actor]
        local char=player and player.Character
        local root=char and char:FindFirstChild("HumanoidRootPart")
        local human=char and char:FindFirstChildOfClass("Humanoid")
        if not (part and root and human and human.Health>0) then return false end
        local pos=root.Position
        local floor=world[key].Floor
        return math.abs(pos.X-floor.Position.X)<floor.Size.X/2 and math.abs(pos.Z-floor.Position.Z)<floor.Size.Z/2
            and pos.Y>floor.Position.Y+floor.Size.Y/2 and interaction.within(pos,part)
    end
    return {enter=enter,active=active,back=function(actor) assigned[actor]=nil;move(actor) end,
        remove=function(actor) assigned[actor]=nil end,apply=apply}
end
