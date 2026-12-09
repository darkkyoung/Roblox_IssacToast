-- Match assignment survives character replacement. Never lock movement.
return function(world,players,interaction,instances)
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
        if not ((part or (target=="SelfHand" and seat and seat.key==key)) and root and human and human.Health>0) then return false end
        local pos=root.Position
        local floor=world[key].Floor
        return math.abs(pos.X-floor.Position.X)<floor.Size.X/2 and math.abs(pos.Z-floor.Position.Z)<floor.Size.Z/2
            and pos.Y>floor.Position.Y+floor.Size.Y/2 and (target=="SelfHand" or interaction.within(pos,part))
    end
    local function nearStore(actor,id)
        local p=players[actor];local c=p and p.Character
        local root=c and c:FindFirstChild("HumanoidRootPart")
        local human=c and c:FindFirstChildOfClass("Humanoid")
        local front=world.Lobby:FindFirstChild(id)
        if not (root and human and human.Health>0 and front) then return false end
        local a,b=root.Position,front.Position
        return (a.X-b.X)^2+(a.Y-b.Y)^2+(a.Z-b.Z)^2<=24^2
    end
    return {nearStore=nearStore,open=instances and instances.open,close=function(id)
        stations[id]=nil;if instances then instances.close(id) end
    end,enter=enter,active=active,back=function(actor) assigned[actor]=nil;move(actor) end,
        remove=function(actor) assigned[actor]=nil end,apply=apply}
end
