-- A separate reader decodes the actual binary. Keep UTF-8 script bytes intact.
local input,output=...
local place=fs.read(input,"rbxl")
local sources={}
for _,obj in ipairs(place:GetDescendants()) do
    if obj.ClassName=="LocalScript" or obj.ClassName=="Script" or obj.ClassName=="ModuleScript" then
        table.insert(sources,tostring(obj.Source))
    end
end
fs.write(output,place:GetChildren(),"rbxlx")
fs.write(output..".json",sources,"json")
