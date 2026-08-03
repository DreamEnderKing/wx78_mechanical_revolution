local ENABLE_PASSIVES = GetModConfigData("material_passives") ~= false

local function GetRecipesByTech(tech_key, min_level)
    local recipes = {}
    for recname, recipe in pairs(AllRecipes) do
        if recipe.level ~= nil then
            local level = recipe.level[tech_key] or 0
            if level >= min_level and level < 10 then
                table.insert(recipes, recname)
            end
        end
    end
    return recipes
end

local function GetAncientRecipes()
    local recipes = {}
    for recname, recipe in pairs(AllRecipes) do
        if recipe.level ~= nil then
            local ancient = recipe.level.ANCIENT or 0
            if ancient == 2 or ancient == 4 then
                table.insert(recipes, recname)
            end
        end
    end
    return recipes
end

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

local GOLD_RECIPES =
{
    { amount = 2, recipes = GetRecipesByTech("SCIENCE", 1) },
    { amount = 5, recipes = GetRecipesByTech("SCIENCE", 2) },
    { amount = 10, recipes = { "transmute_log", "transmute_twigs", "transmute_flint", "transmute_rocks", "transmute_meat", "transmute_smallmeat" }, explicit = true },
    { amount = 12, recipes = CombineRecipes({ "bookstation" }, GetRecipesByTech("BOOKCRAFT", 1)), tags = { "bookbuilder", "reader" } },
    { amount = 15, recipes = { "transmute_bluegem", "transmute_redgem", "transmute_purplegem", "transmute_goldnugget", "transmute_nitre", "transmute_marble", "transmute_cutstone", "transmute_moonrocknugget" }, explicit = true },
    { amount = 20, recipes = { "transmute_orangegem", "transmute_yellowgem", "transmute_greengem", "transmute_opalpreciousgem", "transmute_horrorfuel", "transmute_dreadstone", "transmute_nightmarefuel", "transmute_purebrilliance", "transmute_moonglass_charged" }, explicit = true },
}

local LIVINGLOG_RECIPES =
{
    { amount = 5, recipes = GetRecipesByTech("MAGIC", 3) },
    { amount = 10, recipes = CombineRecipes(GetRecipesByTech("MAGIC", 4), GetRecipesByTech("CELESTIAL", 1)) },
    { amount = 15, recipes = GetAncientRecipes() },
    { amount = 20, recipes = GetRecipesByTech("SHADOWFORGING", 1), requires_shadow = 5 },
    { amount = 20, recipes = GetRecipesByTech("LUNARFORGING", 1), requires_lunar = 5 },
}

local MATERIAL_RECIPE_SET = {}
local EXPLICIT_RECIPE_SET = {}
for _, rows in ipairs({ GOLD_RECIPES, LIVINGLOG_RECIPES }) do
    for _, row in ipairs(rows) do
        for _, recname in ipairs(row.recipes or {}) do
            MATERIAL_RECIPE_SET[recname] = true
            if row.explicit then
                EXPLICIT_RECIPE_SET[recname] = true
            end
        end
    end
end

local function GetMaterials(inst)
    return inst.components ~= nil and inst.components.wx78_revolution_materials or nil
end

local function GetRecipeName(recipe)
    return type(recipe) == "string" and recipe or recipe ~= nil and recipe.name or nil
end

local function RowRequirementsMet(row, stats)
    return (not row.requires_alignment or math.max(stats.shadow_level or 0, stats.lunar_level or 0) >= row.requires_alignment)
        and (not row.requires_shadow or (stats.shadow_level or 0) >= row.requires_shadow)
        and (not row.requires_lunar or (stats.lunar_level or 0) >= row.requires_lunar)
end

local function IsUnlockedByRows(inst, rows, material_prefab, recname)
    local materials = GetMaterials(inst)
    if materials == nil then
        return false
    end

    local amount = materials:GetAmount(material_prefab)
    local stats = materials:GetStats()
    for _, row in ipairs(rows) do
        if amount >= row.amount and RowRequirementsMet(row, stats) then
            for _, recipe in ipairs(row.recipes or {}) do
                if recipe == recname then
                    return row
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

    local gold_row = IsUnlockedByRows(inst, GOLD_RECIPES, "goldnugget", recname)
    local living_row = IsUnlockedByRows(inst, LIVINGLOG_RECIPES, "livinglog", recname)
    local matched_row = gold_row or living_row
    if not matched_row then
        return false
    end

    if matched_row.explicit then
        return true
    end

    local old_can = inst._wx78_old_can_learn
    return old_can ~= nil and old_can(inst.components.builder, recname)
end

local function IsKnownMaterialRecipe(self, recipe)
    local recname = GetRecipeName(recipe)
    return recname ~= nil
        and MATERIAL_RECIPE_SET[recname]
        and self.classified ~= nil
        and self.classified.recipes[recname] ~= nil
        and self.classified.recipes[recname]:value()
end

-- Reading books requires the reader component; the reader tag alone only lets
-- WX-78 craft them. Same behavior as Wickerbottom/Maxwell: reading while
-- insane summons a shadow creature.
local SHADOWCREATURE_MUST_TAGS = { "shadowcreature", "_combat", "locomotor" }
local SHADOWCREATURE_CANT_TAGS = { "INLIMBO", "notaunt" }

local function OnReadFn(inst, book)
    if inst.components.sanity:IsInsane() then
        local x, y, z = inst.Transform:GetWorldPosition()
        local ents = TheSim:FindEntities(x, y, z, 16, SHADOWCREATURE_MUST_TAGS, SHADOWCREATURE_CANT_TAGS)
        if #ents < TUNING.BOOK_MAX_SHADOWCREATURES then
            TheWorld.components.shadowcreaturespawner:SpawnShadowCreature(inst)
        end
    end
end

local function UpdateTags(inst)
    local materials = GetMaterials(inst)
    local gold = materials ~= nil and materials:GetAmount("goldnugget") or 0
    if gold >= 12 then
        inst:AddTag("bookbuilder")
        inst:AddTag("reader")
        if inst.components.reader == nil then
            inst:AddComponent("reader")
            inst.components.reader:SetOnReadFn(OnReadFn)
        end
    else
        inst:RemoveTag("bookbuilder")
        inst:RemoveTag("reader")
        if inst.components.reader ~= nil then
            inst:RemoveComponent("reader")
        end
    end

    inst:AddTag("wx78_material_tech")
end

local function UnlockRows(inst, rows, material_prefab)
    local materials = GetMaterials(inst)
    if materials == nil or inst.components.builder == nil then
        return
    end

    local amount = materials:GetAmount(material_prefab)
    local stats = materials:GetStats()
    for _, row in ipairs(rows) do
        if amount >= row.amount and RowRequirementsMet(row, stats) then
            for _, recname in ipairs(row.recipes or {}) do
                if AllRecipes[recname] ~= nil then
                    if row.explicit or inst.components.builder:CanLearn(recname) then
                        inst.components.builder:AddRecipe(recname)
                    end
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

    if inst.components.builder ~= nil then
        for recname, _ in pairs(MATERIAL_RECIPE_SET) do
            if not EXPLICIT_RECIPE_SET[recname]
                and inst.components.builder.recipes[recname]
                and not inst.components.builder:CanLearn(recname) then
                inst.components.builder:RemoveRecipe(recname)
            end
        end
    end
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

    self.inst._wx78_old_can_learn = self.CanLearn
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
    -- Also trigger crafting UI refresh when materials change
    inst:ListenForEvent("wx78_revolution_materials_changed", function()
        inst:PushEvent("refreshcrafting")
    end)
end)
