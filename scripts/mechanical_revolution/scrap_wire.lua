--[[
    Scrap wire (trinket_6) redesign.

    Replaces the old "circuit count multiplier" (GetModuleTypeCount xN) with a
    fixed module-effect amplifier. times = 1 + trinket_6/max (linear 5% per
    scrap wire, x2 at full 20).

    Applied effects:
      - six attribute chips (maxhealth/maxhealth2/maxsanity/maxsanity1/
        maxhunger/maxhunger1): max value x times (central recompute)
      - heat/cold/music immunity thresholds use floor(count x times)
      - music box: at effective >= 1 a thermostat turns the body into a heat or
        cold source (player scans nearby allies; backup/possessed bodies read
        the ambient temperature); at effective >= 2 grants fire + freeze
        immunity. 2s tick. Music priority is highest.

    Speed (core.lua), bee trinity, screech and stacksize copying read
    GetScrapWireTimes directly in their own modules.
]]

local MaterialDefs = require("mechanical_revolution/material_defs")

-- This module is loaded via require() (global environment), where
-- GetModConfigData needs an explicit modname. The modimported entry points
-- (core.lua, clone_enhancement.lua) call SetEnabled from their mod env.
local ENABLE = false

local function SetEnabled(enabled)
    ENABLE = enabled ~= false
end

local THERMOSTAT_TICK = 2
local MUSIC_RANGE = TUNING.WX78_MUSIC_RANGE or 12

local FREEZE_RISK = 10
local OVERHEAT_RISK = 60

local MUSIC_THERMOSTAT_TEMP = 20
local MUSIC_HEAT_TEMP = 80
local MUSIC_COLD_TEMP = -40
local AMBIENT_HEAT_BELOW = 15
local AMBIENT_COLD_EXTREME = 70

local BASE_PLAYER_FREEZE_RESISTANCE = 4

local SCRAP_ATTRIBUTE_BASES =
{
    maxhealth = TUNING.WX78_MAXHEALTH_BOOST,
    maxhealth2 = TUNING.WX78_MAXHEALTH_BOOST * TUNING.WX78_MAXHEALTH2_MULT,
    maxsanity1 = TUNING.WX78_MAXSANITY1_BOOST,
    maxsanity = TUNING.WX78_MAXSANITY_BOOST,
    maxhunger1 = TUNING.WX78_MAXHUNGER1_BOOST,
    maxhunger = TUNING.WX78_MAXHUNGER_BOOST,
}

local SCRAP_ATTRIBUTE_STATS =
{
    maxhealth = "health",
    maxhealth2 = "health",
    maxsanity1 = "sanity",
    maxsanity = "sanity",
    maxhunger1 = "hunger",
    maxhunger = "hunger",
}

local function GetMaterials(inst)
    if inst == nil or inst.components == nil then
        return nil
    end

    local materials = inst.components.wx78_revolution_materials
    if materials == nil and inst.components.linkeditem ~= nil then
        local owner = inst.components.linkeditem:GetOwnerInst()
        materials = owner ~= nil
            and owner.components ~= nil
            and owner.components.wx78_revolution_materials
            or nil
    end

    return materials
end

local function GetScrapWireTimes(inst)
    if not ENABLE then
        return 1
    end

    local materials = GetMaterials(inst)
    return materials ~= nil and MaterialDefs.GetScrapWireTimes(materials) or 1
end

local function IsSkillActivated(inst, skill)
    return inst ~= nil
        and inst.components ~= nil
        and inst.components.skilltreeupdater ~= nil
        and inst.components.skilltreeupdater:IsActivated(skill)
end

local function ForEachActivatedModule(inst, fn)
    if inst == nil or inst.components == nil or inst.components.upgrademoduleowner == nil then
        return
    end

    for _, module in ipairs(inst.components.upgrademoduleowner:GetAllModules()) do
        if module.components ~= nil
            and module.components.upgrademodule ~= nil
            and module.components.upgrademodule.activated
        then
            fn(module)
        end
    end
end

-- Counts installed modules regardless of activation state. Beta chips on
-- backup bodies are only activated with 温备 (wx78_bodycircuits), and that
-- activation does not go through UpdateActivatedModules, so the thermostat
-- task must live while a music box is installed and re-check every tick.
local function GetInstalledModuleCount(inst, prefab)
    if inst == nil or inst.components == nil or inst.components.upgrademoduleowner == nil then
        return 0
    end

    local count = 0
    for _, modules in pairs(inst.components.upgrademoduleowner.module_bars) do
        for _, module in ipairs(modules) do
            if module.prefab == prefab then
                count = count + 1
            end
        end
    end
    return count
