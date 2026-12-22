local path,expected,mode=...
local roots=fs.read(path,"rbxmx")
local count=0
local seen={}
local function inspect(it)
    seen[it.Name]=true
    for _,obj in ipairs(it:GetDescendants()) do
        if obj.ClassName=="Part" then count=count+1 end
        assert(not obj.ClassName:find("Script"))
    end
end
if typeof(roots)=="Instance" then
    for _,it in ipairs(roots:GetChildren()) do inspect(it) end
else
    for _,it in ipairs(roots) do inspect(it) end
end
assert(count==tonumber(expected))
if mode=="stores" then
    for i=1,6 do assert(seen["Store"..i]) end
else
    assert(seen["Shop"] and seen["Art"] and seen["MorningStreet"])
end
print("Model import PASS",count)
