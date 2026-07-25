local MaterialDefs = require("mechanical_revolution/material_defs")

local function ReadMaterialAmount(owner, prefab)
    if owner == nil then
        return 0
    end
    if owner.components ~= nil and owner.components.wx78_revolution_materials ~= nil then
        return owner.components.wx78_revolution_materials:GetAmount(prefab)
    end
    local nets = owner._wx78_revolution_material_nets
    return nets ~= nil and nets[prefab] ~= nil and nets[prefab]:value() or 0
end

local function IsKnownMaterial(prefab)
    return MaterialDefs.MATERIALS[prefab] ~= nil
end

local function IsMaterialFull(owner, prefab)
    local def = MaterialDefs.MATERIALS[prefab]
    if def == nil then
        return true
    end
    return ReadMaterialAmount(owner, prefab) >= def.max
end

local old_applymodule_fn = ACTIONS.APPLYMODULE.fn
ACTIONS.APPLYMODULE.fn = function(act)
    if act.invobject ~= nil
        and act.invobject.components ~= nil
        and act.invobject.components.wx78_revolution_materialitem ~= nil
    then
        local result = act.invobject.components.wx78_revolution_materialitem:OnApplied(act.doer)
        if result then
            return true
        end
        return false
    end
    return old_applymodule_fn(act)
end

AddComponentAction("INVENTORY", "wx78_revolution_materialitem", function(inst, doer, actions)
    if doer ~= nil
        and not (doer.replica ~= nil and doer.replica.rider ~= nil and doer.replica.rider:IsRiding())
        and inst:HasTag("wx78_revolution_material")
        and doer.prefab == "wx78"
    then
        if IsKnownMaterial(inst.prefab) and not IsMaterialFull(doer, inst.prefab) then
            table.insert(actions, ACTIONS.APPLYMODULE)
        end
    end
end)

for _, prefab in ipairs(MaterialDefs.ORDER) do
    AddPrefabPostInit(prefab, function(inst)
        inst:AddTag("wx78_revolution_material")
        if inst.components.wx78_revolution_materialitem == nil then
            inst:AddComponent("wx78_revolution_materialitem")
        end
    end)
end

local SHADOW_FUEL_PREFABS = { nightmarefuel = true, horrorfuel = true }
for prefab in pairs(SHADOW_FUEL_PREFABS) do
    AddPrefabPostInit(prefab, function(inst)
        local old_valid_target = inst.UseableTargetedItem_ValidTarget
        inst.UseableTargetedItem_ValidTarget = function(inst_obj, target, doer)
            local owner = target or doer
            if owner ~= nil
                and owner.prefab == "wx78"
                and IsKnownMaterial(inst_obj.prefab)
                and not IsMaterialFull(owner, inst_obj.prefab)
            then
                return false
            end
            if old_valid_target ~= nil then
                return old_valid_target(inst_obj, target, doer)
            end
            return false
        end
    end)
end
