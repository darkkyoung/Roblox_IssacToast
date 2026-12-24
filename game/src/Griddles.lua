-- Cook surfaces use the same local coordinates as Layout. No inactive slot covers.
local M={}
local original={Burner=true,HotPlate=true,Skirt=true,SkirtEdge=true,GreaseTrap=true,Trough=true,Rim=true,Corner=true}
function M.parts(L,tier)
    local specs={}
    local cols=tier==1 and 3 or 4
    local rows=tier==3 and 3 or 2
    local width=cols*1.64+.10
    local depth=rows*1.69+.12
    local cx=-3.36+(cols-1)*.82
    local cz=-.56+(rows-1)*.845
    local function add(name,x,y,z,w,h,d,c)
        table.insert(specs,{name=name,x=x,y=y,z=z,w=w,h=h,d=d,color=c})
    end
    local rim={184,194,199}
    local trim=({{117,150,148},{18,151,134},{236,158,44}})[tier]
    add("Burner",cx,3.31,cz,width+.08,.108,depth+.05,{83,88,94})
    add("HotPlate",cx,3.373,cz,width,.054,depth,{48,45,48})
    local front=cz+depth/2
    add("Tray",cx,3.314,front+.143,width,.09,.29,rim)
    add("Channel",cx,3.368,front+.147,width-.14,.026,.18,{49,53,57})
    add("Enamel",cx,3.317,front+.305,width,.093,.054,trim)
    for _,sign in ipairs({-1,1}) do
        add("Skirt",cx+sign*(width/2+.025),3.407,cz,.052,.195,depth+.04,rim)
        add("Trim",cx+sign*(width/2+.025),3.51,cz,.062,.023,depth+.06,trim)
    end
    for row=0,rows-1 do for col=1,cols do
        local index=4*row+col
        local a=L.targets["Hot_"..index]
        for _,x in ipairs({-1,1}) do for _,z in ipairs({-1,1}) do
            add("Mark"..index,a.x+x*.655,3.402,a.z+z*.714,.189,.014,.029,{113,107,104})
            add("Mark"..index,a.x+x*.738,3.402,a.z+z*.627,.028,.014,.19,{113,107,104})
        end end
    end end
    if tier==1 then
        -- Removable walnut trivet occupies the unused counter, outside the metal rim.
        add("Walnut",1.614,3.333,.30,1.46,.061,3.39,{143,76,41})
        for i=0,4 do add("Slat",1.055+i*.28,3.376,.30,.243,.047,3.28,{209,145,85}) end
    elseif tier==3 then
        add("Housing",cx,3.132,front-.58,width,.26,1.76,{43,62,68})
        for i=1,4 do add("Pilot",cx+(i-2.5)*1.64,3.191,front+.303,.36,.04,.036,trim) end
    end
    return specs
end
function M.mount(model,L,n,i,base,tier)
    local group=assert(model:FindFirstChild(n==1 and "Griddle" or "Grill"..i))
    local station=L.station(n,i)
    local nextModel=Instance.new("Model")
    nextModel.Name="CookSurface"
    for _,spec in ipairs(M.parts(L,tier)) do
        local p=Instance.new("Part")
        p.Name=spec.name
        p.Size=Vector3.new(spec.w,spec.h,spec.d)
        p.CFrame=CFrame.new(base+station.x+spec.x,spec.y,station.z+spec.z)
        p.Color=Color3.fromRGB(table.unpack(spec.color))
        p.Material=(spec.name=="Walnut" or spec.name=="Slat") and Enum.Material.Wood or Enum.Material.Metal
        p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.CastShadow=false
        p.Parent=nextModel
    end
    for _,old in ipairs(group:GetChildren()) do
        if old.Name=="CookSurface" or original[old.Name:match("^([^_]+)")] then old:Destroy() end
    end
    nextModel.Parent=group
end
return M
