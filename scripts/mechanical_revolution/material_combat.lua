local ENABLE_PASSIVES = GetModConfigData("material_passives") ~= false

local function GetMaterials(inst)
    return inst.components ~= nil and inst.components.wx78_revolution_materials or nil
end

local function Ratio(materials, prefab)
    local max = materials ~= nil and materials:GetMax(prefab) or 0
    return max > 0 and math.min(materials:GetAmount(prefab), max) / max or 0
end

local function TryFreeze(target)
    if target ~= nil and target.components ~= nil and target.components.freezable ~= nil then
        target.components.freezable:AddColdness(1)
        target.components.freezable:SpawnShatterFX()
    end
end

local function TrySleep(target)
    if target == nil or target.components == nil then
        return
    end

    if target.components.sleeper ~= nil then
        target.components.sleeper:AddSleepiness(1, 10)
    elseif target.components.grogginess ~= nil then
        target.components.grogginess:AddGrogginess(1, 10)
    end
end

local function OnHitOther(inst, data)
    if not ENABLE_PASSIVES or data == nil or data.target == nil then
        return
    end

    local damage = data.damageresolved or data.damage or 0
    if damage <= 0 then
        return
    end

    local target = data.target
    local materials = GetMaterials(inst)
    if materials == nil then
        return
    end

    local red_ratio = Ratio(materials, "redgem")
    if red_ratio > 0 and inst.components.health ~= nil and not inst.components.health:IsDead() then
        local polarity = inst.components ~= nil and inst.components.wx78_revolution_polarity or nil
        local lifesteal_mult = polarity ~= nil and polarity:GetLifestealMultiplier() or 1
        inst.components.health:DoDelta(damage * 0.05 * red_ratio * lifesteal_mult, false, "wx78_revolution_redgem")
    end

    local blue_amount = materials:GetAmount("bluegem")
    if blue_amount >= 5 then
        local threshold = blue_amount >= materials:GetMax("bluegem") and 5 or 10
        inst._wx78_revolution_freeze_hits = (inst._wx78_revolution_freeze_hits or 0) + 1
        if inst._wx78_revolution_freeze_hits >= threshold then
            inst._wx78_revolution_freeze_hits = 0
            TryFreeze(target)
        end
    end

    if materials:IsFull("purplegem") then
        inst._wx78_revolution_sleep_hits = (inst._wx78_revolution_sleep_hits or 0) + 1
        if inst._wx78_revolution_sleep_hits >= 10 then
            inst._wx78_revolution_sleep_hits = 0
            TrySleep(target)
        end
    end

    local yellow_ratio = Ratio(materials, "yellowgem")
    if yellow_ratio > 0 and inst.components.hunger ~= nil and target.components.health ~= nil then
        local maxhealth = target.components.health.maxhealth or 0
        target:DoTaskInTime(0, function(target)
            if inst:IsValid()
                and target:IsValid()
                and inst.components.hunger ~= nil
                and target.components.health ~= nil
                and target.components.health:IsDead()
            then
                inst.components.hunger:DoDelta(maxhealth * 0.05 * yellow_ratio)
            end
        end)
    end
end

local function AttachWX78(inst)
    if TheWorld.ismastersim then
        inst:ListenForEvent("onhitother", OnHitOther)
    end
end

AddPrefabPostInit("wx78", AttachWX78)
