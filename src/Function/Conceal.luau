local Conceal = {}

function Conceal.Register(instance: any): ()
    if typeof(instance) ~= "Instance" then
        return
    end
    pcall(function()
        (instance :: Instance):SetAttribute("GDHUI", true)
    end)
end

function Conceal.Install(): ()
end

return Conceal
