-- Ordered layers, but fillings are compared as a multiset.
return function(layers,recipe,catalog,cooking,level,now)
    if #layers==0 or (recipe.edge and (layers[1].definitionId~=recipe.edge or layers[#layers].definitionId~=recipe.edge)) then return false end
    local counts,seen={},{}
    local quality=1
    for _,item in ipairs(layers) do
        local key=item.definitionId
        if seen[item.itemId] or not recipe.ingredients[key] then return false end
        seen[item.itemId]=true
        local state,a,b=cooking.evaluate(item,now,catalog.ingredient(key),level)
        if state~="Ready" then return false end
        quality=math.min(quality,1-math.abs(a-1),1-math.abs(b-1))
        counts[key]=(counts[key] or 0)+1
    end
    for id,n in pairs(recipe.ingredients) do if counts[id]~=n then return false end end
    return true,math.clamp(quality,0,1)
end
