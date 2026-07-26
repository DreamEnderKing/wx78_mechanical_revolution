-- ============================================================================
-- Third-row crafting filter buttons for WX-78 material system.
-- Adds Ancient, Shadow Forge, Lunar Forge filters to the crafting menu's
-- filter grid, showing material-unlocked recipes without needing the station.
-- ============================================================================

local MATERIAL_FILTER_DEFS =
{
    {
        name = "MATERIAL_ANCIENT",
        atlas = function() return resolvefilepath("images/hud.xml") end,
        image = "tab_crafting_table.tex",
        station_tag = "ancient_station",
        use_static_list = true,
        recipes = {},
    },
    {
        name = "MATERIAL_SHADOWFORGING",
        atlas = function() return resolvefilepath("images/crafting_menu_icons.xml") end,
        image = "station_shadow_forge.tex",
        station_tag = "shadow_forge",
        recipes = {},
    },
    {
        name = "MATERIAL_LUNARFORGING",
        atlas = function() return resolvefilepath("images/crafting_menu_icons.xml") end,
        image = "station_lunar_forge.tex",
        station_tag = "lunar_forge",
        recipes = {},
    },
}

-- Helper: check if a recipe belongs to a material filter
local function RecipeMatchesFilter(recipe, filter_def)
    if recipe == nil then
        return false
    end
    -- Direct station_tag match (covers shadow_forge, lunar_forge, and some ancient)
    if recipe.station_tag == filter_def.station_tag then
        return true
    end
    -- For ancient filter: recipes with ANCIENT tech level 2 or 4 and no station_tag.
    -- TECH.ANCIENT_TWO = {ANCIENT=2}, TECH.ANCIENT_FOUR = {ANCIENT=4}.
    -- TECH.LOST has ANCIENT=10 which we exclude.
    if filter_def.use_static_list
        and recipe.station_tag == nil
        and recipe.level ~= nil
    then
        local ancient = recipe.level.ANCIENT or 0
        if ancient == 2 or ancient == 4 then
            return true
        end
    end
    return false
end

-- Register filter defs and filters
for _, filter_def in ipairs(MATERIAL_FILTER_DEFS) do
    table.insert(CRAFTING_FILTER_DEFS, filter_def)
    CRAFTING_FILTERS[filter_def.name] = filter_def
end

-- Localized names
STRINGS.UI.CRAFTING_FILTERS = STRINGS.UI.CRAFTING_FILTERS or {}
STRINGS.UI.CRAFTING_FILTERS.MATERIAL_ANCIENT = "远古伪科学站"
STRINGS.UI.CRAFTING_FILTERS.MATERIAL_SHADOWFORGING = "暗影术基座"
STRINGS.UI.CRAFTING_FILTERS.MATERIAL_LUNARFORGING = "辉煌铁匠铺"

-- Build a set for quick lookup
local material_filter_set = {}
for _, filter_def in ipairs(MATERIAL_FILTER_DEFS) do
    material_filter_set[filter_def.name] = true
end

-- ============================================================================
-- Patch CraftingMenuWidget
-- ============================================================================
AddClassPostConstruct("widgets/redux/craftingmenu_widget", function(self)
    if self.owner == nil or self.owner.prefab ~= "wx78" then
        return
    end

    print("[WX78_TAB_DEBUG] Patching CraftingMenuWidget for WX78")

    -- Hook UpdateFilterButtons to dynamically fill recipes and control visibility
    local old_UpdateFilterButtons = self.UpdateFilterButtons
    function self:UpdateFilterButtons(...)
        local result = old_UpdateFilterButtons(self, ...)

        local builder = self.owner ~= nil and self.owner.replica.builder or nil
        if builder ~= nil then
            for _, filter_def in ipairs(MATERIAL_FILTER_DEFS) do
                local button = self.filter_buttons[filter_def.name]
                if button ~= nil then
                    -- Dynamically build the recipe list for this filter
                    local recipes = {}
                    for recname, recipe in pairs(AllRecipes) do
                        if recipe ~= nil and RecipeMatchesFilter(recipe, filter_def) then
                            if builder:KnowsRecipe(recname) then
                                table.insert(recipes, recname)
                            end
                        end
                    end
                    filter_def.recipes = recipes

                    -- Show/hide based on whether any recipe is unlocked
                    if #recipes > 0 then
                        if not button:IsVisible() then
                            button:Show()
                        end
                    else
                        if button:IsVisible() then
                            button:Hide()
                        end
                    end
                end
            end
        end

        return result
    end

    -- Hook ApplyFilters to handle our material filters
    local old_ApplyFilters = self.ApplyFilters
    function self:ApplyFilters(...)
        local current_filter = self.current_filter_name
        if current_filter ~= nil and material_filter_set[current_filter] then
            self.filtered_recipes = {}

            local filter_def = CRAFTING_FILTERS[current_filter]
            local builder = self.owner ~= nil and self.owner.replica.builder or nil

            print("[WX78_TAB_DEBUG] ApplyFilters: filter=" .. current_filter .. " station_tag=" .. tostring(filter_def.station_tag))

            for i, recipe_name in metaipairs(self.sort_class) do
                local data = self.crafting_hud.valid_recipes[recipe_name]
                if data and
                    (not data.meta.hide_due_to_missing_skin) and
                    data.meta.build_state ~= "hide" and
                    RecipeMatchesFilter(data.recipe, filter_def) and
                    builder ~= nil and builder:KnowsRecipe(recipe_name)
                then
                    print("[WX78_TAB_DEBUG]   + " .. recipe_name .. " station_tag=" .. tostring(data.recipe.station_tag) .. " ANCIENT=" .. tostring(data.recipe.level ~= nil and data.recipe.level.ANCIENT))
                    table.insert(self.filtered_recipes, data)
                end
            end

            if self.crafting_hud:IsCraftingOpen() then
                self:UpdateRecipeGrid(self.focus and not TheFrontEnd.tracking_mouse)
            else
                self.recipe_grid.dirty = true
            end
        else
            old_ApplyFilters(self, ...)
        end
    end
end)
