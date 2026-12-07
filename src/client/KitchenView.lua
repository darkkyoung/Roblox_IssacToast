-- Local projections only. No replicated part owns an ingredient or order.
return function(world,catalog,cooking,config)
    local folder=Instance.new("Folder")
    folder.Name="ToastDisplay"
    folder.Parent=workspace
    local live={}
    local function draw(state,now,selected)
        local wanted={}
        local function box(id,position,size,rgb)
            local p=live[id]
            if not p then
                p=Instance.new("Part")
                p.Anchored=true
                p.CanCollide=false
                p.CanQuery=false
                p.CanTouch=false
                p.Name=id
                p.Parent=folder
                live[id]=p
            end
            p.Size=size
            p.CFrame=CFrame.new(position)
            p.Color=Color3.fromRGB(unpack(rgb))
            wanted[id]=true
        end
        if state.phase=="Playing" then
            local room=world[state.round.difficulty]
            for _,order in ipairs(state.orders) do
                local at=room[string.format("Customer%02d",order.slot)].Position
                local id=order.customerId
                box(id,at+Vector3.new(0,2,0),Vector3.new(3,4,2),
                    selected==order.orderId and {255,145,52} or {65,144,168})
                box(id.."head",at+Vector3.new(0,5,0),Vector3.new(2,2,2),{255,214,168})
            end
            for key,item in pairs(state.objects) do
                if item.heldBy then continue end
                local grill,slot=string.match(key,"^(Grill%u)/(.+)$")
                local base=if grill then room[grill][slot] else room[key]
                local top=base.Position+Vector3.new(0,base.Size.Y/2,0)
                if grill then
                    local def=catalog.ingredient(item.definitionId)
                    local status=cooking.evaluate(item,now,def,config.levels[state.round.difficulty])
                    local color=if status=="Burnt" then {57,37,34} elseif status=="Ready" then {200,108,46} else def.rgb
                    if now-item.since<.5 then
                        box(key.."Butter",top+Vector3.new(0,.04,0),Vector3.new(4.6,.08,4),{255,229,116})
                    end
                    box(key,top+Vector3.new(0,.26,0),Vector3.new(3.8,.45,3.4),color)
                elseif item.state=="Wrapped" then
                    box(key,top+Vector3.new(0,1,0),Vector3.new(4,2,3.8),{246,239,225})
                else
                    for i,layer in ipairs(item.layers) do
                        box(key..i,top+Vector3.new(0,.25*i,0),Vector3.new(3.9,.24,3.5),catalog.ingredient(layer).rgb)
                    end
                end
            end
        end
        for key,p in pairs(live) do
            if not wanted[key] then p:Destroy();live[key]=nil end
        end
    end
    return draw
end
