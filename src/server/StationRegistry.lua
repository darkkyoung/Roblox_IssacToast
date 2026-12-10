return function(catalog)
    local definitions,slots={},{}
    local function register(id,kind,actions,keys,ingredient)
        assert(not definitions[id] and #keys>0 and next(actions))
        if ingredient then assert(catalog.ingredient(ingredient),"unknown supply") end
        local checks={}
        for _,key in ipairs(keys) do
            assert(not slots[key] and not checks[key],"duplicate slot")
            checks[key]=true
        end
        local station=table.freeze({stationId=id,type=kind,capabilities=table.freeze(table.clone(actions)),
            slotIds=table.freeze(table.clone(keys)),ingredient=ingredient,enabled=true})
        definitions[id]=station
        for _,key in ipairs(keys) do slots[key]=station end
    end
    for _,id in ipairs({"GrillA","GrillB"}) do
        local keys={}
        for i=1,6 do table.insert(keys,id..string.format("/Slot%02d",i)) end
        register(id,"grill",{Place=true,Flip=true,Pick=true,Rest=true,Grease=true,Mount=true,Pour=true,Unmold=true,Stack=true,ApplySauce=true},keys)
    end
    for _,id in ipairs({"PrepA","PrepB"}) do register(id,"prep",{Stack=true,ApplySauce=true,Pick=true,Clear=true,Rest=true},{id}) end
    for _,id in ipairs({"Bread","CornEgg","Ham","Cheddar","SweetSauce"}) do
        local name=(id=="SweetSauce" and "SauceBin_" or "IngredientBin_")..id
        register(name,"bin",{Take=true},{name},id=="CornEgg" and "Batter" or id)
    end
    for name,id in pairs({GreaserRack="Greaser",MoldRack="EggMold"}) do
        register(name,"bin",{Take=true,ReturnTool=true},{name},id)
    end
    for _,id in ipairs({"RestA","RestB"}) do register(id,"rest",{Rest=true,Pick=true},{id}) end
    register("WrapStation","wrap",{Rest=true,Wrap=true,Pick=true},{"WrapStation"})
    register("ServeStation","serve",{Serve=true},{"ServeStation"})
    register("Trash","trash",{Discard=true},{"Trash"})
    return {register=register,get=function(key) return slots[key] end,all=function() return table.clone(slots) end}
end
