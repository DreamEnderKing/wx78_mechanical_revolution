local WX78RevolutionMaterialItem = Class(function(self, inst)
    self.inst = inst
end)

function WX78RevolutionMaterialItem:CanApplyTo(doer)
    return doer ~= nil
        and doer.prefab == "wx78"
        and doer.components ~= nil
        and doer.components.wx78_revolution_materials ~= nil
        and doer.components.wx78_revolution_materials:IsKnownMaterial(self.inst.prefab)
        and not doer.components.wx78_revolution_materials:IsFull(self.inst.prefab)
end

function WX78RevolutionMaterialItem:OnApplied(doer)
    if not self:CanApplyTo(doer) then
        return false
    end

    local materials = doer.components.wx78_revolution_materials
    local needed = materials:GetNeeded(self.inst.prefab)
    local accepted = 1

    if self.inst.components.stackable ~= nil then
        accepted = math.min(self.inst.components.stackable:StackSize(), needed)
        self.inst.components.stackable:Get(accepted):Remove()
    else
        accepted = math.min(accepted, needed)
        self.inst:Remove()
    end

    materials:AddMaterial(self.inst.prefab, accepted)

    if doer.components.talker ~= nil then
        local left = materials:GetNeeded(self.inst.prefab)
        doer.components.talker:Say(left > 0 and ("材料增强剩余 " .. tostring(left)) or "材料增强完成")
    end

    return true
end

return WX78RevolutionMaterialItem
