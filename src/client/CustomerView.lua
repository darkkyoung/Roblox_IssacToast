-- Client-only block avatars. The server owns slot assignment, tickets and receipts.
return function(F,folder,badge)
    local live={}
    local rgb=Color3.fromRGB
    local shirts={rgb(57,140,151),rgb(231,122,57),rgb(94,116,189),rgb(172,97,146),rgb(89,150,99),rgb(186,79,67)}
    local function avatar(order,room)
        local m=F.model(order.customerId)
        local skin=rgb(255,207,154)
        local dark=rgb(48,43,47)
        local shirt=shirts[order.slot]
        local function block(name,x,y,z,w,h,d,color)
            return F.part(m,name,CFrame.new(x,y,z),w,h,d,color)
        end
        block("Torso",0,3,0,2,2,1,shirt)
        local head=block("Head",0,4.65,0,1.55,1.35,1.35,skin)
        block("Hair",0,5.28,0,1.66,.42,1.44,dark)
        block("Smile",0,4.35,.69,.42,.07,.05,dark)
        for _,sign in ipairs({-1,1}) do
            block("Eye",sign*.34,4.78,.69,.12,.18,.04,dark)
            block("Arm",sign*1.41,3,0,.8,1.82,.88,skin)
            block("Sleeve",sign*1.41,3.6,0,.85,.76,.94,shirt)
            block("Leg",sign*.5,1,0,.96,2,.96,rgb(41,60,86))
        end
        local tag=badge(head,"#"..order.number,2,40)
        local at=room[string.format("Customer%02d",order.slot)].Position
        m:PivotTo(CFrame.new(room.Entrance.Position))
        m.Parent=folder
        return {model=m,order=order,at=at,tag=tag}
    end
    local function remove(key,v)
        v.model:Destroy()
        if v.parcel then v.parcel:Destroy() end
        live[key]=nil
    end
    local function sync(s,room,time,selected)
        local wanted={}
        for _,o in ipairs(s.orders) do
            local v=live[o.customerId] or avatar(o,room)
            live[o.customerId]=v
            wanted[o.customerId]=true
            v.tag.Text=(if o.orderId==selected then "▶ " else "").."#"..o.number
        end
        for key,v in pairs(live) do
            if not wanted[key] and not v.depart then
                v.depart=time
                F.target(v.model,nil)
                v.tag.Parent.Enabled=false
                if s.servedAt[tostring(v.order.slot)]==v.order.orderId then
                    v.parcel=F.create({definitionId="sandwich",state="Wrapped"}).model
                    v.parcel:ScaleTo(.63)
                    v.parcel.Parent=folder
                end
            end
        end
    end
    local function animate(room,time)
        for key,v in pairs(live) do
            local cf
            if v.depart then
                local t=math.clamp((time-v.depart-.5)/2.3,0,1)
                if t>=1 then remove(key,v);continue end
                local pos=v.at:Lerp(room.Exit.Position,t)
                cf=CFrame.new(pos)*CFrame.Angles(0,math.min(1,t*5)*math.pi*.72,0)
            else
                local t=math.clamp((time-v.order.arrived)/2.3,0,1)
                local pos=room.Entrance.Position:Lerp(v.at,t)
                cf=CFrame.new(pos+Vector3.new(0,math.abs(math.sin(t*6*math.pi))*.12,0))
                if t==1 and not v.ready then
                    F.target(v.model,"ServeStation",v.order.orderId)
                    v.ready=true
                end
            end
            v.model:PivotTo(cf)
            if v.parcel then v.parcel:PivotTo(cf*CFrame.new(0,3.1,1.25)) end
        end
    end
    return {sync=sync,animate=animate,clear=function() for key,v in pairs(live) do remove(key,v) end end}
end
