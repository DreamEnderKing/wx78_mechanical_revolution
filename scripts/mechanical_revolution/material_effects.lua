local EquipmentRepair = require("mechanical_revolution/equipment_repair")

local ENABLE_PASSIVES = GetModConfigData("material_passives") ~= false
local ENABLE_EQUIPMENT_REPAIR = GetModConfigData("equipment_repair") ~= false

local SANITY_AURA_SOURCE = "wx78_mechanical_revolution_moonrock"
local WATERPROOF_SOURCE = "wx78_mechanical_revolution_waterproof"
local PLANAR_DAMAGE_SOURCE = "wx78_mechanical_revolution_planar_damage"
local NONSLIP_SOURCE = "wx78_mechanical_revolution_twigs"
local ORANGE_SPEED_SOURCE = "wx78_mechanical_revolution_orangegem"
local NIGHTVISION_SOURCE = "wx78_mechanical_revolution_orangegem"
local GEAR_DAMAGE_SOURCE = "wx78_mechanical_revolution_gears"
local ALIGNMENT_SOURCE = "wx78_mechanical_revolution_alignment"

local function GetMaterials(inst)
    if inst.components ~= nil and inst.components.wx78_revolution_materials ~= nil then
        return inst.components.wx78_revolution_materials
    end

    -- Client-side fallback: read material counts from netvars directly.
    if not TheWorld.ismastersim and inst._wx78_revolution_material_nets ~= nil then
        -- Build a lightweight materials-like table from netvar values.
        local nets = inst._wx78_revolution_material_nets
        local MaterialDefs = require("mechanical_revolution/material_defs")
        local amounts = {}
        for prefab in pairs(MaterialDefs.MATERIALS) do
            local netvar = nets[prefab]
            amounts[prefab] = netvar ~= nil and netvar:value() or 0
        end
        return {
            amounts = amounts,
            GetAmount = function(self, prefab)
                return self.amounts[prefab] or 0
            end,
            GetMax = function(self, prefab)
                local def = MaterialDefs.MATERIALS[prefab]
                return def ~= nil and def.max or 0
            end,
            IsFull = function(self, prefab)
                return self:GetAmount(prefab) >= self:GetMax(prefab)
            end,
        }
    end

    return nil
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
        inst.components.nonslipgrituser:AddSource(inst, NONSLIP_SOURCE)
    else
        inst.components.nonslipgrituser:RemoveSource(inst, NONSLIP_SOURCE)
    end
end

local function UpdateOrangeGemModifier(inst)
    local materials = GetMaterials(inst)
    local enabled = ENABLE_PASSIVES and materials ~= nil and materials:IsFull("orangegem")
    local isnight = TheWorld.state.isnight and not TheWorld.state.isfullmoon

    if inst.components.locomotor ~= nil then
        if enabled then
            inst.components.locomotor:SetExternalSpeedMultiplier(inst, ORANGE_SPEED_SOURCE, 1.3)
        else
            inst.components.locomotor:RemoveExternalSpeedMultiplier(inst, ORANGE_SPEED_SOURCE)
        end
    end

    if inst.components.playervision ~= nil then
        if enabled and isnight then
            inst.components.playervision:PushForcedNightVision(NIGHTVISION_SOURCE, 2, nil, nil, nil, true)
        else
            inst.components.playervision:PopForcedNightVision(NIGHTVISION_SOURCE)
        end
    end
end

local function UpdateGreenGemModifier(inst)
    local materials = GetMaterials(inst)
    if inst.components.builder == nil then
        return
    end

    if ENABLE_PASSIVES and materials ~= nil and materials:IsFull("greengem") then
        inst.components.builder.ingredientmod = math.min(inst.components.builder.ingredientmod or 1, TUNING.GREENAMULET_INGREDIENTMOD)
    elseif inst.components.inventory == nil
        or inst.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY) == nil
        or inst.components.inventory:GetEquippedItem(EQUIPSLOTS.BODY).prefab ~= "greenamulet"
    then
        inst.components.builder.ingredientmod = 1
    end
end

local function UpdateGearDamageModifier(inst)
    local stats = GetStats(inst)
    if inst.components.combat == nil then
        return
    end

    local mult = ENABLE_PASSIVES and stats ~= nil and (1 + (stats.gear_damage_mult_bonus or 0)) or 1
    if mult > 1 then
        inst.components.combat.externaldamagemultipliers:SetModifier(GEAR_DAMAGE_SOURCE, mult)
    else
        inst.components.combat.externaldamagemultipliers:RemoveModifier(GEAR_DAMAGE_SOURCE)
    end
end

