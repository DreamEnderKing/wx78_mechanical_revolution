local EquipmentRepair = require("mechanical_revolution/equipment_repair")

local ENABLE_PASSIVES = GetModConfigData("material_passives") ~= false
local ENABLE_EQUIPMENT_REPAIR = GetModConfigData("equipment_repair") ~= false

local SANITY_AURA_SOURCE = "wx78_mechanical_revolution_moonrock"
local WATERPROOF_SOURCE = "wx78_mechanical_revolution_waterproof"
local PLANAR_DAMAGE_SOURCE = "wx78_mechanical_revolution_planar_damage"
local NONSLIP_SOURCE = "wx78_mechanical_revolution_twigs"

local function GetMaterials(inst)
    return inst.components ~= nil and inst.components.wx78_revolution_materials or nil
end

local function GetStats(inst)
    local materials = GetMaterials(inst)
    return materials ~= nil and materials:GetStats() or nil
end

local function UpdateSanityAuraModifier(inst)
    if not ENABLE_PASSIVES then
        return
    end

    local stats = GetStats(inst)
    if inst.components.sanity == nil then
        return
    end

    if stats ~= nil and stats.sanity_neg_aura_mult < 1 then
        inst.components.sanity.neg_aura_modifiers:SetModifier(SANITY_AURA_SOURCE, stats.sanity_neg_aura_mult)
    else
        inst.components.sanity.neg_aura_modifiers:RemoveModifier(SANITY_AURA_SOURCE)
    end
end

local function UpdateWaterproofModifier(inst)
    if not ENABLE_PASSIVES then
        return
    end

    local stats = GetStats(inst)
    if inst.components.moisture == nil then
        return
    end

    local waterproof = stats ~= nil and stats.waterproof or 0
    if waterproof > 0 then
        inst.components.moisture.waterproofnessmodifiers:SetModifier(WATERPROOF_SOURCE, math.min(waterproof, 1))
    else
        inst.components.moisture.waterproofnessmodifiers:RemoveModifier(WATERPROOF_SOURCE)
    end
end

local function UpdatePlanarDamageModifier(inst)
    if not ENABLE_PASSIVES then
        return
    end

    local stats = GetStats(inst)
    if stats ~= nil and (stats.planar_damage or 0) > 0 and inst.components.planardamage == nil then
        inst:AddComponent("planardamage")
    end

    if inst.components.planardamage == nil then
        return
    end

    local planar_damage = stats ~= nil and stats.planar_damage or 0
    if planar_damage > 0 then
        inst.components.planardamage:AddBonus(PLANAR_DAMAGE_SOURCE, planar_damage)
    else
        inst.components.planardamage:RemoveBonus(PLANAR_DAMAGE_SOURCE)
    end
end

local function UpdateNonSlipModifier(inst)
    if not ENABLE_PASSIVES then
        return
    end

    local materials = GetMaterials(inst)
    local enabled = materials ~= nil and materials:IsFull("twigs")

    if enabled and inst.components.nonslipgrituser == nil then
        inst:AddComponent("nonslipgrituser")
    end

    if inst.components.nonslipgrituser == nil then
        return
    end

    if enabled then
        inst.components.nonslipgrituser:AddSource(NONSLIP_SOURCE)
    else
        inst.components.nonslipgrituser:RemoveSource(NONSLIP_SOURCE)
    end
end

local function WrapKnockback(inst)
    if inst._wx78_revolution_knockback_wrapped then
        return
    end
    inst._wx78_revolution_knockback_wrapped = true

    local old_push_event = inst.PushEvent
    inst.PushEvent = function(inst, event, data, ...)
        if event == "knockback" then
            local stats = GetStats(inst)
            local resist = stats ~= nil and math.clamp(stats.knockback_resist or 0, 0, 0.95) or 0
            if resist > 0 and data ~= nil then
                data.strengthmult = (data.strengthmult or 1) * (1 - resist)
            end
        end
        return old_push_event(inst, event, data, ...)
    end
end

local function OnMaterialsChanged(inst)
    UpdateSanityAuraModifier(inst)
    UpdateWaterproofModifier(inst)
    UpdatePlanarDamageModifier(inst)
    UpdateNonSlipModifier(inst)
end

local function AttachWX78(inst)
    if not TheWorld.ismastersim then
        return
    end

    if inst.components.wx78_revolution_materials == nil then
        inst:AddComponent("wx78_revolution_materials")
    end

    WrapKnockback(inst)
    inst:ListenForEvent("wx78_revolution_materials_changed", OnMaterialsChanged)
    inst:DoTaskInTime(0, function()
        UpdateSanityAuraModifier(inst)
        UpdateWaterproofModifier(inst)
        UpdatePlanarDamageModifier(inst)
        UpdateNonSlipModifier(inst)
        if ENABLE_EQUIPMENT_REPAIR then
            EquipmentRepair.Start(inst)
        end
    end)
end

AddPrefabPostInit("wx78", AttachWX78)

AddComponentPostInit("combat", function(self)
    local old_get_attacked = self.GetAttacked
    function self:GetAttacked(attacker, damage, weapon, stimuli, spdamage, ...)
        local stats = ENABLE_PASSIVES and GetStats(self.inst) or nil
        if stats ~= nil and damage ~= nil then
            damage = math.max(damage - (stats.flat_defense or 0), 0)
            damage = damage * (1 - math.clamp(stats.physical_absorb or 0, 0, 0.95))
        end
        return old_get_attacked(self, attacker, damage, weapon, stimuli, spdamage, ...)
    end
end)
