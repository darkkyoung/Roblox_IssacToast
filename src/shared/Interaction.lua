-- Trusted logical keys only: never look up a client-supplied path in the DataModel.
local I={}
function I.targets()
    local list={}
    local function add(key,kind,id)
        list[key]={kind=kind,ingredient=id}
    end
    for _,letter in ipairs({"A","B"}) do
        for i=1,6 do add("Grill"..letter..string.format("/Slot%02d",i),"grill") end
        add("Prep"..letter,"prep")
        add("Rest"..letter,"rest")
    end
    for _,id in ipairs({"Bread","CornEgg","Ham","Cheddar","SweetSauce"}) do
        add((id=="SweetSauce" and "SauceBin_" or "IngredientBin_")..id,"bin",id)
    end
    add("ServeStation","serve")
    add("Trash","trash")
    add("WrapStation","wrap")
    return list
end
function I.resolve(room)
    local parts={}
    for key in pairs(I.targets()) do
        local part=room
        for name in key:gmatch("[^/]+") do part=assert(part:FindFirstChild(name),key) end
        parts[key]=part
    end
    return parts
end
function I.within(pos,part)
    -- Distance to a work surface, not its pivot (the pass is 32 studs wide).
    local center,size=part.Position,part.Size
    local x=math.max(0,math.abs(pos.X-center.X)-size.X/2)
    local z=math.max(0,math.abs(pos.Z-center.Z)-size.Z/2)
    return math.abs(pos.Y-center.Y-size.Y/2)<=5 and x*x+z*z<=6.5^2
end
function I.version(objects,versions,actor,key)
    local function stamp(at)
        local item=objects[at]
        return (versions[at] or 0).."/"..(item and item.revision or 0)
    end
    return stamp("hand:"..actor)..":"..stamp(key)
end
-- Button one transfers an object. The function button never transfers a grill item.
-- The caller computes heldStage from the same cooking rules used on the server.
function I.intent(kind,held,item,def,heldStage,order)
    if kind=="bin" then return if held then nil else "Take" end
    if kind=="serve" then return nil,if order and held and held.state=="Wrapped" then "Serve" else nil end
    if kind=="trash" then return nil,if held then "Discard" else nil end
    if kind=="grill" then
        if item then return if held then nil else "Pick","Flip" end
        return if def and def.seconds then "Place" else nil
    end
    if kind=="prep" then
        if not held then
            if item and item.state=="Closed" then return "Pick" end
            if item and item.state=="Open" then return nil,"Clear" end
        elseif def and heldStage=="Ready" then
            if not item then return if held.definitionId=="Bread" then "Stack" else nil end
            if item.state=="Open" and #item.layers<12 then
                if def.sauce then return nil,"ApplySauce" end
                return "Stack"
            end
        end
    elseif kind=="wrap" then
        if held and (held.state=="Closed" or held.state=="Wrapped") and not item then return "Rest" end
        if not held and item then return "Pick",if item.state=="Closed" then "Wrap" else nil end
    elseif kind=="rest" then
        if held and not item then return "Rest" end
        if item and not held then return "Pick" end
    end
    return nil
end
return I
