-- Empty in production. Only the test composition root supplies fixtures.
return function()
    local registry={}
    return {
        register=function(id,install)
            assert(not registry[id] and type(install)=="function")
            registry[id]=install
        end,
        attach=function(enabled,subscribe)
            local seen={}
            for _,id in ipairs(enabled) do
                assert(not seen[id] and registry[id],"duplicate/missing incident")
                seen[id]=true
                registry[id](subscribe)
            end
        end,
    }
end
