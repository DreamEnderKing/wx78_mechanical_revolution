local Keybinds = {}

function Keybinds.GetConfiguredKey(configured_key, default_key)
    local key = configured_key

    if key == nil then
        key = default_key
    end

    if key == false or key == 0 then
        return nil
    end

    return key
end

function Keybinds.AddKeyUpHandler(configured_key, default_key, fn)
    if TheInput == nil then
        return nil
    end

    local key = Keybinds.GetConfiguredKey(configured_key, default_key)
    if key == nil then
        return false
    end

    return TheInput:AddKeyUpHandler(key, fn)
end

return Keybinds
