-- Consume only server-issued RuntimeIds, and tolerate descendants replicating later than tags.
return function(tags,P,catalog)
    local self={parts={},desc={},owners={}}
    local tracked={};local dirty=true
    local function changed() dirty=true end
    local function watch(m)
        if tracked[m] or not m:IsA("Model") then return end
        tracked[m]={m:GetAttributeChangedSignal("RuntimeId"):Connect(changed),m.DescendantAdded:Connect(changed),
            m.DescendantRemoving:Connect(changed),m.AncestryChanged:Connect(changed)}
        dirty=true
    end
    local function forget(m)
        for _,c in ipairs(tracked[m] or {}) do c:Disconnect() end
        tracked[m]=nil;dirty=true
    end
    for _,m in ipairs(tags:GetTagged(P.tag)) do watch(m) end
    tags:GetInstanceAddedSignal(P.tag):Connect(watch);tags:GetInstanceRemovedSignal(P.tag):Connect(forget)
    local roles={}
    function self.update()
        if not dirty then return end
        dirty=false
        table.clear(self.parts);table.clear(self.desc);table.clear(self.owners);table.clear(roles)
        local duplicate={}
        for m in pairs(tracked) do
            if not m:IsDescendantOf(workspace) then continue end
            local id=m:GetAttribute("RuntimeId")
            if not id then continue end
            local ok,s=pcall(P.inspect,m,catalog)
            if not ok then continue end
            for slot,part in pairs(s.slots) do
                local k=id.."/"..slot
                -- A newly cloned model can briefly carry its parent's replicated RuntimeId.
                -- Never choose between two instances in that interval.
                if self.parts[k] or duplicate[k] then duplicate[k]=true;self.parts[k]=nil;self.desc[k]=nil;continue end
                self.parts[k]=part;self.desc[k]={kind=s.type,ingredient=s.ingredient,capabilities=s.capabilities,model=m}
            end
        end
        for k,d in pairs(self.desc) do
            roles[d.kind]=roles[d.kind] or {};table.insert(roles[d.kind],k)
            self.owners[d.model]=self.owners[d.model] or {};table.insert(self.owners[d.model],k)
        end
        for _,keys in pairs(roles) do table.sort(keys) end
    end
    function self.frame(k) return self.parts[k].InteractionTarget.WorldCFrame end
    function self.lookup(hit,point)
        local k=hit:GetAttribute("KitchenKey")
        if k and self.parts[k] then return k,self.parts[k],hit:GetAttribute("Ticket") end
        local m=hit
        while m and not self.owners[m] do m=m.Parent end
        if not m then return end
        local best,dist=nil,math.huge
        for _,key in ipairs(self.owners[m]) do
            local p=self.parts[key]
            if hit==p then return key,p end
            local d=(p.Position-point).Magnitude
            if d<dist then best=key;dist=d end
        end
        return best,self.parts[best]
    end
    function self.route(order)
        local function pick(kind)
            local t=roles[kind];return t and t[(order.number-1)%#t+1]
        end
        local a,q,h=pick("customer_spawn"),pick("customer_queue"),pick("handoff")
        if a and q and h then return self.parts[a],self.parts[q],self.parts[h],h end
        return nil
    end
    return self
end
