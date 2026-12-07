local Catalog={}
function Catalog.new()
    local ingredients={
        Bread={seconds=3,rgb={243,192,119}}, CornEgg={seconds=5,rgb={255,221,78}},
        Ham={seconds=3,rgb={233,128,126}}, Cheddar={rgb={255,155,52}}, SweetSauce={sauce=true,rgb={210,146,84}},
    }
    local recipes,ids={},{}
    local function register(id,counts,base,guide)
        assert(not recipes[id] and type(id)=="string" and id~="")
        assert(counts.Bread==2 and base>0 and base<10000)
        for key,n in pairs(counts) do
            assert(ingredients[key] and n%1==0 and n>=1 and n<=16,"invalid ingredient/count")
        end
        -- A preference list, not an extra set of ingredient counts or a validation rule.
        local priority,seen={},{}
        for _,key in ipairs(guide or {}) do
            assert(counts[key] and key~="Bread" and not seen[key],"invalid guide key")
            table.insert(priority,key)
            seen[key]=true
        end
        local remaining={}
        for key in pairs(counts) do
            if key~="Bread" and not seen[key] then table.insert(remaining,key) end
        end
        table.sort(remaining)
        for _,key in ipairs(remaining) do table.insert(priority,key) end
        recipes[id]=table.freeze({ingredients=table.freeze(table.clone(counts)),baseScore=base,
            guide=table.freeze(priority)})
        table.insert(ids,id)
    end
    register("ham_cheese",{Bread=2,CornEgg=1,Ham=1,Cheddar=1,SweetSauce=1},100,
        {"CornEgg","Ham","Cheddar","SweetSauce"})
    return {register=register,ids=function() return table.clone(ids) end,recipe=function(id) return recipes[id] end,
        ingredient=function(key) return ingredients[key] end}
end
return Catalog
