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
        add((id=="SweetSauce" and "SauceBin_" or "IngredientBin_")..id,"bin",id=="CornEgg" and "Batter" or id)
    end
    add("GreaserRack","bin","Greaser");add("MoldRack","bin","EggMold")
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
-- Primary works the target; recovery removes the object independently of cook state.
-- The caller computes heldStage from the same cooking rules used on the server.
function I.intent(kind,held,item,def,heldStage,order,surface)
    surface=surface or {}
    if kind=="bin" then
        if not held then return "Take" end
        if def and def.tool then return if held.definitionId==surface.supply then "ReturnTool" else "Take" end
        return nil
    end
    if kind=="serve" then return if order and held and held.state=="Wrapped" then "Serve" else nil end
    if kind=="trash" then return if held then "Discard" else nil end
    if kind=="grill" then
        if item then
            if item.definitionId=="EggMold" then
                if held and def and def.dose then return "Pour" end
                return nil,if not held then "Pick" else nil
            elseif item.moldId then return nil,if not held and surface.set then "Unmold" else nil
            elseif not held then return if not item.layers then "Flip" else nil,"Pick"
            elseif def and not def.tool and not def.dose and heldStage=="Ready" and
                ((item.state=="Open" and #item.layers<12) or (item.definitionId==surface.edge and surface.ready)) then
                return if def.sauce then "ApplySauce" else "Stack"
            end
            return nil
        end
        if held and held.layers and held.state~="Wrapped" then return "Rest" end
        if def and def.tool then
            if held.definitionId=="Greaser" and not surface.coated then return "Grease" end
            if held.definitionId=="EggMold" then return "Mount" end
        end
        return if def and def.seconds and (def.process~="coat" or held.buttered or surface.coated) then "Place" else nil
    end
    if kind=="prep" then
        if not held then
            if item then return nil,"Pick" end
        elseif held.layers and held.state~="Wrapped" and not item then return "Rest"
        elseif def and not def.tool and not def.dose and heldStage=="Ready" then
            if not item then return if held.definitionId==(surface.edge or "Bread") then "Stack" else nil end
            if item.state=="Open" and #item.layers<12 then
                if def.sauce then return "ApplySauce" end
                return "Stack"
            end
        end
    elseif kind=="wrap" then
        if held and (held.state=="Closed" or held.state=="Wrapped") and not item then return "Rest" end
        if not held and item then return if item.state=="Closed" then "Wrap" else nil,"Pick" end
    elseif kind=="rest" then
        if held and not item then return "Rest" end
        if item and (not held or (def and def.tool)) then return nil,"Pick" end
    end
    return nil
end
return I
