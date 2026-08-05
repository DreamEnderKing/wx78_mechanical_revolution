local MaterialDefs = require("mechanical_revolution/material_defs")

local WX78RevolutionMaterials = Class(function(self, inst)
    self.inst = inst
    self.amounts = {}
    self.dirty = true

    for prefab in pairs(MaterialDefs.MATERIALS) do
        self.amounts[prefab] = 0
    end
end)

function WX78RevolutionMaterials:GetAmount(prefab)
    return self.amounts[prefab] or 0
end

function WX78RevolutionMaterials:GetMax(prefab)
    local def = MaterialDefs.MATERIALS[prefab]
    return def ~= nil and def.max or 0
end

function WX78RevolutionMaterials:IsKnownMaterial(prefab)
    return MaterialDefs.MATERIALS[prefab] ~= nil
end

function WX78RevolutionMaterials:IsFull(prefab)
    return self:GetAmount(prefab) >= self:GetMax(prefab)
end

function WX78RevolutionMaterials:GetNeeded(prefab)
    return math.max(self:GetMax(prefab) - self:GetAmount(prefab), 0)
end

function WX78RevolutionMaterials:AddMaterial(prefab, amount)
    if not self:IsKnownMaterial(prefab) then
        return 0
    end

    local old = self:GetAmount(prefab)
    local new = math.min(old + (amount or 1), self:GetMax(prefab))
    self.amounts[prefab] = new

    local accepted = new - old
    if accepted > 0 then
        self.dirty = true
        self:SyncNetVars()
        self.inst:PushEvent("wx78_revolution_materials_changed", { prefab = prefab, amount = accepted })
    end
    return accepted
end

function WX78RevolutionMaterials:RemoveMaterial(prefab, amount)
    if not self:IsKnownMaterial(prefab) then
        return 0
    end

    local old = self:GetAmount(prefab)
    local new = math.max(old - (amount or 1), 0)
    self.amounts[prefab] = new

    local removed = old - new
    if removed > 0 then
        self.dirty = true
        self:SyncNetVars()
        self.inst:PushEvent("wx78_revolution_materials_changed", { prefab = prefab, amount = -removed })
    end
    return removed
end

function WX78RevolutionMaterials:SyncNetVars()
    if self.inst._wx78_revolution_material_nets == nil then
        return
    end

    for prefab in pairs(MaterialDefs.MATERIALS) do
        local netvar = self.inst._wx78_revolution_material_nets[prefab]
        if netvar ~= nil then
            netvar:set(math.min(self:GetAmount(prefab), 255))
        end
    end
end

function WX78RevolutionMaterials:GetStats()
    if self.dirty or self.stats == nil then
        self.stats = MaterialDefs.GetStats(self)
        self.dirty = false
    end
    return self.stats
end

function WX78RevolutionMaterials:OnSave()
    return { amounts = self.amounts }
end

function WX78RevolutionMaterials:OnLoad(data)
    if data ~= nil and data.amounts ~= nil then
        for prefab in pairs(MaterialDefs.MATERIALS) do
            self.amounts[prefab] = math.min(data.amounts[prefab] or 0, self:GetMax(prefab))
        end
        self.dirty = true
        self:SyncNetVars()
    end
end

return WX78RevolutionMaterials
