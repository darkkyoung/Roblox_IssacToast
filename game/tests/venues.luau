local L=require("../src/Layout")
local G=require("../src/Game")
L.setup(G)
local lastW,lastD=0,0
for n=1,4 do
    local p=L.plans[n]
    assert(p.width>lastW and p.depth>lastD)
    lastW,lastD=p.width,p.depth
    local f,b=0,0
    for i=1,n do
        local a=L.station(n,i)
        if a.fridge then f+=1 end
        if a.prep then b+=1 end
        local x,y,z=a.x,3.25,a.z+4.9
        assert(L.inside(n,x,y,z))
        assert(L.closest(n,x,z,"")==i)
        assert(L.allowed(n,i,x,y,z,"enter","",false))
        assert(L.allowed(n,i,x+6,y,z,"enter","Prep",false)==a.prep)
        assert(L.allowed(n,i,x+11,y,z,"enter","Fridge",false)==a.fridge)
        if a.fridge then
            assert(L.nearest(x+11,z,nil,n)=="Fridge")
            assert(L.closest(n,x+11,z,"Fridge")==i)
        end
        for j=1,n do
            assert(L.allowed(n,j,x,y,z,"click","Hot_1",true)==(i==j))
        end
        for k=1,3 do
            local g=L.guestX(n,k)
            assert(L.allowed(n,i,g,y,8,"click","Guest_"..k,false))
            assert(not L.allowed(n,i,g,y,8,"click","Guest_"..k,true))
            assert(not L.allowed(n,i,g+15,y,8,"click","Guest_"..k,false))
        end
    end
    assert(f==(n==4 and 2 or 1) and b==math.ceil(n/2))
    print("PASS plan",n,p.width,p.depth,"stations",n,"prep",b,"fridge",f)
end
local profiles={{grill=2,basket=1},{grill=1,basket=4,fridge=2}}
local team=G.new(1,1,2,false,123,profiles)
profiles[2].basket=1
assert(team.equipment.grill==2 and team.equipment.basket==4 and team.equipment.fridge==2)
assert(table.isfrozen(team.equipment) and team.level==2)
G.leave(team,"2",3)
assert(team.equipment.basket==4 and team.players==2)
assert(G.new(1,1,2).equipment.basket==1)
print("PASS team category maximum, immutable starts and separate matches")
local s=G.new(1,0,4)
for i=1,4 do
    assert(G.seat(s,tostring(i),i))
    assert(G.act(s,tostring(i),"enter","",0))
end
local stable=G.counter(s,4).visualVersion
assert(G.act(s,"2","click","Bin_Ham",0))
assert(G.act(s,"2","click","Hot_1",0))
local version=G.counter(s,2).visualVersion
assert(G.tick(s,10))
assert(G.counter(s,2).visualVersion>version and G.counter(s,4).visualVersion==stable)
print("PASS unchanged worktops keep their visual version through another cook's actions and char event")