end

-----------------------------------------------------------------------
-- Attribute chips (central recompute, same pattern as bee trinity)
-----------------------------------------------------------------------

local function SetHealthMaxDelta(wx, delta, isloading)
    if wx == nil or wx.components == nil or wx.components.health == nil or delta == 0 then
        return
    end

    local current_percent = wx.components.health:GetPercent()
    wx.components.health.maxhealth = wx.components.health.maxhealth + delta
    if not isloading then
        wx.components.health:SetPercent(current_percent)
        wx:PushEvent("forcehealthpulse", { up = delta > 0, down = delta < 0 })
    end
end

local function SetSanityMaxDelta(wx, delta, isloading)
    if wx == nil or wx.components == nil or wx.components.sanity == nil or delta == 0 then
        return
    end

    local current_percent = wx.components.sanity:GetPercent()
    wx.components.sanity:SetMax(wx.components.sanity.max + delta)
    if not isloading then
        wx.components.sanity:SetPercent(current_percent, false)
    end
end

local function SetHungerMaxDelta(wx, delta, isloading)
    if wx == nil or wx.components == nil or wx.components.hunger == nil or delta == 0 then
        return
    end

    local current_percent = wx.components.hunger:GetPercent()
    wx.components.hunger:SetMax(wx.components.hunger.max + delta)
    if not isloading then
        wx.components.hunger:SetPercent(current_percent, false)
    end
end

local function UpdateScrapAttributeBonus(wx, isloading)
    if not ENABLE or wx == nil or wx.components == nil then
        return
    end

    local times = GetScrapWireTimes(wx)
    local health_extra, sanity_extra, hunger_extra = 0, 0, 0
    local module_count = 0
    if times > 1 then
        ForEachActivatedModule(wx, function(module)
            module_count = module_count + 1
            local name = module.prefab
            -- "wx78module_" is 11 characters.
            if name ~= nil and name:sub(1, 11) == "wx78module_" then
                local short = name:sub(12)
                local base = SCRAP_ATTRIBUTE_BASES[short]
                if base ~= nil then
                    local bonus = base * (times - 1)
                    local stat = SCRAP_ATTRIBUTE_STATS[short]
                    if stat == "health" then
                        health_extra = health_extra + bonus
                    elseif stat == "sanity" then
                        sanity_extra = sanity_extra + bonus
                    elseif stat == "hunger" then
                        hunger_extra = hunger_extra + bonus
                    end
                end
            end
        end)
    end
    print("[WX78Revolution] scrap attr: times=" .. tostring(times)
        .. " modules=" .. tostring(module_count)
        .. " health_extra=" .. tostring(health_extra)
        .. " sanity_extra=" .. tostring(sanity_extra)
        .. " hunger_extra=" .. tostring(hunger_extra))

    local old_health = wx._wx78_revolution_scrap_health_extra or 0
    if health_extra ~= old_health then
        SetHealthMaxDelta(wx, health_extra - old_health, isloading)
        wx._wx78_revolution_scrap_health_extra = health_extra
    end

    local old_sanity = wx._wx78_revolution_scrap_sanity_extra or 0
    if sanity_extra ~= old_sanity then
        SetSanityMaxDelta(wx, sanity_extra - old_sanity, isloading)
        wx._wx78_revolution_scrap_sanity_extra = sanity_extra
    end

    local old_hunger = wx._wx78_revolution_scrap_hunger_extra or 0
    if hunger_extra ~= old_hunger then
        SetHungerMaxDelta(wx, hunger_extra - old_hunger, isloading)
        wx._wx78_revolution_scrap_hunger_extra = hunger_extra
    end
end

-----------------------------------------------------------------------
-- Thermal (heat/cold/music)
-----------------------------------------------------------------------

local function FreezeImmuneRedirect()
    return true
end

-- Replicates vanilla update_temperature_temps + update_temperature_overlays so
-- heat/cold chip bounds can be restored when the music box is inactive.
local function ApplyVanillaTempBounds(wx, heat_count, cold_count)
    if wx == nil or wx.components == nil or wx.components.temperature == nil then
        return
    end

    local min_temp = TUNING.MIN_ENTITY_TEMP
    local max_temp = TUNING.MAX_ENTITY_TEMP
    local heat_change = heat_count * TUNING.WX78_MINTEMPCHANGEPERMODULE
    local cold_change = cold_count * TUNING.WX78_MINTEMPCHANGEPERMODULE
    wx.components.temperature.mintemp = math.clamp(min_temp - cold_change + heat_change, min_temp, max_temp)
    wx.components.temperature.maxtemp = math.clamp(max_temp - cold_change + heat_change, min_temp, max_temp)

    if wx.SetFreezingEffectBlockModifier ~= nil then
        wx:SetFreezingEffectBlockModifier(wx, wx.components.temperature.mintemp >= 0)
    end
    if wx.SetOverheatingEffectBlockModifier ~= nil then
        wx:SetOverheatingEffectBlockModifier(wx, wx.components.temperature.maxtemp <= TUNING.OVERHEAT_TEMP)
    end
