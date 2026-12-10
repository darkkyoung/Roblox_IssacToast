-- Portable schema. The names of models, their parent folders and world axes carry no semantics.
local P={}
P.tag="ToastStation"
P.allowed={
    grill="Place Flip Pick Rest Grease Mount Pour Unmold Stack ApplySauce",
    bin="Take ReturnTool",prep="Stack ApplySauce Pick Rest",wrap="Wrap Pick Rest",rest="Rest Pick",
    trash="Discard",serve="Serve",handoff="Serve",player_spawn="Spawn",customer_spawn="Route",customer_queue="Route",
}
function P.inspect(model,catalog)
    assert(model:IsA("Model"),"tag a Model")
    local kind=model:GetAttribute("StationType");local id=model:GetAttribute("StationId")
    assert(type(id)=="string" and #id<=32 and id:match("^[%w_-]+$"),"invalid StationId")
    assert(P.allowed[kind],"unknown StationType")
    assert(model.PrimaryPart and model.PrimaryPart:IsDescendantOf(model),"missing pivot PrimaryPart")
    local ing=model:GetAttribute("IngredientId");local actions={}
    if kind=="bin" then
        local def=catalog.ingredient(ing)
        assert(def and ing~="CornEgg","unknown supply or pre-cooked egg")
    end
    local advertised=model:GetAttribute("Capabilities")
    assert(type(advertised)=="string","missing Capabilities")
    for a in advertised:gmatch("%S+") do
        assert((" "..P.allowed[kind].." "):find(" "..a.." ",1,true),"capability outside station type")
        if a=="ReturnTool" then assert(catalog.ingredient(ing).tool,"return only reusable tools") end
        actions[a]=true
    end
    assert(next(actions),"empty capabilities")
    local product=model:GetAttribute("ProductId")
    if kind=="serve" or kind=="handoff" then assert(product and catalog.recipe(product),"unknown ProductId") end
    local folder=assert(model:FindFirstChild("Slots"),"missing Slots");local slots={}
    for _,p in ipairs(folder:GetChildren()) do
        assert(p:IsA("BasePart") and p.Anchored and p.CanQuery and p.Name:match("^Slot%d%d$") and not slots[p.Name],"invalid/duplicate slot")
        local marker=p:FindFirstChild("InteractionTarget")
        assert(marker and marker:IsA("Attachment"),"missing InteractionTarget attachment")
        slots[p.Name]=p
    end
    assert(next(slots),"empty Slots")
    return {id=id,type=kind,ingredient=ing,product=product,capabilities=actions,slots=slots,model=model}
end
function P.within(pos,part)
    local q=part.CFrame:PointToObjectSpace(pos);local h=part.Size*.5
    local dx=math.max(0,math.abs(q.X)-h.X);local dz=math.max(0,math.abs(q.Z)-h.Z)
    return math.abs(q.Y-h.Y)<=5 and dx*dx+dz*dz<=6.5^2
end
return P
