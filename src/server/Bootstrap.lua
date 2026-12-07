-- Single production bootstrap. Baked geometry is required, never repaired at runtime.
return function(D,world,storage,create,transport,uid,report)
    assert(not storage:FindFirstChild("ToastNet"),"Duplicate Toast Rush bootstrap")
    local count=0
    for path,expected in pairs(D.Markers) do
        local node=world
        for name in string.gmatch(path,"[^/]+") do
            node=assert(node:FindFirstChild(name),"Missing marker "..path)
        end
        assert(node:IsA("BasePart") and node.Anchored,path..": expected anchored part")
        local x,y,z,a,b,c,d,e,f,g,h,i=node.CFrame:GetComponents()
        for index,value in ipairs({x,y,z,node.Size.X,node.Size.Y,node.Size.Z,a,b,c,d,e,f,g,h,i}) do
            local goal=expected[index] or (if index==7 or index==11 or index==15 then 1 else 0)
            assert(math.abs(value-goal)<.001,string.format("%s component %d expected %g, loaded %g",path,index,goal,value))
        end
        count+=1
    end
    local stations=D.StationRegistry(D.Catalog.new())
    for _,room in ipairs(D.Config.rooms) do
        local parts=D.Interaction.resolve(world[room])
        for key in pairs(stations.all()) do assert(parts[key] and D.Markers[room.."/"..key],"Missing station "..key) end
        for key,entry in pairs(D.Interaction.targets()) do
            local station=stations.get(key)
            assert(station and entry.kind==station.type and entry.ingredient==station.ingredient,"Target mismatch "..key)
        end
    end
    local rooms=D.RoomService(D,transport,uid,report)
    local net=create("Folder")
    net.Name="ToastNet"
    local remotes={}
    for _,key in ipairs({"ActionRequest","ActionResult","StateSnapshot"}) do
        local remote=create("RemoteEvent")
        remote.Name=key
        remote.Parent=net
        remotes[key]=remote
    end
    net.Parent=storage
    return rooms,remotes,count
end
