# WX78: Mechanical Revolution

## Direction

- This mod combines selected ideas from:
  - Mod A: `3049588674`, WX-78: Mechanical Ascent, material-based self enhancement.
  - Mod B: `3389064183`, WX78 Mechanical Ascent, broad circuit-function changes.
- Add features incrementally and keep each feature behind a config switch.

## Hard Constraints

- Do not modify WX-78 circuit slot count.
- Do not patch `SetMaxCharge`, `WX78_INITIAL_MAXCHARGELEVEL`, `WX78_MAXCHARGELEVEL_SKILL`, or `wx78_circuitry_slot_1` unless explicitly requested.
- Let vanilla skill-tree logic handle the 6/7 circuit-slot behavior.
- Prefer changing circuit/module effects over changing loading, migration, or skill-tree timing.

## Current Feature

- `scanner_enhancement`: imports Mod A's scanner container and scanalyzer behavior.
- `scanner_generate_gears`: controls scanner-container gear generation, currently 1 Gear every 2 days.
- `material_enhancement`: adds the new material enhancement component and equipment-slot repair foundation.
- `material_embedding`: controls the Apply Module material embedding action.
- `material_passives`: controls passive stat effects from embedded materials.
- `equipment_repair`: controls equipped item repair ticks.
- `clone_enhancement`: mirrors combat-relevant material passives (gear multiplier, defense; planar damage intentionally excluded) and equipment repair onto the possessed body (`wx78_possessedbody`).
- `polarity_enhancement`: shadow/lunar polarity system with a material-panel toggle. Shadow tendency: alignment bonus, body crit, lifesteal, crit work, shadow affinity (`shadowdominance` tags at shadow >= 3). Lunar tendency: clone base multiplier (0.5 -> 1.0). Off-side full level grants +20% physical reduction, +10 planar defense, and +20 planar damage.
- `convenience_recipes`: controls WX-78-only Bio Data/Papyrus exchange, Transistor to Scrap conversion, and stat-to-Gear synthesis recipes.
- `skilltree_enhancement`: raises WX-78's skill point cap to 25 and removes Shadow/Lunar allegiance mutual exclusion.
- `circuit_enhancement`: master switch for circuit changes.
- `bee_trinity_circuit`: makes Beanbooster combine the three super alpha dimension circuits while keeping vanilla Beanbooster healing/shield behavior.
- `circuits/core.lua`: keeps low-risk circuit recipe, scan, combat, and passive changes.
- `circuits/stacksize_copy.lua`: handles Spatializer material copying from configured `prefab:days` entries.
- `circuits/clockwork_crafting.lua`: adds Chess Circuit gated clockwork recall recipes on ancient ground.
- `stacksize_copy_material_config`: controls future Spatializer material copy entries as `prefab:days`.

## Material System Notes

- Keep equipment repair in `scripts/mechanical_revolution/equipment_repair.lua`.
- Keep editable repair prefab lists in `scripts/mechanical_revolution/prefab/equipment_repair_lists.lua`.
- Prefer explicit prefab allowlists for shadow/lunar/electric/ancient repair categories; tags may be used only as a secondary convenience after manual lists are stable.
- Scrap wire (trinket_6) is a fixed module-effect amplifier (`scrap_wire.lua`, `times = 1 + ratio`), applied per effect (attribute chips, Beanbooster, speed, screech, stacksize copying, heat/cold/music immunity thresholds). Do not reintroduce the old `GetModuleTypeCount` multiplier.
- Saltrock and butter are intentionally excluded from the first material system; do not re-add without a new explicit design.
- Keep the future Spatializer material copy defaults in `scripts/mechanical_revolution/prefab/stacksize_copy_materials.lua`; prefer `prefab:days` entries and avoid hard-coding the list in the circuit logic.
