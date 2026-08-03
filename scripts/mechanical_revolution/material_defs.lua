local MATERIALS =
{
    rope = { max = 20 },
    boards = { max = 20 },
    cutstone = { max = 20 },
    marble = { max = 20 },
    moonrocknugget = { max = 20 },
    thulecite = { max = 20 },

    nightmarefuel = { max = 10 },
    moonglass = { max = 10 },
    horrorfuel = { max = 10 },
    moonglass_charged = { max = 10 },
    purebrilliance = { max = 20 },
    dreadstone = { max = 20 },

    beeswax = { max = 20 },
    charcoal = { max = 40 },
    twigs = { max = 10 },
    trinket_6 = { max = 20 },
    gears = { max = 20 },

    goldnugget = { max = 20 },
    livinglog = { max = 20 },

    redgem = { max = 10 },
    bluegem = { max = 10 },
    yellowgem = { max = 10 },
    orangegem = { max = 5 },
    purplegem = { max = 5 },
    greengem = { max = 5 },
    opalpreciousgem = { max = 1 },
    transistor = { max = 10 },
}

local ORDER =
{
    "rope",
    "boards",
    "cutstone",
    "marble",
    "moonrocknugget",
    "thulecite",
    "nightmarefuel",
    "moonglass",
    "horrorfuel",
    "moonglass_charged",
    "purebrilliance",
    "dreadstone",
    "beeswax",
    "charcoal",
    "twigs",
    "trinket_6",
    "gears",
    "goldnugget",
    "livinglog",
    "redgem",
    "bluegem",
    "yellowgem",
    "orangegem",
    "purplegem",
    "greengem",
    "opalpreciousgem",
    "transistor",
}

local function Ratio(amount, prefab)
    local def = MATERIALS[prefab]
    return def ~= nil and math.min(amount or 0, def.max) / def.max or 0
end

-- Scrap wire amplifier: 1 at 0 scrap wires, 2 at full (linear 5% per wire).
local function GetScrapWireTimes(component)
    return 1 + Ratio(component:GetAmount("trinket_6"), "trinket_6")
end

local function GetShadowLevel(component)
    local level = 0
    if component:GetAmount("nightmarefuel") >= MATERIALS.nightmarefuel.max then
        level = level + 1
    end
    if component:GetAmount("horrorfuel") >= MATERIALS.horrorfuel.max then
        level = level + 2
    end
    if component:GetAmount("dreadstone") >= MATERIALS.dreadstone.max then
        level = level + 2
    end
    return math.min(level, 5)
end

local function GetLunarLevel(component)
    local level = 0
    if component:GetAmount("moonglass") >= MATERIALS.moonglass.max then
        level = level + 1
    end
    if component:GetAmount("moonglass_charged") >= MATERIALS.moonglass_charged.max then
        level = level + 2
    end
    if component:GetAmount("purebrilliance") >= MATERIALS.purebrilliance.max then
        level = level + 2
    end
    return math.min(level, 5)
end

local function GetStats(component)
    local stats =
    {
        waterproof = 0,
        physical_absorb = 0,
        flat_defense = 0,
        knockback_resist = 0,
        sanity_neg_aura_mult = 1,
        planar_damage = 0,
        gear_damage_mult_bonus = 0,
        circuit_count_mult_bonus = 0,
        shadow_level = GetShadowLevel(component),
        lunar_level = GetLunarLevel(component),
        alignment_bonus_tag = nil,
        alignment_resist_tag = nil,
        alignment_damage_mult = 1,
        alignment_resist_mult = 1,
        ancient_repair_ratio = Ratio(component:GetAmount("thulecite"), "thulecite"),
        electric_repair_ratio = Ratio(component:GetAmount("transistor"), "transistor"),
        shadow_lunar_repair_unlocked = component:GetAmount("opalpreciousgem") >= MATERIALS.opalpreciousgem.max,
    }

    stats.waterproof =
        0.15 * Ratio(component:GetAmount("rope"), "rope") +
        0.20 * Ratio(component:GetAmount("boards"), "boards") +
        0.60 * Ratio(component:GetAmount("beeswax"), "beeswax")

    stats.physical_absorb =
        0.05 * Ratio(component:GetAmount("boards"), "boards") +
        0.05 * Ratio(component:GetAmount("cutstone"), "cutstone") +
        0.10 * Ratio(component:GetAmount("marble"), "marble") +
        0.10 * Ratio(component:GetAmount("moonrocknugget"), "moonrocknugget") +
        0.10 * Ratio(component:GetAmount("thulecite"), "thulecite")

    stats.flat_defense =
        5 * Ratio(component:GetAmount("nightmarefuel"), "nightmarefuel") +
        5 * Ratio(component:GetAmount("moonglass"), "moonglass") +
        10 * Ratio(component:GetAmount("horrorfuel"), "horrorfuel") +
        10 * Ratio(component:GetAmount("moonglass_charged"), "moonglass_charged")

    stats.knockback_resist =
        0.10 * Ratio(component:GetAmount("cutstone"), "cutstone") +
        0.20 * Ratio(component:GetAmount("marble"), "marble")

    stats.sanity_neg_aura_mult = 1 - 0.10 * Ratio(component:GetAmount("moonrocknugget"), "moonrocknugget")
    stats.planar_damage =
        20 * Ratio(component:GetAmount("dreadstone"), "dreadstone") +
        20 * Ratio(component:GetAmount("purebrilliance"), "purebrilliance")
    stats.gear_damage_mult_bonus = 2.0 * Ratio(component:GetAmount("gears"), "gears")
    stats.circuit_count_mult_bonus = Ratio(component:GetAmount("trinket_6"), "trinket_6")

    local alignment_delta = stats.shadow_level - stats.lunar_level
    if alignment_delta ~= 0 then
        local alignment_ratio = math.min(math.abs(alignment_delta), 5) / 5
        stats.alignment_damage_mult = 1 + 0.20 * alignment_ratio
        stats.alignment_resist_mult = 1 - 0.20 * alignment_ratio
        if alignment_delta > 0 then
            stats.alignment_bonus_tag = "lunar_aligned"
            stats.alignment_resist_tag = "shadow_aligned"
        else
            stats.alignment_bonus_tag = "shadow_aligned"
            stats.alignment_resist_tag = "lunar_aligned"
        end
    end

    return stats
end

return
{
    MATERIALS = MATERIALS,
    ORDER = ORDER,
    GetStats = GetStats,
    GetScrapWireTimes = GetScrapWireTimes,
}
