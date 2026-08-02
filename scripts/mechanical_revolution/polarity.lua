--[[
    Alignment polarity system (暗影倾向 / 月亮倾向).

    One master config switch: polarity_enhancement.
    The in-game toggle lives in the material panel (client) and calls the
    "wx78_revolution/toggle_polarity" mod RPC. The stored choice is saved per
    player (nil = auto, follows material levels; "shadow"; "lunar").

    Shadow tendency (from shadow level):
      - alignment: bonus damage vs lunar-aligned, reduced damage from shadow
      - crit chance on the body: 16%/level, max 80%, 2x regular damage
      - red gem lifesteal: x(1 + shadow/5), x2 at full shadow
      - crit work: 4%/level, max 20% (Wolfgang-style instant work)
      - shadow affinity: at shadow >= 3 the player is ignored by shadow
        creatures (Bone Helm mechanic: shadowdominance tags)

    Lunar tendency (from lunar level):
      - alignment: bonus damage vs shadow-aligned, reduced damage from lunar
      - clone base multiplier: handled in clone/clone_alignment.lua

    Both tendencies (from the off-side level, full 5):
      - +20% physical damage reduction, +10 planar defense, and
        +20 planar damage on the body.
]]

local ENABLE = GetModConfigData("polarity_enhancement") ~= false

local DEFENSE_SOURCE = "wx78_mechanical_revolution_polarity_defense"
local PLANAR_DEFENSE_SOURCE = "wx78_mechanical_revolution_polarity_planar_defense"
local PLANAR_DAMAGE_SOURCE = "wx78_mechanical_revolution_polarity_planar_damage"

local PHYSICAL_DEFENSE = 0.20
local PLANAR_DEFENSE = 10
local PLANAR_DAMAGE_BONUS = 20

local function GetStats(inst)
    local materials = inst.components ~= nil and inst.components.wx78_revolution_materials or nil
    return materials ~= nil and materials:GetStats() or nil
end

local function GetPolarity(inst)
    return inst.components ~= nil and inst.components.wx78_revolution_polarity or nil
end

-----------------------------------------------------------------------
-- Combat crit (body only)
-----------------------------------------------------------------------

local function UpdateCritChance(inst)
    local polarity = GetPolarity(inst)
    local stats = GetStats(inst)
    local chance = 0
    if polarity ~= nil and polarity:GetEffectivePolarity() == "shadow" then
        chance = math.min((stats ~= nil and stats.shadow_level or 0) * 0.16, 0.80)
    end
    inst._wx78_revolution_crit_chance = chance
end

local function WrapCombatCrit(inst)
    if inst._wx78_revolution_crit_wrapped then
        return
    end
    inst._wx78_revolution_crit_wrapped = true

    local combat = inst.components.combat
    if combat == nil then
        return
    end

    local old_doattack = combat.DoAttack
    combat.DoAttack = function(self, targ, weapon, projectile, stimuli, instancemult, instrangeoverride, instpos)
        local chance = inst._wx78_revolution_crit_chance or 0
        if chance > 0 and TryLuckRoll(inst, chance, LuckFormulas.CriticalStrike) then
            inst._wx78_revolution_crit_roll = true
        end

        local result = old_doattack(self, targ, weapon, projectile, stimuli, instancemult, instrangeoverride, instpos)
        inst._wx78_revolution_crit_roll = nil
        return result
    end

    local old_calcdamage = combat.CalcDamage
    combat.CalcDamage = function(self, target, weapon, multiplier)
        local damage, spdamage = old_calcdamage(self, target, weapon, multiplier)
        if inst._wx78_revolution_crit_roll and damage ~= nil then
            damage = damage * 2
        end
        return damage, spdamage
    end
end

-----------------------------------------------------------------------
-- Crit work (Wolfgang-style instant work completion)
-----------------------------------------------------------------------

local function SpecialWorkMultiplierFn(inst, action, target, tool, numworks, recoil)
    local chance = inst._wx78_revolution_critwork_chance or 0
    if not recoil and numworks ~= 0 and chance > 0
        and TryLuckRoll(inst, chance, LuckFormulas.CriticalStrike) then
        if inst.player_classified ~= nil and inst.player_classified.playworkcritsound ~= nil then
            inst.player_classified.playworkcritsound:push()
        end
        return 99999
    end
end

