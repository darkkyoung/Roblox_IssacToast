local Catalog={}
function Catalog.new()
    local ingredients={
        Greaser={tool=true,rgb={240,206,95}},EggMold={tool=true,rgb={170,186,194}},Batter={dose=true,rgb={255,213,54}},
        Bread={process="coat",seconds=3,rgb={243,192,119}}, CornEgg={process="mold",setAt=.75,seconds=5,rgb={255,221,78}},
        Ham={seconds=3,rgb={233,128,126}}, Cheddar={rgb={255,155,52}}, SweetSauce={sauce=true,rgb={210,146,84}},
    }
    local recipes,ids={},{}
    local sandwich=table.freeze({edge="Bread"})
    local function register(id,counts,base,guide,assembly)
        local edge=assembly and assembly.edge
        assert(not recipes[id] and type(id)=="string" and id~="")
        assert(next(counts) and base>0 and base<10000)
        if edge then assert(counts[edge]==2,"invalid sandwich ends") end
        for key,n in pairs(counts) do
            assert(ingredients[key] and n%1==0 and n>=1 and n<=16,"invalid ingredient/count")
        end
        -- A preference list, not an extra set of ingredient counts or a validation rule.
        local priority,seen={},{}
        for _,key in ipairs(guide or {}) do
            assert(counts[key] and key~=edge and not seen[key],"invalid guide key")
            table.insert(priority,key)
            seen[key]=true
        end
        local remaining={}
        for key in pairs(counts) do
            if key~=edge and not seen[key] then table.insert(remaining,key) end
        end
        table.sort(remaining)
        for _,key in ipairs(remaining) do table.insert(priority,key) end
        recipes[id]=table.freeze({ingredients=table.freeze(table.clone(counts)),baseScore=base,
            edge=edge,guide=table.freeze(priority)})
        table.insert(ids,id)
    end
    register("ham_cheese",{Bread=2,CornEgg=1,Ham=1,Cheddar=1,SweetSauce=1},100,
        {"CornEgg","Ham","Cheddar","SweetSauce"},sandwich)
    return {assembly=sandwich,register=register,ids=function() return table.clone(ids) end,recipe=function(id) return recipes[id] end,
        ingredient=function(key) return ingredients[key] end}
end
return Catalog
