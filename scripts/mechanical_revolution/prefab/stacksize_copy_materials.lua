local DEFAULT_COPY_MATERIAL_DAYS =
{
    -- Simple materials: 1 day
    cutgrass = 1,
    twigs = 1,
    rocks = 1,
    flint = 1,
    charcoal = 1,
    -- Advanced resources: 3 days
    goldnugget = 3,
    livinglog = 3,
    marble = 3,
    moonrocknugget = 3,
    moonglass = 3,
    horrorfuel = 3,
    -- Rare resources: 5 days
    thulecite = 5,
    purehorror = 5,
    lunarplant_husk = 5,
    voidcloth = 5,
    redgem = 5,
    bluegem = 5,
    yellowgem = 5,
    orangegem = 5,
    purplegem = 5,
    greengem = 5,
    -- Top-tier resources: 10 days
    dreadstone = 10,
    purebrilliance = 10,
}

local function CopyTable(source)
    local copy = {}
    for prefab, days in pairs(source or {}) do
        copy[prefab] = days
    end
    return copy
end

local function ParseConfigString(config)
    if type(config) ~= "string" or config == "" then
        return nil
    end

    local parsed = {}
    for entry in string.gmatch(config, "([^,]+)") do
        local prefab, days = string.match(entry, "^%s*([%w_]+)%s*:%s*([%d%.]+)%s*$")
        days = days ~= nil and tonumber(days) or nil
        if prefab ~= nil and days ~= nil and days > 0 then
            parsed[prefab] = days
        end
    end

    return next(parsed) ~= nil and parsed or nil
end

local function GetCopyMaterialDays()
    return CopyTable(DEFAULT_COPY_MATERIAL_DAYS)
end

return
{
    DEFAULT_COPY_MATERIAL_DAYS = DEFAULT_COPY_MATERIAL_DAYS,
    GetCopyMaterialDays = GetCopyMaterialDays,
}
