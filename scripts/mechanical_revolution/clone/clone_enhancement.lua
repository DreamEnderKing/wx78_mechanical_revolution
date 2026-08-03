--[[
    Clone (possessed body) enhancement.

    Mirrors the leader's material pool onto wx78_possessedbody as a read-only
    view so the clone benefits from combat-relevant material passives:
      - gear damage multiplier (combat.externaldamagemultipliers)
      - flat defense / physical absorb (existing global combat:GetAttacked wrap
        reads the mirror component, so it works without extra code)
      - circuit count bonus (existing upgrademoduleowner wrap, same reason)

    Planar damage is deliberately NOT mirrored: planar damage represents soul
    affinity, and the possessed body has no soul. The lunar tendency's clone
    boost instead works on the base 0.5 damage multiplier (restored toward 1.0),
    which is handled by clone_alignment.lua.

    The vanilla equipment-repair module is also started on the clone so its
    equipped gear is repaired from mirrored material stats.

    Shadow/lunar alignment is intentionally NOT mirrored: see clone_alignment.lua.

    Config switches:
      clone_enhancement       - master switch (wired in modmain.lua)
      clone_material_passives - mirror combat passives to the clone
      clone_equipment_repair  - run equipment repair on the clone
      polarity_enhancement    - shadow/lunar polarity system (clone base
                                multiplier comes from clone_alignment.lua)
]]

local EquipmentRepair = require("mechanical_revolution/equipment_repair")
local CloneAlignment = require("mechanical_revolution/clone/clone_alignment")
local ScrapWire = require("mechanical_revolution/scrap_wire")
ScrapWire.SetEnabled(GetModConfigData("circuit_enhancement") ~= false)

local ENABLE_CLONE_PASSIVES = GetModConfigData("clone_material_passives") ~= false
local ENABLE_CLONE_REPAIR = GetModConfigData("clone_equipment_repair") ~= false
    and GetModConfigData("equipment_repair") ~= false

local GEAR_DAMAGE_SOURCE = "wx78_mechanical_revolution_gears"

local function GetLeader(inst)
    if inst.components ~= nil and inst.components.linkeditem ~= nil then
        local owner = inst.components.linkeditem:GetOwnerInst()
        if owner ~= nil then
            return owner
        end
    end

    if inst.components ~= nil and inst.components.follower ~= nil then
        return inst.components.follower:GetLeader()
    end

    return nil
end

local function EnsureMirror(inst)
    if inst.components ~= nil and inst.components.wx78_revolution_materials == nil then
        inst:AddComponent("wx78_revolution_materials")
    end

    return inst.components ~= nil and inst.components.wx78_revolution_materials or nil
end

-- Copy leader material amounts into the clone's mirror. Read-only by
-- construction: nothing in this mod gives the clone an embedding action.
local function SyncMirrorFromLeader(inst, leader)
    local mirror = EnsureMirror(inst)
    if mirror == nil then
        return false
    end

    local source = leader ~= nil
        and leader.components ~= nil
        and leader.components.wx78_revolution_materials or nil
    if source == nil then
        return false
    end

    local dirty = false
    for prefab, amount in pairs(source.amounts) do
        if (mirror.amounts[prefab] or 0) ~= amount then
            mirror.amounts[prefab] = amount
            dirty = true
        end
    end
    if dirty then
        mirror.dirty = true
        mirror:SyncNetVars() -- no-op on the clone (no netvars are created)
    end

    return true
end

local function UpdateGearDamageMultiplier(inst, stats)
    if not ENABLE_CLONE_PASSIVES or inst.components == nil or inst.components.combat == nil then
        return
    end

    local mult = stats ~= nil and (1 + (stats.gear_damage_mult_bonus or 0)) or 1
    if mult > 1 then
        inst.components.combat.externaldamagemultipliers:SetModifier(GEAR_DAMAGE_SOURCE, mult)
    else
        inst.components.combat.externaldamagemultipliers:RemoveModifier(GEAR_DAMAGE_SOURCE)
    end
end

local function RefreshClone(inst, leader)
    leader = leader or GetLeader(inst)
    SyncMirrorFromLeader(inst, leader)

    local materials = inst.components ~= nil and inst.components.wx78_revolution_materials or nil
    local stats = materials ~= nil and materials:GetStats() or nil

    UpdateGearDamageMultiplier(inst, stats)
    CloneAlignment.ApplyToClone(inst, stats, leader)
    ScrapWire.UpdateScrapAttributeBonus(inst)
    ScrapWire.UpdateScrapWireThermal(inst)
end

local function DetachFromLeader(inst)
    local leader = inst._wx78_revolution_clone_leader
    if leader ~= nil then
        inst:RemoveEventCallback("wx78_revolution_materials_changed", inst._wx78_revolution_clone_ontick, leader)
        inst:RemoveEventCallback("ms_skilltreeinitialized", inst._wx78_revolution_clone_ontick, leader)
    end
    inst._wx78_revolution_clone_leader = nil
    inst._wx78_revolution_clone_ontick = nil
end

local function AttachToLeader(inst, leader)
    if leader == inst._wx78_revolution_clone_leader then
        return
    end

    DetachFromLeader(inst)
    if leader == nil then
        return
    end

    inst._wx78_revolution_clone_leader = leader
    inst._wx78_revolution_clone_ontick = function()
        RefreshClone(inst, leader)
    end
    inst:ListenForEvent("wx78_revolution_materials_changed", inst._wx78_revolution_clone_ontick, leader)
    inst:ListenForEvent("ms_skilltreeinitialized", inst._wx78_revolution_clone_ontick, leader)
    RefreshClone(inst, leader)
end

local function AttachClone(inst)
    if not TheWorld.ismastersim or inst._wx78_revolution_clone_attached then
        return
    end
    inst._wx78_revolution_clone_attached = true

    inst:ListenForEvent("leaderchanged", function(_, data)
        AttachToLeader(inst, data ~= nil and data.new or nil)
    end)

    inst:DoTaskInTime(0, function()
        AttachToLeader(inst, GetLeader(inst))
        if ENABLE_CLONE_REPAIR then
            EquipmentRepair.Start(inst)
        end
    end)
end

AddPrefabPostInit("wx78_possessedbody", AttachClone)
