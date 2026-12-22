local R=require("../src/Records")
local studio=R.open({IsStudio=function()return true end},function()error("no studio writes")end)
assert(not studio.available and not studio.save("1",true,5))
local db={}
local live=R.open({IsStudio=function()return false end},function()
    return {GetDataStore=function()
        return {GetAsync=function(_,k)
            if k=="chef_3" then error("unavailable") end
            return db[k]
        end,UpdateAsync=function(_,k,fn) db[k]=fn(db[k]) end}
    end}
end)
assert(live.available and not live.load("1"))
assert(live.save("1",true,30))
assert(live.save("1",false,10))
local flag,score=live.load("1")
assert(flag and score==30)
local _,_,temp=studio.load("1")
local _,_,missing=live.load("2")
local _,_,failed=live.load("3")
local _,_,loaded=live.load("1")
assert(temp=="temporary" and missing=="missing" and failed=="failed" and loaded=="loaded")
print("PASS records: Studio isolation, no regression, player partition, read failure")
