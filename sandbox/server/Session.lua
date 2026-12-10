-- Untimed Studio workbench; no RoomService, practice profile or persistence.
return function(D,dir,match,now,near)
    local members,seq,gestures={},0,{}
    local function newId(prefix) seq+=1;return match.."/"..prefix..seq end
    local cat=D.Catalog.new();local score=D.ScoreService({})
    local router=D.ActionRouter.new(dir)
    local function record() end
    local items=D.ItemService(router,cat,D.CookingRules,D.AssemblyRules,D.Config.levels.easy,score,newId,record,D.Interaction.version)
    local rnd={untimed=true,difficulty="easy",menuPool={"ham_cheese"},start=now(),cap=1,interval=0}
    local orders=D.OrderService(rnd,cat,D.CustomerService(match,newId),score,items,newId,record)
    router.register("Serve",function(req) return req.order~="" end,function(a,r,t,station)
        local o=orders.view()[1]
        if not o or o.recipeId~=station.product then return false,"Wrong" end
        return orders.serve(a,r,t)
    end)
    local function add(a)
        if members[a] then return true end
        local n=0;for _ in pairs(members) do n+=1 end
        if n>=4 then return false end
        members[a]={last=0,t=now(),tokens=24};score.join(a);return true
    end
    local function request(a,r)
        local m=members[a];if not m or not D.ActionRouter.valid(r) then return false,"Invalid" end
        local t=now()
        m.tokens=math.min(24,m.tokens+math.max(0,t-m.t)*12);m.t=t
        if m.tokens<1 then return false,"Rate" end;m.tokens-=1
        if r.match~=match or r.id<=m.last then return false,"Stale" end
        m.last=r.id
        if not near(a,r.target) then return false,"TooFar" end
        if items.version(a,r.target)~=r.version then return false,"Stale" end
        local ok,msg
        if r.action=="DropHeld" then
            if r.target~="SelfHand" or r.order~="" then return false,"Invalid" end
            ok,msg=items.drop(a)
        else ok,msg=router.run(a,r,t) end
        if ok then gestures[a]={action=r.action,at=t,seq=r.id,target=r.target};orders.tick(t) end
        return ok,msg
    end
    local function snapshot()
        orders.tick(now())
        local objects,versions,coated=items.view()
        return {matchId=match,phase="Playing",round=rnd,objects=objects,versions=versions,coated=coated,
            gestures=table.clone(gestures),orders=orders.view(),servedAt=orders.receipts(),stats=score.view()}
    end
    return {join=add,request=request,view=snapshot,reset=function(a) items.leave(a);gestures[a]=nil end,
        leave=function(a) items.leave(a);gestures[a]=nil;members[a]=nil end,
        retire=items.retire,restore=function()
            local keys={};for k,s in pairs(dir.all()) do if s.type=="rest" then table.insert(keys,k) end end
            table.sort(keys);items.restore(keys)
        end}
end
