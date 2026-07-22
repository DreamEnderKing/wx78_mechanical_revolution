local DEFAULT_COPY_MATERIAL_DAYS =
{
    rope = 2,
    boards = 2,
    cutstone = 2,
    moonrocknugget = 3,
    thulecite = 4,
    marble = 3,
    horrorfuel = 3,
    moonglass_charged = 3,
    purebrilliance = 5,
    dreadstone = 5,
    beeswax = 3,
    charcoal = 2,
    twigs = 1,
    trinket_6 = 2,
    gears = 4,
    goldnugget = 2,
    livinglog = 4,
    redgem = 5,
    bluegem = 5,
    yellowgem = 5,
    orangegem = 6,
    purplegem = 6,
    greengem = 8,
    opalpreciousgem = 10,
    transistor = 3,
    lunarplant_husk = 4,
    voidcloth = 4,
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
    local config = GetModConfigData("stacksize_copy_material_config")
    if config == false then
        return {}
    end

    return ParseConfigString(config) or CopyTable(DEFAULT_COPY_MATERIAL_DAYS)
end

return
{
    DEFAULT_COPY_MATERIAL_DAYS = DEFAULT_COPY_MATERIAL_DAYS,
    GetCopyMaterialDays = GetCopyMaterialDays,
    ParseConfigString = ParseConfigString,
}
