local wx78_moduledefs = require("wx78_moduledefs")
local AddCreatureScanDataDefinition = wx78_moduledefs.AddCreatureScanDataDefinition
local ScrapWire = require("mechanical_revolution/scrap_wire")
ScrapWire.SetEnabled(GetModConfigData("circuit_enhancement") ~= false)

local SPEED_SOURCE = "wx_movespeed_chip"
local HEAVY_SOURCE = "wx78_mechanical_revolution_heavy_lift"

local CHESS_PREFABS =
{
    knight = true,
    knight_nightmare = true,
    knight_yoth = true,
    bishop = true,
    bishop_nightmare = true,
    rook = true,
    rook_nightmare = true,
}

local SHADOW_TARGET_TAGS =
{
    shadowcreature = true,
    shadow = true,
    shadowchesspiece = true,
    shadowthrall = true,
    shadowminion = true,
}

local function IsWX78(inst)
    return inst ~= nil and inst.prefab == "wx78"
end

local WX78_SCRAP_PREFABS =
{
    wx78 = true,
    wx78_possessedbody = true,
    wx78_backupbody = true,
}

local function IsWX78ScrapEntity(inst)
    return inst ~= nil and inst.prefab ~= nil and WX78_SCRAP_PREFABS[inst.prefab]
end

local function GetModuleCount(inst, name)
    return inst.components ~= nil
        and inst.components.upgrademoduleowner ~= nil
        and inst.components.upgrademoduleowner:GetModuleTypeCount(name) or 0
end

local function HasModule(inst, name)
    return GetModuleCount(inst, name) > 0
end

local function IsSkillActivated(inst, skill)
    return inst.components ~= nil
        and inst.components.skilltreeupdater ~= nil
        and inst.components.skilltreeupdater:IsActivated(skill)
end

local function ApplyRedigestionFoodDelta(delta, invert_negative)
    if delta < 0 then
        return invert_negative and -delta or 0
    end
    return delta * 2
end

local function HasAnyTag(inst, tags)
    if inst == nil then
        return false
    end

    for tag in pairs(tags) do
        if inst:HasTag(tag) then
            return true
        end
    end
    return false
end

local function UpdateMoveSpeed(inst)
    if inst.components == nil or inst.components.playerspeedmult == nil then
        return
    end

    local count = math.floor(GetModuleCount(inst, "movespeed") + GetModuleCount(inst, "movespeed2"))
    local speed_bonus = math.min(count * 0.25 * ScrapWire.GetScrapWireTimes(inst), 0.50)
    if speed_bonus > 0 then
        inst.components.playerspeedmult:SetSpeedMult(SPEED_SOURCE, 1 + speed_bonus)
    else
        inst.components.playerspeedmult:RemoveSpeedMult(SPEED_SOURCE)
    end

    if inst.components.inventory ~= nil and inst.components.inventory:IsHeavyLifting() and count > 0 then
        local wanted = count >= 2 and 1 or 0.575
        inst.components.playerspeedmult:SetSpeedMult(HEAVY_SOURCE, wanted / TUNING.HEAVY_SPEED_MULT)
    else
        inst.components.playerspeedmult:RemoveSpeedMult(HEAVY_SOURCE)
    end
end

local function UpdateDigestionFoodMod(inst)
    if inst.components == nil or inst.components.eater == nil or not HasModule(inst, "digestion") then
        if inst.components ~= nil and inst.components.eater ~= nil and inst._wx78_revolution_food_mod_active then
            inst.components.eater.custom_stats_mod_fn = inst._wx78_revolution_old_food_mod_fn
            inst._wx78_revolution_food_mod_active = nil
        end
        return
    end

    if inst._wx78_revolution_food_mod_active then
        return
    end

    if inst._wx78_revolution_old_food_mod_fn == nil then
        inst._wx78_revolution_old_food_mod_fn = inst.components.eater.custom_stats_mod_fn
    end

    inst.components.eater.custom_stats_mod_fn = function(eater, health, hunger, sanity, food, feeder)
        if inst._wx78_revolution_old_food_mod_fn ~= nil then
            health, hunger, sanity = inst._wx78_revolution_old_food_mod_fn(eater, health, hunger, sanity, food, feeder)
        end

        if food ~= nil and food.components ~= nil and food.components.edible ~= nil and food.components.edible.foodtype == FOODTYPE.GEARS then
            return health, hunger, sanity
        end

        local invert_negative = IsSkillActivated(inst, "wx78_circuitry_gammabuffs_1")
        health = ApplyRedigestionFoodDelta(health, invert_negative)
        hunger = ApplyRedigestionFoodDelta(hunger, invert_negative)
        sanity = ApplyRedigestionFoodDelta(sanity, invert_negative)
        return health, hunger, sanity
    end
    inst._wx78_revolution_food_mod_active = true
