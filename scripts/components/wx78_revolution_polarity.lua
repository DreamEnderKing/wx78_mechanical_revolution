local WX78RevolutionPolarity = Class(function(self, inst)
    self.inst = inst
    self.polarity = nil -- nil = auto (follows material levels), "shadow", "lunar"
end)

function WX78RevolutionPolarity:GetStoredPolarity()
    return self.polarity
end

function WX78RevolutionPolarity:GetEffectivePolarity()
    if self.polarity ~= nil then
        return self.polarity
    end

    local materials = self.inst.components ~= nil and self.inst.components.wx78_revolution_materials or nil
    if materials == nil then
        return nil
    end

    local stats = materials:GetStats()
    local shadow = stats ~= nil and stats.shadow_level or 0
    local lunar = stats ~= nil and stats.lunar_level or 0
    if shadow > lunar then
        return "shadow"
    elseif lunar > shadow then
        return "lunar"
    end

    return nil
end

function WX78RevolutionPolarity:SetStoredPolarity(polarity)
    if polarity ~= "shadow" and polarity ~= "lunar" then
        polarity = nil
    end
    if self.polarity == polarity then
        return
    end

    self.polarity = polarity
    self:SyncNetVar()
    self.inst:PushEvent("wx78_revolution_polarity_changed", { polarity = polarity })
end

function WX78RevolutionPolarity:TogglePolarity()
    -- auto -> shadow -> lunar -> auto
    local next_polarity = self.polarity == nil and "shadow"
        or self.polarity == "shadow" and "lunar"
        or nil
    self:SetStoredPolarity(next_polarity)
end

function WX78RevolutionPolarity:GetLifestealMultiplier()
    if self:GetEffectivePolarity() ~= "shadow" then
        return 1
    end

    local materials = self.inst.components ~= nil and self.inst.components.wx78_revolution_materials or nil
    local stats = materials ~= nil and materials:GetStats() or nil
    return 1 + ((stats ~= nil and stats.shadow_level or 0) / 5)
end

function WX78RevolutionPolarity:SyncNetVar()
    local net = self.inst._wx78_revolution_polarity_net
    if net ~= nil then
        net:set(self.polarity == "shadow" and 1 or self.polarity == "lunar" and 2 or 0)
    end
end

function WX78RevolutionPolarity:OnSave()
    return { polarity = self.polarity }
end

function WX78RevolutionPolarity:OnLoad(data)
    if data ~= nil and data.polarity ~= nil then
        self.polarity = data.polarity == "shadow" and "shadow"
            or data.polarity == "lunar" and "lunar"
            or nil
        self:SyncNetVar()
    end
end

return WX78RevolutionPolarity
