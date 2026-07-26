-- ============================================================================
-- Third-row crafting tabs for WX-78 material system.
-- Shows material-unlocked crafting station recipes (Ancient, Shadow Forge,
-- Lunar Forge) as standalone tabs without needing to stand near the station.
-- ============================================================================

local MATERIAL_CRAFTING_TABS =
{
    {
        str = "MATERIAL_ANCIENT",
        sort = 200,
        icon = "tab_crafting_table.tex",
        station_tag = "ancient_station",
        icon_atlas = nil, -- uses default hud.xml
    },
    {
        str = "MATERIAL_SHADOWFORGING",
        sort = 201,
        icon = "station_shadow_forge.tex",
        station_tag = "shadow_forge",
        icon_atlas = "images/crafting_menu_icons.xml",
    },
    {
        str = "MATERIAL_LUNARFORGING",
        sort = 202,
        icon = "station_lunar_forge.tex",
        station_tag = "lunar_forge",
        icon_atlas = "images/crafting_menu_icons.xml",
    },
}

-- Register custom recipe tabs for WX-78 only
for _, tabdef in ipairs(MATERIAL_CRAFTING_TABS) do
    tabdef.owner_tag = "wx78_material_tech"
    table.insert(CUSTOM_RECIPETABS, tabdef)
end

-- Add localized tab names
local TAB_STR = STRINGS.TABS or {}
TAB_STR.MATERIAL_ANCIENT = "远古伪科学站"
TAB_STR.MATERIAL_SHADOWFORGING = "暗影术基座"
TAB_STR.MATERIAL_LUNARFORGING = "辉煌铁匠铺"

-- Build a set of our material tab definitions for quick lookup
local material_tab_set = {}
for _, tabdef in ipairs(MATERIAL_CRAFTING_TABS) do
    material_tab_set[tabdef] = true
end

-- Helper: check if a recipe is unlocked via materials (avoids circular dep)
local function IsMaterialRecipeUnlocked(inst, recname)
    -- Use the original CanLearn stored on inst to avoid recursion
    if inst._wx78_old_can_learn ~= nil and inst.components.builder ~= nil then
        if not inst._wx78_old_can_learn(inst.components.builder, recname) then
            return false
        end
    end
    -- Check if the recipe is known via material system
    if inst.components.builder ~= nil then
        return inst.components.builder:KnowsRecipe(recname, true)
            and not inst.components.builder:KnowsRecipe(recname)
            and inst._wx78_old_can_learn ~= nil
            and inst._wx78_old_can_learn(inst.components.builder, recname)
    end
    return false
end

-- Patch CraftTabs to add our third-row material tabs
AddClassPostConstruct("widgets/crafttabs", function(self)
    if self.owner == nil or self.owner.prefab ~= "wx78" then
        return
    end

    -- Override the select function for our material tabs after they're created.
    self.inst:DoTaskInTime(0, function()
        for _, tabdef in ipairs(MATERIAL_CRAFTING_TABS) do
            local tab = self.tabbyfilter[tabdef]
            if tab ~= nil then
                tab.selectfn = function(widget)
                    if not self.controllercraftingopen then
                        local filter_fn = function(recname)
                            local recipe = GetValidRecipe(recname)
                            if recipe == nil or recipe.station_tag ~= tabdef.station_tag then
                                return false
                            end
                            local builder = self.owner.replica.builder
                            return builder ~= nil and builder:KnowsRecipe(recname)
                        end
                        self.crafting:SetFilter(filter_fn)
                        self.crafting:Open()
                        self.preventautoclose = nil
                    end
                end
                self.tabs:HideTab(tab)
            end
        end
    end)

    -- Hook HideTab to prevent the original DoUpdateRecipes from hiding
    -- our material tabs (which it would do since recipe.tab never matches
    -- our custom tab definitions).
    local tabs = self.tabs
    local old_HideTab = tabs.HideTab
    function tabs:HideTab(tab, ...)
        if tab ~= nil and tab.filter ~= nil and material_tab_set[tab.filter] then
            return
        end
        return old_HideTab(self, tab, ...)
    end

    -- Patch DoUpdateRecipes to manage our material tabs' visibility.
    local old_DoUpdateRecipes = self.DoUpdateRecipes
    function self:DoUpdateRecipes(...)
        local builder = self.owner ~= nil and self.owner.replica.builder or nil
        if builder ~= nil then
            for _, tabdef in ipairs(MATERIAL_CRAFTING_TABS) do
                local tab = self.tabbyfilter[tabdef]
                if tab ~= nil then
                    local has_unlocked = false
                    for recname, recipe in pairs(AllRecipes) do
                        if recipe ~= nil and recipe.station_tag == tabdef.station_tag then
                            if builder:KnowsRecipe(recname) then
                                has_unlocked = true
                                break
                            end
                        end
                    end

                    if has_unlocked then
                        self.tabs:ShowTab(tab)
                    else
                        old_HideTab(tabs, tab)
                    end
                end
            end
        end

        old_DoUpdateRecipes(self, ...)
    end
end)
