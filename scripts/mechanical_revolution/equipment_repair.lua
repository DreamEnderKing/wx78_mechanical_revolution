local Lists = require("mechanical_revolution/prefab/equipment_repair_lists")

local REPAIR_TICK = 1
local DEFAULT_PERIOD = 30
local FAST_CHARGE_PERIOD = 10
local REPAIR_PERCENT = 0.05
local SOURCE = "wx78_mechanical_revolution_equipment_repair"

local function MakeSet(list)
    local set = {}
    for _, prefab in ipairs(list or {}) do
        set[prefab] = true
    end
    return set
end

local REPAIR_SETS =
{
    shadow = MakeSet(Lists.shadow),
    lunar = MakeSet(Lists.lunar),
    electric = MakeSet(Lists.electric),
    ancient = MakeSet(Lists.ancient),
}

local function IsFastChargeSkillActive(inst)
    return inst.components.skilltreeupdater ~= nil
        and inst.components.skilltreeupdater:IsActivated("wx78_circuitry_bettercharge")
end

local function AddRepairCredit(inst, key, ratio, dt)
    if ratio <= 0 then
        return 0
    end

    inst._wx78_revolution_repair_credit = inst._wx78_revolution_repair_credit or {}
    local period = (key == "electric" and IsFastChargeSkillActive(inst)) and FAST_CHARGE_PERIOD or DEFAULT_PERIOD
    local credit = (inst._wx78_revolution_repair_credit[key] or 0) + dt / period * ratio

    if credit >= 1 then
        local pulses = math.floor(credit)
        inst._wx78_revolution_repair_credit[key] = credit - pulses
        return pulses
    end

    inst._wx78_revolution_repair_credit[key] = credit
    return 0
end

local function RepairComponentPercent(item, percent)
    local repaired = false

    if item.components.armor ~= nil
        and item.components.armor.maxcondition ~= nil
        and item.components.armor.condition ~= nil
        and item.components.armor.condition < item.components.armor.maxcondition
    then
        item.components.armor:Repair(item.components.armor.maxcondition * percent)
        repaired = true
    end

    if item:IsValid()
        and item.components.finiteuses ~= nil
        and item.components.finiteuses.total ~= nil
        and item.components.finiteuses.current ~= nil
        and item.components.finiteuses.current < item.components.finiteuses.total
    then
        item.components.finiteuses:SetUses(math.min(item.components.finiteuses.current + item.components.finiteuses.total * percent, item.components.finiteuses.total))
        repaired = true
    end

    if item:IsValid()
        and item.components.fueled ~= nil
        and item.components.fueled.maxfuel ~= nil
        and item.components.fueled.currentfuel ~= nil
        and item.components.fueled.currentfuel < item.components.fueled.maxfuel
    then
        item.components.fueled:DoDelta(item.components.fueled.maxfuel * percent)
        repaired = true
    end

    return repaired
end

local function ForEachEquippedItem(inst, fn)
    if inst.components.inventory ~= nil and inst.components.inventory.ForEachEquipment ~= nil then
        inst.components.inventory:ForEachEquipment(fn)
    end
end

local function RepairMatchingEquipment(inst, categories, pulses)
    if pulses <= 0 then
        return
    end

    local percent = REPAIR_PERCENT * pulses
    ForEachEquippedItem(inst, function(item)
        if item ~= nil and item.prefab ~= nil then
            for _, category in ipairs(categories) do
                if REPAIR_SETS[category] ~= nil and REPAIR_SETS[category][item.prefab] then
                    RepairComponentPercent(item, percent)
                    return
                end
            end
        end
    end)
end

local function OnRepairTick(inst)
    local materials = inst.components.wx78_revolution_materials
    if materials == nil then
        return
    end

    local stats = materials:GetStats()

    local electric_pulses = AddRepairCredit(inst, "electric", stats.electric_repair_ratio or 0, REPAIR_TICK)
    RepairMatchingEquipment(inst, { "electric" }, electric_pulses)

    local ancient_pulses = AddRepairCredit(inst, "ancient", stats.ancient_repair_ratio or 0, REPAIR_TICK)
    RepairMatchingEquipment(inst, { "ancient" }, ancient_pulses)

    if stats.shadow_lunar_repair_unlocked then
        local shadow_ratio = (stats.shadow_level or 0) / 5
        local lunar_ratio = (stats.lunar_level or 0) / 5
        local shadow_pulses = AddRepairCredit(inst, "shadow", shadow_ratio, REPAIR_TICK)
        local lunar_pulses = AddRepairCredit(inst, "lunar", lunar_ratio, REPAIR_TICK)
        RepairMatchingEquipment(inst, { "shadow" }, shadow_pulses)
        RepairMatchingEquipment(inst, { "lunar" }, lunar_pulses)
    end
end

local function StartEquipmentRepair(inst)
    if inst._wx78_revolution_repair_task == nil then
        inst._wx78_revolution_repair_task = inst:DoPeriodicTask(REPAIR_TICK, OnRepairTick)
    end
end

local function StopEquipmentRepair(inst)
    if inst._wx78_revolution_repair_task ~= nil then
        inst._wx78_revolution_repair_task:Cancel()
        inst._wx78_revolution_repair_task = nil
    end
end

return
{
    SOURCE = SOURCE,
    Start = StartEquipmentRepair,
    Stop = StopEquipmentRepair,
}
