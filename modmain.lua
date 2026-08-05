GLOBAL.setmetatable(env, { __index = function(_, k) return GLOBAL.rawget(GLOBAL, k) end })

Assets = {
    Asset("ANIM", "anim/ui_wx78_backupbody_5x3.zip"),
}

PrefabFiles = PrefabFiles or {}

if GetModConfigData("scanner_enhancement") then
    modimport("scripts/prefabs/scanner_container.lua")
    modimport("scripts/prefabs/wx78_scannermodification.lua")
end

if GetModConfigData("material_enhancement") then
    if GetModConfigData("material_embedding") then
        modimport("scripts/mechanical_revolution/material_items.lua")
    end
    modimport("scripts/mechanical_revolution/material_effects.lua")
    modimport("scripts/mechanical_revolution/material_combat.lua")
    modimport("scripts/mechanical_revolution/material_tech.lua")
    modimport("scripts/mechanical_revolution/material_cooking.lua")
    modimport("scripts/widgets/tech_tabs.lua")
    if GetModConfigData("convenience_recipes") then
        modimport("scripts/mechanical_revolution/convenience_recipes.lua")
    end
    if GetModConfigData("material_panel") then
        modimport("scripts/mechanical_revolution/material_panel_ui.lua")
    end
end

if GetModConfigData("material_removal") then
    modimport("scripts/mechanical_revolution/material_removal.lua")
end

if GetModConfigData("clone_enhancement") then
    modimport("scripts/mechanical_revolution/clone/clone_enhancement.lua")
end

if GetModConfigData("polarity_enhancement") then
    modimport("scripts/mechanical_revolution/polarity.lua")
end

if GetModConfigData("skilltree_enhancement") then
    modimport("scripts/mechanical_revolution/skilltree_enhancement.lua")
end

if GetModConfigData("circuit_enhancement") then
    modimport("scripts/mechanical_revolution/circuits/core.lua")
    if GetModConfigData("bee_trinity_circuit") then
        modimport("scripts/mechanical_revolution/circuits/bee_trinity.lua")
    end
    modimport("scripts/mechanical_revolution/circuits/stacksize_copy.lua")
    modimport("scripts/mechanical_revolution/circuits/clockwork_crafting.lua")
end

modimport("scripts/mechanical_revolution/commands.lua")