local function UpdateAlignmentModifiers(inst)
    if not ENABLE_PASSIVES then
        return
    end

    local stats = GetStats(inst)
    local polarity = inst.components ~= nil and inst.components.wx78_revolution_polarity or nil

    local bonus_tag, resist_tag, damage_mult, resist_mult
    if polarity ~= nil and polarity.GetEffectivePolarity ~= nil then
        local effective = polarity:GetEffectivePolarity()
        if effective == "shadow" then
            local level = stats ~= nil and stats.shadow_level or 0
            if level > 0 then
                bonus_tag, resist_tag = "lunar_aligned", "shadow_aligned"
                damage_mult = 1 + 0.04 * level
                resist_mult = 1 - 0.04 * level
            end
        elseif effective == "lunar" then
            local level = stats ~= nil and stats.lunar_level or 0
            if level > 0 then
                bonus_tag, resist_tag = "shadow_aligned", "lunar_aligned"
                damage_mult = 1 + 0.04 * level
                resist_mult = 1 - 0.04 * level
            end
        end
    else
        -- Fallback without the polarity system: vanilla material delta logic.
        bonus_tag = stats ~= nil and stats.alignment_bonus_tag or nil
        resist_tag = stats ~= nil and stats.alignment_resist_tag or nil
        damage_mult = stats ~= nil and stats.alignment_damage_mult or 1
        resist_mult = stats ~= nil and stats.alignment_resist_mult or 1
    end

    if bonus_tag ~= nil and inst.components.damagetypebonus == nil then
        inst:AddComponent("damagetypebonus")
    end
    if resist_tag ~= nil and inst.components.damagetyperesist == nil then
        inst:AddComponent("damagetyperesist")
    end

    if inst.components.damagetypebonus ~= nil then
        inst.components.damagetypebonus:RemoveBonus("shadow_aligned", inst, ALIGNMENT_SOURCE)
        inst.components.damagetypebonus:RemoveBonus("lunar_aligned", inst, ALIGNMENT_SOURCE)
        if bonus_tag ~= nil then
            inst.components.damagetypebonus:AddBonus(bonus_tag, inst, damage_mult, ALIGNMENT_SOURCE)
        end
    end

    if inst.components.damagetyperesist ~= nil then
        inst.components.damagetyperesist:RemoveResist("shadow_aligned", inst, ALIGNMENT_SOURCE)
        inst.components.damagetyperesist:RemoveResist("lunar_aligned", inst, ALIGNMENT_SOURCE)
        if resist_tag ~= nil then
            inst.components.damagetyperesist:AddResist(resist_tag, inst, resist_mult, ALIGNMENT_SOURCE)
        end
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
    UpdateOrangeGemModifier(inst)
    UpdateGreenGemModifier(inst)
    UpdateGearDamageModifier(inst)
    UpdateAlignmentModifiers(inst)
end

local function AttachWX78Server(inst)
    if inst.components.wx78_revolution_materials == nil then
        inst:AddComponent("wx78_revolution_materials")
    end
    inst.components.wx78_revolution_materials:SyncNetVars()

    WrapKnockback(inst)
    inst:WatchWorldState("isnight", function(inst)
        UpdateOrangeGemModifier(inst)
    end)
    inst:WatchWorldState("isfullmoon", function(inst)
        UpdateOrangeGemModifier(inst)
    end)
    inst:ListenForEvent("wx78_revolution_materials_changed", OnMaterialsChanged)
    inst:ListenForEvent("equip", UpdateGreenGemModifier)
    inst:ListenForEvent("unequip", UpdateGreenGemModifier)
    inst:DoTaskInTime(0, function()
        UpdateSanityAuraModifier(inst)
        UpdateWaterproofModifier(inst)
        UpdatePlanarDamageModifier(inst)
        UpdateNonSlipModifier(inst)
        UpdateOrangeGemModifier(inst)
        UpdateGreenGemModifier(inst)
        UpdateGearDamageModifier(inst)
        UpdateAlignmentModifiers(inst)
        if ENABLE_EQUIPMENT_REPAIR then
            EquipmentRepair.Start(inst)
        end
    end)
end

local function AttachWX78Client(inst)
    inst:WatchWorldState("isnight", function(inst)
        UpdateOrangeGemModifier(inst)
    end)
    inst:WatchWorldState("isfullmoon", function(inst)
        UpdateOrangeGemModifier(inst)
    end)
    inst:ListenForEvent("wx78_revolution_materials_changed", function(inst)
        UpdateOrangeGemModifier(inst)
    end)
    inst:DoTaskInTime(0, function()
        UpdateOrangeGemModifier(inst)
    end)
end

local function AttachWX78(inst)
    if inst._wx78_revolution_material_nets == nil then
        inst._wx78_revolution_material_nets = {}
        for _, prefab in ipairs(require("mechanical_revolution/material_defs").ORDER) do
            inst._wx78_revolution_material_nets[prefab] = net_byte(inst.GUID, "wx78_revolution_material_" .. prefab, "wx78_revolution_materials_dirty")
        end
    end

    if TheWorld.ismastersim then
        AttachWX78Server(inst)
    else
        AttachWX78Client(inst)
    end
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

AddComponentPostInit("upgrademoduleowner", function(self)
    local old_get_module_type_count = self.GetModuleTypeCount
    function self:GetModuleTypeCount(moduletype, ...)
        local count = old_get_module_type_count(self, moduletype, ...)
        local stats = ENABLE_PASSIVES and GetStats(self.inst) or nil
        if stats ~= nil and (stats.circuit_count_mult_bonus or 0) > 0 then
            count = count * (1 + stats.circuit_count_mult_bonus)
        end
        return count
    end
end)
