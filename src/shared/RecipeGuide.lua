-- Read-only projection. AssemblyRules still compares the unordered filling multiset.
return function(catalog,id)
    local recipe=assert(catalog.recipe(id))
    local rows,layers={},{}
    local function row(key)
        local def=catalog.ingredient(key)
        local count=recipe.ingredients[key]
        table.insert(rows,{id=key,count=count,seconds=def.seconds,sauce=def.sauce,rgb=def.rgb})
        return count
    end
    if recipe.edge then row(recipe.edge);table.insert(layers,recipe.edge) end
    local sauce=false
    for _,key in ipairs(recipe.guide) do
        local quantity=row(key)
        if catalog.ingredient(key).sauce then sauce=true end
        for _=1,quantity do table.insert(layers,key) end
    end
    if recipe.edge then table.insert(layers,recipe.edge) end
    return {id=id,edge=recipe.edge,rows=rows,layers=layers,sauce=sauce}
end