end

local function IsScreechTarget(wx, target)
    return target ~= wx
        and target:IsValid()
        and target.components ~= nil
        and target.components.health ~= nil
        and not target.components.health:IsDead()
        and target.components.combat ~= nil
        and wx.components ~= nil
        and wx.components.combat ~= nil
        and wx.components.combat:CanTarget(target)
        and not wx.components.combat:IsAlly(target)
        and not target:HasTag("INLIMBO")
        and not target:HasTag("epic")
end

local function GetPlanarDamage(inst)
    if inst.components ~= nil and inst.components.planardamage ~= nil then
        return inst.components.planardamage:GetDamage()
    end
    return 0
end

local function GetGearDamageMultBonus(inst)
    local materials = inst.components ~= nil and inst.components.wx78_revolution_materials or nil
    local stats = materials ~= nil and materials:GetStats() or nil
    return stats ~= nil and (stats.gear_damage_mult_bonus or 0) or 0
end

local SCREECH_DAMAGE_COOLDOWN = 2.0  -- seconds between damage ticks

local function DoScreechDamage(inst)
    local count = math.max(1, GetModuleCount(inst, "screech"))
    local range = count * TUNING.WX78_SCREECH_RANGE
    local x, y, z = inst.Transform:GetWorldPosition()
    -- Scrap wire and gear multipliers amplify the physical part only; the
    -- fixed planar damage is never multiplied.
    local damage = 10 * ScrapWire.GetScrapWireTimes(inst) * (1 + GetGearDamageMultBonus(inst))
        + GetPlanarDamage(inst) * 0.5

    local hit_count = 0
    for _, target in ipairs(TheSim:FindEntities(x, y, z, range, { "_combat", "_health" }, { "INLIMBO", "epic" })) do
        if IsScreechTarget(inst, target) then
            target.components.combat:GetAttacked(inst, damage)
            hit_count = hit_count + 1
        end
    end

    if hit_count > 0 then
        print("[WX78Revolution] Screech tick: range=" .. range .. " damage=" .. damage .. " hits=" .. hit_count)
    end
end

local function PatchScreechState(sg)
    local state = sg.states.wx_screech_loop
    if state == nil then
        return
    end

    state.tags = { "overridelocomote", "canrotate", "noattack" }

    local old_onenter = state.onenter
    state.onenter = function(inst, ...)
        if old_onenter ~= nil then
            old_onenter(inst, ...)
        end
        if HasModule(inst, "screech") then
            inst._wx78_screech_dmg_cd = 0  -- fire first tick immediately
            print("[WX78Revolution] Screech loop entered, damage cd=" .. SCREECH_DAMAGE_COOLDOWN .. "s")
        end
    end

    local old_onexit = state.onexit
    state.onexit = function(inst, ...)
        if HasModule(inst, "screech") then
            print("[WX78Revolution] Screech loop exited")
        end
        if old_onexit ~= nil then
            old_onexit(inst, ...)
        end
    end

    local old_onupdate = state.onupdate
    state.onupdate = function(inst, dt)
        if old_onupdate ~= nil then
            old_onupdate(inst, dt)
        end
        if inst.components.locomotor:WantsToMoveForward() then
            inst.components.locomotor:RunForward()
        else
            inst.components.locomotor:Stop()
        end
        -- Independent damage cooldown, separate from vanilla panic ticks.
        if HasModule(inst, "screech") then
            inst._wx78_screech_dmg_cd = (inst._wx78_screech_dmg_cd or 0) - dt
            if inst._wx78_screech_dmg_cd <= 0 then
                DoScreechDamage(inst)
                inst._wx78_screech_dmg_cd = SCREECH_DAMAGE_COOLDOWN
            end
        end
    end

    state.events = state.events or {}
    table.insert(state.events, EventHandler("locomote", function(inst, data)
        if data ~= nil and data.dir ~= nil then
            inst.components.locomotor:SetMoveDir(data.dir)
        end
    end))
end

local function IsWXChessClockwork(inst)
    if inst == nil or not CHESS_PREFABS[inst.prefab] then
        return false
    end

    local leader = inst.components ~= nil
        and inst.components.follower ~= nil
        and inst.components.follower:GetLeader() or nil

    return IsWX78(leader) and HasModule(leader, "chess")
end

