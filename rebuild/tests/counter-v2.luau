local C=require("../shared/CounterConfig")
local Catalog=require("../../src/shared/Catalog")
local Rules=require("../../src/shared/CookingRules")
local Counter=require("../server/Counter")
local s=Counter.new(C,Catalog.new(),Rules,nil)
local now=100
local token=0
local function op(u,a,k,n)
    return s:dispatch(u,a,k or "",n or 0,now)
end
local function click(u,k) assert(op(u,"interact",k)) end
local function drag(u,a,b,expect)
    token+=1;assert(op(u,"take",a,token))
    local ok=op(u,"drop",b,token)
    assert(ok==(expect~=false))
end
local function cook(u,slot,kind)
    drag(u,"Bin_"..kind,slot)
    local sec=s.catalog.ingredient(kind).seconds
    now+=sec
    assert(op(u,"flip",slot,s.places[slot].flipToken))
    now+=sec
end
click("A","Raw_Bread");click("A","Raw_Ham")
assert(#s.cargo.A==2 and s.selected.A==2)
assert(op("A","select","",1));click("A","Prep")
assert(#s.cargo.A==1 and s.places.Prep.kind=="Bread")
click("A","Prep");now+=C.prepSeconds+.01;assert(s:finishPrep(now))
click("A","Prep");assert(s.cargo.A[2].form=="batch")
click("A","Bin_Bread");assert(s.bins.Bread==6 and #s.cargo.A==1)
assert(op("A","enter"));assert(#s.cargo.A==1)
cook("A","Hot_1","Bread");drag("A","Hot_1","Rack_1")
cook("A","Hot_2","CornEgg");drag("A","Hot_2","Rack_1")
cook("A","Hot_3","Ham");drag("A","Hot_3","Rack_2")
assert(s.places.Rack_2.kind=="Ham" and not s.places.Rack_2.since)
drag("A","Rack_2","Rack_1")
drag("A","Bin_Cheddar","Rack_1");drag("A","Bin_SweetSauce","Rack_1")
cook("A","Hot_4","Bread");drag("A","Hot_4","Rack_1")
assert(s.places.Rack_1.form=="toast")
assert(op("A","exit"));assert(#s.cargo.A==1)
click("B","Rack_1");click("B","Wrap");click("B","Wrap");click("B","Guest")
assert(s.served==1 and #s.cargo.B==0)
assert(op("B","upgrade"));assert(s:available("Hot_6") and not s:available("Hot_7"))
assert(op("A","enter"))
drag("A","Bin_Bread","Hot_1");now+=1
token+=1;assert(op("A","take","Hot_1",token))
assert(op("B","enter"));assert(not op("B","take","Hot_1",900))
local id=s.hands.A.item.id
now+=10;assert(not op("A","drop","",token))
assert(s.places.Hot_1.id==id and s.places.Hot_1.heat[1]==1)
assert(op("A","exit"));assert(#s.cargo.A==1)
assert(op("A","discardCargo"));assert(#s.cargo.A==0)
print("PASS V2: toggle carry, prep, cooking drag, assembly rack, service, upgrade and rollback")
