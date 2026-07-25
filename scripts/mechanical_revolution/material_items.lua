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
