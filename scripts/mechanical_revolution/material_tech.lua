local ENABLE_PASSIVES = GetModConfigData("material_passives") ~= false

local GOLD_RECIPES =
{
    { amount = 2, recipes = { "researchlab" } },
    { amount = 5, recipes = { "researchlab2" } },
    { amount = 10, recipes = { "transmute_log", "transmute_twigs", "transmute_flint", "transmute_rocks", "transmute_meat", "transmute_smallmeat" } },
    { amount = 12, recipes = { "bookstation", "book_horticulture", "book_research_station", "book_birds", "book_fish", "book_light", "book_rain" }, tags = { "bookbuilder", "reader" } },
    { amount = 15, recipes = { "transmute_bluegem", "transmute_redgem", "transmute_purplegem", "transmute_goldnugget", "transmute_nitre", "transmute_marble", "transmute_cutstone", "transmute_moonrocknugget" } },
    { amount = 20, recipes = { "transmute_orangegem", "transmute_yellowgem", "transmute_greengem", "transmute_opalpreciousgem", "transmute_horrorfuel", "transmute_dreadstone", "transmute_nightmarefuel", "transmute_purebrilliance", "transmute_moonglass_charged" } },
}

local CELESTIAL_STATION_RECIPES =
{
    "moonrockidol",
    "multiplayer_portal_moonrock_constr_plans",
    "moon_mushroomhat",
    "bathbomb",
    "moonglassaxe",
    "glasscutter",
    "carpentry_blade_moonglass",
    "turf_meteor",
    "turf_fungus_moon",
    "chesspiece_butterfly_sketch",
    "chesspiece_moon_sketch",
}

local function CombineRecipes(first, second)
    local recipes = {}
    for _, recname in ipairs(first or {}) do
        table.insert(recipes, recname)
    end
    for _, recname in ipairs(second or {}) do
        table.insert(recipes, recname)
    end
    return recipes
end

local LIVINGLOG_RECIPES =
{
    { amount = 5, recipes = { "researchlab4" } },
    { amount = 10, recipes = CombineRecipes({ "researchlab3" }, CELESTIAL_STATION_RECIPES) },
    { amount = 15, recipes = { "thulecite", "wall_ruins_item", "nightmare_timepiece", "orangeamulet", "yellowamulet", "greenamulet", "orangestaff", "yellowstaff", "greenstaff", "multitool_axe_pickaxe", "ruinshat", "armorruins", "ruins_bat", "eyeturret_item" } },
    { amount = 20, recipes = { "shadow_forge_kit", "lunar_forge_kit" }, requires_alignment = true },
}

local MATERIAL_RECIPE_SET = {}
for _, rows in ipairs({ GOLD_RECIPES, LIVINGLOG_RECIPES }) do
    for _, row in ipairs(rows) do
        for _, recname in ipairs(row.recipes or {}) do
            MATERIAL_RECIPE_SET[recname] = true
        end
    end
end

local function GetMaterials(inst)
    return inst.components ~= nil and inst.components.wx78_revolution_materials or nil
end

local function GetRecipeName(recipe)
    return type(recipe) == "string" and recipe or recipe ~= nil and recipe.name or nil
end

local function IsUnlockedByRows(inst, rows, material_prefab, recname)
    local materials = GetMaterials(inst)
    if materials == nil then
        return false
    end

    local amount = materials:GetAmount(material_prefab)
    local stats = materials:GetStats()
    for _, row in ipairs(rows) do
        if amount >= row.amount
            and (not row.requires_alignment or math.max(stats.shadow_level or 0, stats.lunar_level or 0) >= 5)
        then
            for _, recipe in ipairs(row.recipes or {}) do
                if recipe == recname then
                    return true
                end
            end
        end
    end
    return false
end

local function IsMaterialRecipeUnlocked(inst, recname)
    if not ENABLE_PASSIVES or inst == nil or inst.prefab ~= "wx78" or not MATERIAL_RECIPE_SET[recname] then
        return false
    end
    return IsUnlockedByRows(inst, GOLD_RECIPES, "goldnugget", recname)
        or IsUnlockedByRows(inst, LIVINGLOG_RECIPES, "livinglog", recname)
end

local function IsKnownMaterialRecipe(self, recipe)
    local recname = GetRecipeName(recipe)
    return recname ~= nil
        and MATERIAL_RECIPE_SET[recname]
        and self.classified ~= nil
        and self.classified.recipes[recname] ~= nil
        and self.classified.recipes[recname]:value()
end

local function UpdateTags(inst)
    local materials = GetMaterials(inst)
    local gold = materials ~= nil and materials:GetAmount("goldnugget") or 0
    if gold >= 12 then
        inst:AddTag("bookbuilder")
        inst:AddTag("reader")
    else
        inst:RemoveTag("bookbuilder")
        inst:RemoveTag("reader")
    end
end

local function UnlockRows(inst, rows, material_prefab)
    local materials = GetMaterials(inst)
    if materials == nil or inst.components.builder == nil then
        return
    end

    local amount = materials:GetAmount(material_prefab)
    local stats = materials:GetStats()
    for _, row in ipairs(rows) do
        if amount >= row.amount
            and (not row.requires_alignment or math.max(stats.shadow_level or 0, stats.lunar_level or 0) >= 5)
        then
            for _, recname in ipairs(row.recipes or {}) do
                if AllRecipes[recname] ~= nil then
                    inst.components.builder:AddRecipe(recname)
                end
            end
        end
    end
end

local function UpdateMaterialTech(inst)
    if not ENABLE_PASSIVES then
        return
    end

    UpdateTags(inst)
    UnlockRows(inst, GOLD_RECIPES, "goldnugget")
    UnlockRows(inst, LIVINGLOG_RECIPES, "livinglog")
end

AddComponentPostInit("builder", function(self)
    local old_knows_recipe = self.KnowsRecipe
    function self:KnowsRecipe(recipe, ignore_tempbonus, ...)
        if old_knows_recipe(self, recipe, ignore_tempbonus, ...) then
            return true
        end
        local recname = GetRecipeName(recipe)
        return recname ~= nil and IsMaterialRecipeUnlocked(self.inst, recname)
    end

    local old_can_learn = self.CanLearn
    function self:CanLearn(recname, ...)
        return old_can_learn(self, recname, ...) or IsMaterialRecipeUnlocked(self.inst, recname)
    end
end)

AddClassPostConstruct("components/builder_replica", function(self)
    local old_knows_recipe = self.KnowsRecipe
    function self:KnowsRecipe(recipe, ignore_tempbonus, ...)
        return old_knows_recipe(self, recipe, ignore_tempbonus, ...) or IsKnownMaterialRecipe(self, recipe)
    end

    local old_can_learn = self.CanLearn
    function self:CanLearn(recname, ...)
        return old_can_learn(self, recname, ...) or IsKnownMaterialRecipe(self, recname)
    end
end)

AddPrefabPostInit("wx78", function(inst)
    if TheWorld.ismastersim then
        inst:ListenForEvent("wx78_revolution_materials_changed", UpdateMaterialTech)
        inst:DoTaskInTime(0, UpdateMaterialTech)
    end
end)
