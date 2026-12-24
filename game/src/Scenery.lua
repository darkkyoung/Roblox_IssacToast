-- Static scenery, independent of room authority. Only collider shells are cloned by the server.
local M={}
local function model(name,parent)
    local t=Instance.new("Model")
    t.Name=name
    t.Parent=parent
    return t
end
local wallOnly={Support=true,Subway=true,Grout=true,KickWall=true,UpperWall=true,Cap=true,ChairRail=true,Fluorescent=true}

function M.publish(shop,venues,rs)
    local library=Instance.new("Folder")
    library.Name="VenueArt"
    for n=1,4 do
        local source=n==1 and shop or venues:FindFirstChild("Team"..n)
        local decor=model("Room"..n,library)
        local shelf=n==1 and model("Shelf",decor)
        for _,group in ipairs(source:GetChildren()) do
            local target=model(group.Name,decor)
            for _,part in ipairs(group:GetChildren()) do
                if part:IsA("BasePart") and not part.CanCollide and not part.CanQuery and not part.CanTouch then
                    if n==1 and group.Name=="Griddle" then
                        -- Editor preview. Live surfaces are built from the actual tier.
                        part:Destroy()
                    elseif n==1 and group.Name=="Backsplash" and not wallOnly[part.Name:match("^[^_]+")] then
                        part.Parent=shelf
                    else
                        part.Parent=target
                    end
                end
            end
            if #group:GetChildren()==0 then group:Destroy() end
            if n>1 and #target:GetChildren()==0 then target:Destroy() end
        end
    end
    library:SetAttribute("Count",#library:GetDescendants())
    library.Parent=rs
end

-- Called once before initial sync. Models may replicate before their children.
function M.ready(rs)
    local library=rs:WaitForChild("VenueArt")
    local count=library:GetAttribute("Count")
    while not count or #library:GetDescendants()<count do
        task.wait(.1)
        count=library:GetAttribute("Count")
    end
    return library
end

function M.compose(library,L,n)
    local result=library:FindFirstChild("Room"..n):Clone()
    result.Name="LocalCafe"
    if n>1 then
        local solo=library:FindFirstChild("Room1")
        local function install(x,z,groups)
            local assembly=model("Kit",result)
            for _,name in ipairs(groups) do
                local piece=solo:FindFirstChild(name):Clone()
                piece.Parent=assembly
            end
            assembly.WorldPivot=CFrame.identity
            assembly:PivotTo(CFrame.new(x,0,z))
        end
        for i=1,n do
            local station=L.station(n,i)
            local groups={"Cookline","AssemblyBoard","Packing","IngredientRail","Waste","Shelf"}
            if station.prep then table.insert(groups,"PrepBoard") end
            if station.fridge then table.insert(groups,"Pantry") end
            install(station.x,station.z,groups)
        end
        local step=L.plans[n].step
        for _,x in ipairs(n==2 and {step/2} or {0,step}) do
            install(x,0,{"GuestCounter","Register"})
        end
        install(step/2,0,{"Storefront","FrontSign"})
    end
    result.WorldPivot=CFrame.identity
    return result
end

function M.new(library,L,griddles,street,world,signs)
    local cache={}
    return function(packet)
        local state=packet.state
        local active=state and (packet.phase=="play" or packet.phase=="end")
        local showStreet=not active or packet.phase=="end" and packet.winners and #packet.winners>0
        if showStreet then
            if street.Parent~=world then street.Parent=world end
        elseif street.Parent then street.Parent=nil end
        if not active then
            if cache.model and cache.model.Parent then cache.model.Parent=nil end
            return
        end
        local n,base=state.players,state.base or packet.offset
        if n~=cache.n then
            if cache.model then cache.model:Destroy() end
            cache={n=n,model=M.compose(library,L,n),base=0}
            signs(cache.model)
        end
        if cache.base~=base then
            cache.model:PivotTo(CFrame.new(base,0,0))
            cache.base=base
        end
        if cache.tier~=state.level then
            for i=1,n do griddles.mount(cache.model,L,n,i,base,state.level) end
            cache.tier=state.level
        end
        if not cache.model.Parent then cache.model.Parent=world end
    end
end
return M