local function UpdateCritWork(inst)
    local polarity = GetPolarity(inst)
    local stats = GetStats(inst)
    local chance = 0
    if polarity ~= nil and polarity:GetEffectivePolarity() == "shadow" then
        chance = math.min((stats ~= nil and stats.shadow_level or 0) * 0.04, 0.20)
    end
    inst._wx78_revolution_critwork_chance = chance

    if inst.components.workmultiplier ~= nil then
        inst.components.workmultiplier:SetSpecialMultiplierFn(SpecialWorkMultiplierFn)
    end
end

-----------------------------------------------------------------------
-- Shadow affinity (Bone Helm mechanic)
-----------------------------------------------------------------------

local SHADOW_AFFINITY_LEVEL = 3

local function UpdateShadowAffinity(inst)
    local polarity = GetPolarity(inst)
    local stats = GetStats(inst)
    local active = polarity ~= nil
        and polarity:GetEffectivePolarity() == "shadow"
        and (stats ~= nil and stats.shadow_level or 0) >= SHADOW_AFFINITY_LEVEL

    if active then
        inst:AddTag("shadowdominance")
        inst:AddTag("inherentshadowdominance")
    else
        inst:RemoveTag("shadowdominance")
        inst:RemoveTag("inherentshadowdominance")
    end
end

-----------------------------------------------------------------------
-- Off-side defense (full 5 on the non-primary side)
-----------------------------------------------------------------------

local function UpdateDefense(inst)
    local polarity = GetPolarity(inst)
    local stats = GetStats(inst)
    if polarity == nil or stats == nil then
        return
    end

    local effective = polarity:GetEffectivePolarity()
    local off_level = effective == "shadow" and (stats.lunar_level or 0)
        or effective == "lunar" and (stats.shadow_level or 0)
        or 0
    local active = off_level >= 5

    if inst.components.combat ~= nil then
        if active then
            inst.components.combat.externaldamagetakenmultipliers:SetModifier(DEFENSE_SOURCE, 1 - PHYSICAL_DEFENSE)
        else
            inst.components.combat.externaldamagetakenmultipliers:RemoveModifier(DEFENSE_SOURCE)
        end
    end

    if inst.components.planardefense ~= nil then
        if active then
            inst.components.planardefense:AddBonus(PLANAR_DEFENSE_SOURCE, PLANAR_DEFENSE)
        else
            inst.components.planardefense:RemoveBonus(PLANAR_DEFENSE_SOURCE)
        end
    end

    if active and inst.components.planardamage == nil then
        inst:AddComponent("planardamage")
    end
    if inst.components.planardamage ~= nil then
        if active then
            inst.components.planardamage:AddBonus(PLANAR_DAMAGE_SOURCE, PLANAR_DAMAGE_BONUS)
        else
            inst.components.planardamage:RemoveBonus(PLANAR_DAMAGE_SOURCE)
        end
    end
end

-----------------------------------------------------------------------
-- Attach
-----------------------------------------------------------------------

local function RefreshPolarityPassives(inst)
    if not ENABLE then
        return
    end
    UpdateCritChance(inst)
    UpdateCritWork(inst)
    UpdateShadowAffinity(inst)
    UpdateDefense(inst)
end

local function AttachWX78Server(inst)
    if inst.components.wx78_revolution_polarity == nil then
        inst:AddComponent("wx78_revolution_polarity")
    end
    inst.components.wx78_revolution_polarity:SyncNetVar()

    WrapCombatCrit(inst)

    inst:ListenForEvent("wx78_revolution_materials_changed", function()
        RefreshPolarityPassives(inst)
    end)

    inst:ListenForEvent("wx78_revolution_polarity_changed", function()
        RefreshPolarityPassives(inst)
        -- The alignment direction in material_effects follows the polarity.
        inst:PushEvent("wx78_revolution_materials_changed")
    end)

    inst:DoTaskInTime(0, function()
        RefreshPolarityPassives(inst)
    end)
end

local function AttachWX78(inst)
    if inst._wx78_revolution_polarity_net == nil then
        inst._wx78_revolution_polarity_net = net_byte(inst.GUID, "wx78_revolution_polarity", "wx78_revolution_polarity_dirty")
    end

    if TheWorld.ismastersim then
        AttachWX78Server(inst)
    end
end

AddPrefabPostInit("wx78", AttachWX78)

AddModRPCHandler("wx78_revolution", "toggle_polarity", function(player)
    if player ~= nil
        and player.components ~= nil
        and player.components.wx78_revolution_polarity ~= nil
    then
        player.components.wx78_revolution_polarity:TogglePolarity()
    end
end)
