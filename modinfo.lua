name = "WX78: Mechanical Revolution"
author = "Dream & Codex"
version = "1.4.2"
description = "WX78: Mechanical Revolution. Keeps vanilla skill-tree slot logic and improves WX-78 systems one piece at a time."

icon = "modicon.tex"
icon_atlas = "modicon.xml"

api_version = 10
dst_compatible = true
dont_starve_compatible = false
reign_of_giants_compatible = false
shipwrecked_compatible = false

all_clients_require_mod = true
client_only_mod = false

server_filter_tags = { "wx78", "compatibility" }

configuration_options = {
    {
        name = "scanner_enhancement",
        label = "Scanner Enhancement",
        hover = "Enable Bio Scanalyzer speed and portable container enhancements from Mod A.",
        options = {
            { description = "On", data = true },
            { description = "Off", data = false },
        },
        default = true,
    },
    {
        name = "scanner_generate_gears",
        label = "Scanner Gear Generation",
        hover = "Allow the Bio Scanalyzer container to generate one Gear every two days.",
        options = {
            { description = "On", data = true },
            { description = "Off", data = false },
        },
        default = true,
    },
    {
        name = "material_enhancement",
        label = "Material Enhancement",
        hover = "Master switch for WX-78 Mechanical Revolution material systems.",
        options = {
            { description = "On", data = true },
            { description = "Off", data = false },
        },
        default = true,
    },
    {
        name = "material_embedding",
        label = "Material Embedding",
        hover = "Allow WX-78 to embed enhancement materials with the Apply Module action.",
        options = {
            { description = "On", data = true },
            { description = "Off", data = false },
        },
        default = true,
    },
    {
        name = "material_passives",
        label = "Material Passives",
        hover = "Enable passive stats from embedded materials: defense, waterproofing, knockback resistance, planar damage, and related effects.",
        options = {
            { description = "On", data = true },
            { description = "Off", data = false },
        },
        default = true,
    },
    {
        name = "equipment_repair",
        label = "Equipment Repair",
        hover = "Enable equipped item repair from thulecite, transistors, and iridescent gems.",
        options = {
            { description = "On", data = true },
            { description = "Off", data = false },
        },
        default = true,
    },
    {
        name = "material_panel",
        label = "Material Panel",
        hover = "Show a WX-78 HUD button for material progress and current attribute summary.",
        options = {
            { description = "On", data = true },
            { description = "Off", data = false },
        },
        default = true,
    },
    {
        name = "material_removal",
        label = "Material Removal",
        hover = "Remove embedded materials with the Circuit Extractor by clicking them in the material panel (Shift+Click removes the whole stack).",
        options = {
            { description = "On", data = true },
            { description = "Off", data = false },
        },
        default = true,
    },
    {
        name = "clone_enhancement",
        label = "Clone Enhancement",
        hover = "Master switch for possessed body (clone) enhancements: mirrored material combat passives and equipment repair.",
        options = {
            { description = "On", data = true },
            { description = "Off", data = false },
        },
        default = true,
    },
    {
        name = "clone_material_passives",
        label = "Clone Material Passives",
        hover = "Mirror combat-relevant material passives (gear damage, planar damage, defense, circuit count) onto the possessed body.",
        options = {
            { description = "On", data = true },
            { description = "Off", data = false },
        },
        default = true,
    },
    {
        name = "clone_equipment_repair",
        label = "Clone Equipment Repair",
        hover = "Let the possessed body repair its equipped gear using the mirrored material stats. Requires Equipment Repair.",
        options = {
            { description = "On", data = true },
            { description = "Off", data = false },
        },
        default = true,
    },
    {
        name = "polarity_enhancement",
        label = "Alignment Polarity",
        hover = "Enable the shadow/lunar polarity system: a material panel toggle that routes alignment bonuses, crit, lifesteal, crit work, shadow affinity, clone damage and defensive passives by tendency.",
        options = {
            { description = "On", data = true },
            { description = "Off", data = false },
        },
        default = true,
    },
    {
        name = "convenience_recipes",
        label = "Convenience Recipes",
        hover = "Enable WX-78-only utility recipes: Bio Data/Papyrus exchange, Transistor to Scrap conversion, and stat-to-Gear synthesis.",
        options = {
            { description = "On", data = true },
            { description = "Off", data = false },
        },
        default = true,
    },
    {
        name = "skilltree_enhancement",
        label = "Skill Tree Enhancement",
        hover = "Raise WX-78's skill point cap to 25 and allow both Shadow and Lunar allegiance skills.",
        options = {
            { description = "On", data = true },
            { description = "Off", data = false },
        },
        default = true,
    },
    {
        name = "circuit_enhancement",
        label = "Circuit Enhancement",
        hover = "Master switch for WX-78 Mechanical Revolution circuit changes.",
        options = {
            { description = "On", data = true },
            { description = "Off", data = false },
        },
        default = true,
    },
    {
        name = "bee_trinity_circuit",
        label = "Beanbooster Trinity",
        hover = "Make the Beanbooster Circuit combine super Health, Sanity, and Hunger circuit stats while keeping its vanilla healing and shield effects.",
        options = {
            { description = "On", data = true },
            { description = "Off", data = false },
        },
        default = true,
    },
    {
        name = "scanner_container_hotkey",
        label = "Scanner Container Hotkey",
        hover = "Open or close the Bio Scanalyzer container. Default: B.",
        options = {
            { description = "Off", data = false },
            { description = "B", data = 98 },
            { description = "G", data = 103 },
            { description = "H", data = 104 },
            { description = "J", data = 106 },
            { description = "K", data = 107 },
            { description = "L", data = 108 },
            { description = "N", data = 110 },
            { description = "R", data = 114 },
            { description = "V", data = 118 },
            { description = "X", data = 120 },
            { description = "Z", data = 122 },
        },
        default = 98,
    },
    {
        name = "debug_logs",
        label = "Debug Logs",
        hover = "Print WX-78 Mechanical Revolution messages to the game log.",
        options = {
            { description = "Off", data = false },
            { description = "On", data = true },
        },
        default = false,
    },
}
