-- Each shop is selected in the street, not via a difficulty menu.
return function(W,world,stores,t,onJoin)
    local signs={}
    for _,def in ipairs(stores.list) do
        local body=assert(world:WaitForChild(def.id,20),"Missing shop "..def.id)
        local sign=W.make(body,"BillboardGui",{Adornee=body,Size=UDim2.fromOffset(142,42),
            StudsOffsetWorldSpace=Vector3.new(0,4.7,0),MaxDistance=45,AlwaysOnTop=false})
        local label=W.text(sign,"",W.paper,nil,14);label.Size=UDim2.fromScale(1,1)
        signs[def.id]=label
        for _,suffix in ipairs({"","Cap","Awning","Window","Door"}) do
            local detector=W.make(assert(world:WaitForChild(def.id..suffix,20),def.id..suffix),"ClickDetector",{Name="Enter_"..def.id,MaxActivationDistance=22})
            detector.MouseClick:Connect(function() onJoin(def.id) end)
        end
    end
    return function(s)
        for _,def in ipairs(stores.list) do
            local r=s.rooms[def.id];local label=signs[def.id]
            label.Text=t(def.difficulty).."   "..r.count.."/"..r.capacity.."\n"..t(r.phase)
            label.BackgroundColor3=if r.phase=="Waiting" then W.paper else W.steel
        end
    end
end
