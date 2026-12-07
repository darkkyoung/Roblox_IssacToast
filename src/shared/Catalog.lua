local Catalog={}
function Catalog.new()
    local ingredients={
        Bread={seconds=3,rgb={243,192,119}}, CornEgg={seconds=5,rgb={255,221,78}},
        Ham={seconds=3,rgb={233,128,126}}, Cheddar={rgb={255,155,52}}, SweetSauce={rgb={210,146,84}},
    }
    local recipes={}
    local function register(id,counts,base)
        assert(not recipes[id] and type(id)=="string" and id~="")
        assert(counts.Bread==2 and base>0 and base<10000)
        for key,n in pairs(counts) do
            assert(ingredients[key] and n%1==0 and n>=1 and n<=16,"invalid ingredient/count")
        end
        recipes[id]=table.freeze({ingredients=table.freeze(table.clone(counts)),baseScore=base})
    end
    register("ham_cheese",{Bread=2,CornEgg=1,Ham=1,Cheddar=1,SweetSauce=1},100)
    return {register=register,recipe=function(id) return recipes[id] end,
        ingredient=function(key) return ingredients[key] end}
end
return Catalog
