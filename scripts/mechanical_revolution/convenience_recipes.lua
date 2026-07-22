local function EnsureRecipeDescriptions()
    STRINGS.RECIPE_DESC = STRINGS.RECIPE_DESC or {}
    return STRINGS.RECIPE_DESC
end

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

local recipe_desc = EnsureRecipeDescriptions()
recipe_desc.WX78_REVOLUTION_PAPYRUS_TO_SCANDATA = "把纸上的东西整理成可读数据。"
recipe_desc.WX78_REVOLUTION_SCANDATA_TO_PAPYRUS = "把数据打印回纸上。"
recipe_desc.WX78_REVOLUTION_TRANSISTOR_TO_WAGPUNK_BITS = "拆掉标准元件，取出可用废料。"