end

-- The music box locks both temperature bounds while its thermostat is active:
-- never below freezing, never above the overheat threshold (even near heat
-- source monsters like the Dragonfly).
local function ApplyMusicTempBounds(wx)
    if wx == nil or wx.components == nil or wx.components.temperature == nil then
        return
    end

    wx.components.temperature.mintemp = 0
    wx.components.temperature.maxtemp = TUNING.OVERHEAT_TEMP

    if wx.SetFreezingEffectBlockModifier ~= nil then
        wx:SetFreezingEffectBlockModifier(wx, wx.components.temperature.mintemp >= 0)
    end
    if wx.SetOverheatingEffectBlockModifier ~= nil then
        wx:SetOverheatingEffectBlockModifier(wx, wx.components.temperature.maxtemp <= TUNING.OVERHEAT_TEMP)
    end
end

-- Reuses the official AddTemperatureModuleLeaning by applying the delta to the
-- current lean. Music priority means the thermostat overrides chip leaning.
local function ApplyThermalLean(wx, lean)
    if wx == nil or wx.components == nil or wx.AddTemperatureModuleLeaning == nil then
        return
    end

    local current = wx._temperature_modulelean or 0
    if lean ~= current then
        wx:AddTemperatureModuleLeaning(lean - current)
    end
end

local function GetAmbientTemperature(x, z)
    return GetTemperatureAtXZ ~= nil and GetTemperatureAtXZ(x, z)
        or TheWorld.state.temperature
        or 0
end

local function GetThermostatLean(wx)
    if wx == nil or wx.components == nil then
        return 0
    end

    local x, y, z = wx.Transform:GetWorldPosition()
    local lean = 0
    local ally_count = 0

    if wx.prefab == "wx78" then
        -- Player: allies in danger first, then maintain ~20C by ambient.
        local allies = TheSim:FindEntities(x, y, z, MUSIC_RANGE, { "player", "possessedbody" }, { "playerghost", "INLIMBO" })
        for _, ally in ipairs(allies) do
            if ally ~= wx
                and ally.components ~= nil
                and ally.components.temperature ~= nil
            then
                ally_count = ally_count + 1
                local t = ally.components.temperature:GetCurrent()
                if t < FREEZE_RISK then
                    lean = 1
                    break
                elseif t > OVERHEAT_RISK then
                    lean = -1
                    break
                end
            end
        end
        if lean == 0 then
            local ambient = GetAmbientTemperature(x, z)
            if ambient < AMBIENT_HEAT_BELOW then
                lean = 1
            elseif ambient > AMBIENT_COLD_EXTREME then
                lean = -1
            end
        end
        if lean == 0 then
            local self_temp = wx.components.temperature ~= nil and wx.components.temperature:GetCurrent() or 0
            if self_temp < FREEZE_RISK then
                lean = 1
            elseif self_temp > OVERHEAT_RISK then
                lean = -1
            end
        end
        print("[WX78Revolution] thermostat: player allies=" .. tostring(ally_count) .. " lean=" .. tostring(lean))
    else
        -- Backup body / possessed body: maintain ~20C by ambient temperature.
        local ambient = GetAmbientTemperature(x, z)
        print("[WX78Revolution] thermostat: prefab=" .. tostring(wx.prefab) .. " ambient=" .. tostring(ambient))
        if ambient < AMBIENT_HEAT_BELOW then
            lean = 1
        elseif ambient > AMBIENT_COLD_EXTREME then
            lean = -1
        end
    end

    return lean
end

