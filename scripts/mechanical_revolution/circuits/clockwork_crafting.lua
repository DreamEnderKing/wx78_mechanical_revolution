local CLOCKWORK_RECIPES =
{
    wx78_revolution_clockwork_knight =
    {
        prefab = "knight",
        chesstype = "knight",
        gears = 6,
        health = 40,
        name = "Clockwork Knight Recall",
        desc = "Rebuild a loyal clockwork knight in ancient ground.",
    },
    wx78_revolution_clockwork_bishop =
    {
        prefab = "bishop",
        chesstype = "bishop",
        gears = 8,
        health = 50,
        name = "Clockwork Bishop Recall",
        desc = "Rebuild a loyal clockwork bishop in ancient ground.",
    },
    wx78_revolution_clockwork_rook =
    {
        prefab = "rook",
        chesstype = "rook",
        gears = 10,
        health = 60,
        name = "Clockwork Rook Recall",
        desc = "Rebuild a loyal clockwork rook in ancient ground.",
    },
}

local ANCIENT_TILES =
{
    [WORLD_TILES.UNDERROCK] = true,
    [WORLD_TILES.BRICK_GLOW] = true,
    [WORLD_TILES.TILES_GLOW] = true,
    [WORLD_TILES.TRIM_GLOW] = true,
}

local function GetBuilderPoint(builder, pt)
    if pt ~= nil then
        return pt
    end
    if builder ~= nil and builder.Transform ~= nil then
        return builder:GetPosition()
    end
end

local function IsOnAncientGround(builder, pt)
    pt = GetBuilderPoint(builder, pt)
    if pt == nil or TheWorld == nil or TheWorld.Map == nil then
        return false
    end

    return ANCIENT_TILES[TheWorld.Map:GetTileAtPoint(pt.x, pt.y, pt.z)] == true
end

local function HasChessModule(builder)
    local upgrademoduleowner = builder ~= nil and builder.components ~= nil and builder.components.upgrademoduleowner or nil
    return upgrademoduleowner ~= nil and upgrademoduleowner:GetModuleTypeCount("chess") > 0
end

local function GetClockworkTracker(builder)
    return builder ~= nil and builder.components ~= nil and builder.components.clockworktracker or nil
end

local function CanAddClockworkType(builder, chesstype)
    local tracker = GetClockworkTracker(builder)
    if tracker == nil then
        return false
    end

    return tracker:CanAddClockwork({
        HasTag = function(_, tag)
            return tag == chesstype
        end,
    })
end

local function CanBuildClockwork(recipe, builder, pt)
    local data = CLOCKWORK_RECIPES[recipe.name]
    if data == nil then
        return false
    end

    if not HasChessModule(builder) then
        return false
    end

    if not IsOnAncientGround(builder, pt) then
        return false
    end

    if not CanAddClockworkType(builder, data.chesstype) then
        return false
    end

    return true
end

local function MakeBuiltClockworkLoyal(inst, builder)
    if inst.components.follower == nil or builder == nil or not builder:IsValid() then
        return
    end

    if not HasChessModule(builder) or not CanAddClockworkType(builder, inst:HasTag("knight") and "knight" or inst:HasTag("bishop") and "bishop" or "rook") then
        return
    end

    inst.components.follower:SetLeader(builder)
    inst.components.follower.neverexpire = true
    inst.components.follower.keepdeadleader = true
    inst.components.follower.keepleaderduringminigame = true
    inst.components.follower:KeepLeaderOnAttacked()

    if inst.components.combat ~= nil then
        inst.components.combat:SetTarget(nil)
    end

    local tracker = GetClockworkTracker(builder)
    if tracker ~= nil then
        tracker:AddClockwork(inst)
    end

    inst:AddTag("wx78_revolution_clockwork")
end

local function OnClockworkBuilt(inst, data)
    local builder = data ~= nil and data.builder or nil
    if builder ~= nil and builder:HasTag("upgrademoduleowner") then
        MakeBuiltClockworkLoyal(inst, builder)
    end
end

local function AddBuiltListener(inst)
    if not TheWorld.ismastersim then
        return
    end

    inst:ListenForEvent("onbuilt", OnClockworkBuilt)
end

for _, prefab in ipairs({ "knight", "bishop", "rook" }) do
    AddPrefabPostInit(prefab, AddBuiltListener)
end

STRINGS.NAMES = STRINGS.NAMES or {}
STRINGS.RECIPE_DESC = STRINGS.RECIPE_DESC or {}

for recname, data in pairs(CLOCKWORK_RECIPES) do
    local upper = string.upper(recname)
    STRINGS.NAMES[upper] = data.name
    STRINGS.RECIPE_DESC[upper] = data.desc

    AddRecipe2(recname,
        {
            Ingredient("gears", data.gears),
            Ingredient(CHARACTER_INGREDIENT.HEALTH, data.health),
        },
        TECH.NONE,
        {
            builder_tag = "upgrademoduleowner",
            product = data.prefab,
            description = recname,
            image = "gears.tex",
            no_deconstruction = true,
            dropitem = true,
            canbuild = CanBuildClockwork,
        },
        { "CHARACTER", "MAGIC" }
    )
end