local function AlertClockworks(wx, attacker)
    if attacker == nil or not attacker:IsValid() or not HasModule(wx, "chess") then
        return
    end

    local x, y, z = wx.Transform:GetWorldPosition()
    for _, clockwork in ipairs(TheSim:FindEntities(x, y, z, 18, { "wx78_revolution_clockwork", "_combat" }, { "INLIMBO", "FX" })) do
        if clockwork.components.combat ~= nil
            and (clockwork.components.follower == nil or clockwork.components.follower:GetLeader() == wx)
        then
            clockwork.components.combat:SetTarget(attacker)
        end
    end
end

local function SpawnSleepingMossling(pt)
    local mossling = SpawnPrefab("mossling")
    if mossling == nil then
        return
    end

    mossling.Transform:SetPosition(pt:Get())
    if mossling.components.sleeper ~= nil then
        mossling.components.sleeper:GoToSleep(60)
    elseif mossling.sg ~= nil then
        mossling.sg:GoToState("sleep")
    end
end

local function TryMosslingFlare(_, data)
    local igniter = data ~= nil and data.igniter or nil
    local pt = data ~= nil and data.pt or nil
    if not IsWX78(igniter) or pt == nil or not HasModule(igniter, "spin") then
        return
    end

    local crows = TheSim:FindEntities(pt.x, pt.y, pt.z, 18, { "bird" }, { "INLIMBO" })
    local crow
    for _, bird in ipairs(crows) do
        if bird.prefab == "crow" then
            crow = bird
            break
        end
    end

    if crow == nil then
        return
    end

    if crow.components.health ~= nil then
        crow.components.health:Kill()
    else
        crow:Remove()
    end
    SpawnSleepingMossling(pt)
end

local function PatchRecipe(name, ingredients)
    AddRecipePostInit(name, function(recipe)
        recipe.ingredients = ingredients
    end)
end

TUNING.WX78_MOVESPEED_CHIPBOOSTS = { 0.00, 0.25, 0.50, 0.50 }

PatchRecipe("wx78module_music", {
    Ingredient("scandata", 4),
    Ingredient("singingshell_octave3", 1, nil, nil, "singingshell_octave3_3.tex"),
    Ingredient("wx78module_cold", 1),
    Ingredient("wx78module_heat", 1),
})

AddCreatureScanDataDefinition("pigman", "light2", 3)

AddPrefabPostInit("wx78_drone_zap_projectile_fx", function(inst)
    if not TheWorld.ismastersim then return end
    if inst._wx78_revolution_patched then return end
    inst._wx78_revolution_patched = true

    local old_Launch = inst.Launch
    inst.Launch = function(inst, x, y, z)
        if inst.caster ~= nil and inst.caster:IsValid() and inst.caster.prefab == "wx78" then
            local gear_mult = GetGearDamageMultBonus(inst.caster)
            local planar = GetPlanarDamage(inst.caster)
            inst.damage = TUNING.SKILLS.WX78.ZAPDRONE_DAMAGE * (1 + gear_mult)
            inst.components.combat:SetDefaultDamage(inst.damage)
            inst._wx78_planar_damage = planar
        end
        return old_Launch(inst, x, y, z)
    end

    inst:DoTaskInTime(0, function(inst)
        local old_OnAttackedTarget = inst._OnAttackedTarget
        inst._OnAttackedTarget = function(inst, target)
            if old_OnAttackedTarget ~= nil then
                old_OnAttackedTarget(inst, target)
            end
            local planar = inst._wx78_planar_damage or 0
            if planar > 0 and target ~= nil and target:IsValid()
                and target.components.combat ~= nil
                and inst.caster ~= nil and inst.caster:IsValid()
            then
                target.components.combat:GetAttacked(inst.caster, planar, nil, "electric")
            end
        end
    end)
end)

AddComponentPostInit("wx78_taserbuildup", function(self)
    if self._wx78_revolution_patched then return end
    self._wx78_revolution_patched = true

    local old_GetBlastDamage = self.GetBlastDamage
    function self:GetBlastDamage()
        return old_GetBlastDamage(self) + GetPlanarDamage(self.inst)
    end

    local old_OnAttacked = self.OnAttacked
    function self:OnAttacked(data, ...)
        old_OnAttacked(self, data, ...)
        if data ~= nil and data.attacker ~= nil
            and data.attacker.components.combat ~= nil
            and data.attacker.components.health ~= nil
            and not data.attacker.components.health:IsDead()
        then
            local planar = GetPlanarDamage(self.inst)
            if planar > 0 then
                data.attacker.components.combat:GetAttacked(self.inst, planar, nil, "electric")
            end
        end
    end
end)


