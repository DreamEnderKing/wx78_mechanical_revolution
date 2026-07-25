local MaterialDefs = require("mechanical_revolution/material_defs")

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
    end
    return old_applymodule_fn(act)
end

AddComponentAction("INVENTORY", "wx78_revolution_materialitem", function(inst, doer, actions)
    if doer ~= nil
        and not (doer.replica ~= nil and doer.replica.rider ~= nil and doer.replica.rider:IsRiding())
        and inst:HasTag("wx78_revolution_material")
        and doer.prefab == "wx78"
    then
        table.insert(actions, ACTIONS.APPLYMODULE)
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

-- For nightmarefuel and horrorfuel, the vanilla game uses useabletargeteditem
-- (USEITEM action) for WX-78's shadow skill tree consumption. This takes priority
-- over our APPLYMODULE embedding. Override the ValidTarget check so that embedding
-- takes priority when the material is not yet full, and vanilla consumption only
-- becomes available once the material is maxed out.
local SHADOW_FUEL_PREFABS = { nightmarefuel = true, horrorfuel = true }
for prefab in pairs(SHADOW_FUEL_PREFABS) do
    AddPrefabPostInit(prefab, function(inst)
        local old_valid_target = inst.UseableTargetedItem_ValidTarget
        inst.UseableTargetedItem_ValidTarget = function(target, doer)
            local owner = target or doer
            if owner ~= nil
                and owner.prefab == "wx78"
                and owner.components ~= nil
                and owner.components.wx78_revolution_materials ~= nil
                and owner.components.wx78_revolution_materials:IsKnownMaterial(inst.prefab)
                and not owner.components.wx78_revolution_materials:IsFull(inst.prefab)
            then
                -- Material not full yet: block vanilla USEITEM, force embedding via APPLYMODULE
                return false
            end
            -- Material full or not WX-78: fall back to vanilla behavior
            if old_valid_target ~= nil then
                return old_valid_target(target, doer)
            end
            return false
        end
    end)
end