local function UpdateScrapWireThermal(wx)
    if not ENABLE or wx == nil or wx.components == nil then
        return
    end

    local heat_count, cold_count, music_count = 0, 0, 0
    ForEachActivatedModule(wx, function(module)
        local name = module.prefab
        if name == "wx78module_heat" then
            heat_count = heat_count + 1
        elseif name == "wx78module_cold" then
            cold_count = cold_count + 1
        elseif name == "wx78module_music" then
            music_count = music_count + 1
        end
    end)

    local times = GetScrapWireTimes(wx)
    local eff_heat = math.floor(heat_count * times)
    local eff_cold = math.floor(cold_count * times)
    local eff_music = math.floor(music_count * times)
    print("[WX78Revolution] scrap thermal: heat=" .. tostring(heat_count)
        .. " cold=" .. tostring(cold_count)
        .. " music=" .. tostring(music_count)
        .. " times=" .. tostring(times)
        .. " eff=" .. tostring(eff_heat) .. "/" .. tostring(eff_cold) .. "/" .. tostring(eff_music))

    -- The task lives while a music box is installed; effects only apply while
    -- it is activated (beta chips on backup bodies need 温备).
    local music_installed = GetInstalledModuleCount(wx, "wx78module_music")
    if music_installed > 0 then
        if wx._wx78_revolution_music_thermostat_task == nil then
            wx._wx78_revolution_music_thermostat_task = wx:DoPeriodicTask(THERMOSTAT_TICK, function()
                UpdateScrapWireThermal(wx)
            end)
        end
    elseif wx._wx78_revolution_music_thermostat_task ~= nil then
        wx._wx78_revolution_music_thermostat_task:Cancel()
        wx._wx78_revolution_music_thermostat_task = nil
    end

    if eff_music >= 1 then
        -- The music box is a constant-temperature source: override the heater
        -- target while active (warm toward 35 as a heat source, cool toward 5
        -- as a cold source), and keep the owner's own temperature near 20C.
        if wx.components.heater ~= nil then
            if wx._wx78_revolution_original_heatfn == nil then
                wx._wx78_revolution_original_heatfn = wx.components.heater.heatfn
            end
            wx.components.heater.heatfn = function()
                -- Direction-dependent source target: warm toward 80 when acting
                -- as a heat source, cool toward -40 when acting as a cold
                -- source. The vanilla system settles near (ambient + target)/2.
                return (wx._temperature_modulelean or 0) > 0 and MUSIC_HEAT_TEMP or MUSIC_COLD_TEMP
            end
        end
        if wx.components.temperature ~= nil then
            local current = wx.components.temperature:GetCurrent()
            if current < 10 then
                wx.components.temperature:SetTemperature(30)
            elseif current > 50 then
                wx.components.temperature:SetTemperature(10)
            end
        end
        ApplyMusicTempBounds(wx)

        ApplyThermalLean(wx, GetThermostatLean(wx))
    else
        if wx.components.heater ~= nil and wx._wx78_revolution_original_heatfn ~= nil then
            wx.components.heater.heatfn = wx._wx78_revolution_original_heatfn
            wx._wx78_revolution_original_heatfn = nil
        end
        ApplyVanillaTempBounds(wx, heat_count, cold_count)
        ApplyThermalLean(wx, heat_count - cold_count)
    end

    -- Freeze immunity: heat >= 2 effective, or music >= 2 (music priority).
    if wx.components.freezable ~= nil then
        if eff_heat >= 2 or eff_music >= 2 then
            wx.components.freezable:SetRedirectFn(FreezeImmuneRedirect)
        else
            wx.components.freezable:SetRedirectFn(nil)
            local resist_mult = eff_heat * TUNING.SKILLS.WX78.HEAT_FREEZE_RESISTANCE
            wx.components.freezable:SetResistance(math.max(BASE_PLAYER_FREEZE_RESISTANCE, BASE_PLAYER_FREEZE_RESISTANCE * resist_mult))
        end
    end

    -- Fire immunity: cold with betabuffs_1 (vanilla mechanic), or music >= 2
    -- (music priority, no skill requirement).
    if wx.components.health ~= nil then
        if wx._wx78_revolution_fire_scale_base == nil then
            wx._wx78_revolution_fire_scale_base = 1
        end
        local base = wx._wx78_revolution_fire_scale_base
        local scale = base
        if eff_music >= 2 then
            scale = base - 1.0
        elseif IsSkillActivated(wx, "wx78_circuitry_betabuffs_1") then
            scale = base - eff_cold * TUNING.SKILLS.WX78.COLD_FIRE_DAMAGE_SCALE
        end
        wx.components.health.fire_damage_scale = scale
    end
end

return
{
    SetEnabled = SetEnabled,
    GetScrapWireTimes = GetScrapWireTimes,
    UpdateScrapAttributeBonus = UpdateScrapAttributeBonus,
    UpdateScrapWireThermal = UpdateScrapWireThermal,
}