AddPrefabPostInit("wx78", function(inst)
    if not TheWorld.ismastersim then
        return
    end

    inst:ListenForEvent("equip", UpdateMoveSpeed)
    inst:ListenForEvent("unequip", UpdateMoveSpeed)
    inst:ListenForEvent("wx78_revolution_materials_changed", function(wx)
        UpdateMoveSpeed(wx)
        ScrapWire.UpdateScrapAttributeBonus(wx)
        ScrapWire.UpdateScrapWireThermal(wx)
    end)
    inst:ListenForEvent("attacked", function(wx, data)
        AlertClockworks(wx, data ~= nil and data.attacker or nil)
    end)
    -- Defer one frame so vanilla skill callbacks (heat/cold immunity, bee
    -- shield, etc.) run first; our scrap-aware state then wins.
    inst:ListenForEvent("onactivateskill_server", function(wx)
        wx:DoTaskInTime(0, function()
            ScrapWire.UpdateScrapWireThermal(wx)
        end)
    end)
    inst:ListenForEvent("ondeactivateskill_server", function(wx)
        wx:DoTaskInTime(0, function()
            ScrapWire.UpdateScrapWireThermal(wx)
        end)
    end)
    inst:DoTaskInTime(0, function(wx)
        UpdateMoveSpeed(wx)
        UpdateDigestionFoodMod(wx)
        ScrapWire.UpdateScrapAttributeBonus(wx)
        ScrapWire.UpdateScrapWireThermal(wx)
        -- Ensure clockworktracker exists when chess module is present
        if HasModule(wx, "chess") and wx.components.clockworktracker == nil then
            wx:AddComponent("clockworktracker")
        end
        if wx.components.clockworktracker ~= nil then
            wx.components.clockworktracker:SetBonus(wx, GetModuleCount(wx, "chess"), "wx78_revolution_chess")
        end
    end)
end)

AddPrefabPostInit("world", function(inst)
    if TheWorld.ismastersim then
        inst:ListenForEvent("megaflare_detonated", TryMosslingFlare)
    end
end)

AddStategraphPostInit("wilson", PatchScreechState)
AddStategraphPostInit("wx78_possessedbody", PatchScreechState)

AddComponentPostInit("upgrademoduleowner", function(self)
    local old_update = self.UpdateActivatedModules
    function self:UpdateActivatedModules(...)
        local result = old_update(self, ...)
        if IsWX78(self.inst) then
            UpdateMoveSpeed(self.inst)
            UpdateDigestionFoodMod(self.inst)
            -- Sync clockworktracker with chess module
            local chess_count = GetModuleCount(self.inst, "chess")
            if chess_count > 0 then
                if self.inst.components.clockworktracker == nil then
                    self.inst:AddComponent("clockworktracker")
                end
                self.inst.components.clockworktracker:SetBonus(self.inst, chess_count, "wx78_revolution_chess")
            elseif self.inst.components.clockworktracker ~= nil then
                self.inst.components.clockworktracker:SetBonus(self.inst, 0, "wx78_revolution_chess")
            end
        end
        if IsWX78ScrapEntity(self.inst) then
            ScrapWire.UpdateScrapAttributeBonus(self.inst)
            ScrapWire.UpdateScrapWireThermal(self.inst)
        end
        return result
    end
end)

AddPrefabPostInit("wx78_possessedbody", function(inst)
    if not TheWorld.ismastersim then
        return
    end
    inst:DoTaskInTime(0, function()
        ScrapWire.UpdateScrapAttributeBonus(inst)
        ScrapWire.UpdateScrapWireThermal(inst)
    end)
end)

AddPrefabPostInit("wx78_backupbody", function(inst)
    if not TheWorld.ismastersim then
        return
    end
    inst:DoTaskInTime(0, function()
        ScrapWire.UpdateScrapWireThermal(inst)
    end)
end)

AddComponentPostInit("combat", function(self)
    local old_can_target = self.CanTarget
    function self:CanTarget(target, ...)
        if old_can_target(self, target, ...) then
            return true
        end

        if IsWXChessClockwork(self.inst)
            and target ~= nil
            and HasAnyTag(target, SHADOW_TARGET_TAGS)
            and target.components ~= nil
            and target.components.health ~= nil
            and not target.components.health:IsDead()
        then
            return true
        end

        return false
    end

    local old_get_attacked = self.GetAttacked
    function self:GetAttacked(attacker, damage, weapon, stimuli, spdamage, ...)
        if IsWX78(self.inst)
            and damage ~= nil
            and HasModule(self.inst, "shielding")
            and self.inst.sg ~= nil
            and self.inst.sg:HasStateTag("wxshielding")
        then
            damage = damage * 0.2
        end
        return old_get_attacked(self, attacker, damage, weapon, stimuli, spdamage, ...)
    end
end)
