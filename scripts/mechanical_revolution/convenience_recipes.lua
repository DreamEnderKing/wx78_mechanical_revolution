local function EnsureRecipeDescriptions()
    STRINGS.RECIPE_DESC = STRINGS.RECIPE_DESC or {}
    return STRINGS.RECIPE_DESC
end

local GEAR_SYNTHESIS_RECIPE = "wx78_revolution_synthesize_gears"
local GEAR_SYNTHESIS_HEALTH_COST = 60
local GEAR_SYNTHESIS_HUNGER_COST = 75
local GEAR_SYNTHESIS_SANITY_COST = 50
local GEAR_SYNTHESIS_RESERVE = 10

local function HasEnoughValue(component, field, cost)
    return component ~= nil and component[field] ~= nil and component[field] > cost + GEAR_SYNTHESIS_RESERVE
end

local function CanSynthesizeGears(recipe, builder)
    if builder == nil or builder.components == nil then
        return false
    end

    return HasEnoughValue(builder.components.health, "currenthealth", GEAR_SYNTHESIS_HEALTH_COST)
        and HasEnoughValue(builder.components.hunger, "current", GEAR_SYNTHESIS_HUNGER_COST)
        and HasEnoughValue(builder.components.sanity, "current", GEAR_SYNTHESIS_SANITY_COST)
end

AddComponentPostInit("builder", function(self)
    local OldDoBuild = self.DoBuild
    function self:DoBuild(recname, pt, rotation, skin)
        if recname ~= GEAR_SYNTHESIS_RECIPE then
            return OldDoBuild(self, recname, pt, rotation, skin)
        end

        if not self.freebuildmode and not CanSynthesizeGears(nil, self.inst) then
            return false
        end

        local success, reason = OldDoBuild(self, recname, pt, rotation, skin)
        if success and not self.freebuildmode and self.inst.components.hunger ~= nil then
            self.inst.components.hunger:DoDelta(-GEAR_SYNTHESIS_HUNGER_COST)
        end

        return success, reason
    end
end)

AddRecipe2("wx78_revolution_papyrus_to_scandata",
    {
        Ingredient("papyrus", 1),
        Ingredient(CHARACTER_INGREDIENT.SANITY, 10),
    },
    TECH.NONE,
    {
        builder_tag = "upgrademoduleowner",
        product = "scandata",
        numtogive = 4,
        no_deconstruction = true,
        description = "wx78_revolution_papyrus_to_scandata",
    },
    { "CHARACTER", "REFINE" }
)

AddRecipe2("wx78_revolution_scandata_to_papyrus",
    {
        Ingredient("scandata", 4),
        Ingredient(CHARACTER_INGREDIENT.SANITY, 10),
    },
    TECH.NONE,
    {
        builder_tag = "upgrademoduleowner",
        product = "papyrus",
        no_deconstruction = true,
        description = "wx78_revolution_scandata_to_papyrus",
    },
    { "CHARACTER", "REFINE" }
)

AddRecipe2("wx78_revolution_transistor_to_wagpunk_bits",
    {
        Ingredient("transistor", 1),
        Ingredient(CHARACTER_INGREDIENT.HEALTH, 20),
    },
    TECH.NONE,
    {
        builder_tag = "upgrademoduleowner",
        product = "wagpunk_bits",
        numtogive = 4,
        no_deconstruction = true,
        description = "wx78_revolution_transistor_to_wagpunk_bits",
    },
    { "CHARACTER", "REFINE" }
)

AddRecipe2(GEAR_SYNTHESIS_RECIPE,
    {
        Ingredient(CHARACTER_INGREDIENT.HEALTH, GEAR_SYNTHESIS_HEALTH_COST),
        Ingredient(CHARACTER_INGREDIENT.SANITY, GEAR_SYNTHESIS_SANITY_COST),
    },
    TECH.NONE,
    {
        builder_tag = "upgrademoduleowner",
        product = "gears",
        no_deconstruction = true,
        description = GEAR_SYNTHESIS_RECIPE,
        canbuild = CanSynthesizeGears,
    },
    { "CHARACTER", "REFINE" }
)

local recipe_desc = EnsureRecipeDescriptions()
recipe_desc.WX78_REVOLUTION_SYNTHESIZE_GEARS = "压缩60生命、75饱食和50理智，合成一个齿轮。"
recipe_desc.WX78_REVOLUTION_PAPYRUS_TO_SCANDATA = "把纸上的东西整理成可读数据。"
recipe_desc.WX78_REVOLUTION_SCANDATA_TO_PAPYRUS = "把数据打印回纸上。"
recipe_desc.WX78_REVOLUTION_TRANSISTOR_TO_WAGPUNK_BITS = "拆掉标准元件，取出可用废料。"
