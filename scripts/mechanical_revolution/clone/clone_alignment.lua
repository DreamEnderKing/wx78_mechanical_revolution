--[[
    Clone (possessed body) alignment behavior.

    The clone is a "moon possession", so its shadow/lunar behavior is separate
    from the leader's alignment passives (those only apply to the body).

    Lunar tendency: the clone's base damage multiplier is raised from the
    vanilla 0.5 toward 1.0 (0.5 + 0.1 * lunar_level). It stacks with the
    mirrored gear multiplier, so at full lunar level the clone deals
    1.0 * 3.0 = 3.0x like the leader -- the moon power fully unleashed.

    Shadow tendency / neutral: vanilla behavior (0.5 base) is kept.

    Planar damage from materials is deliberately NOT mirrored to the clone:
    planar damage is soul affinity, and the possessed body has no soul.
]]

local function GetBaseMultiplier(stats, leader)
    local polarity = leader ~= nil
        and leader.components ~= nil
        and leader.components.wx78_revolution_polarity or nil
    if polarity == nil or polarity:GetEffectivePolarity() ~= "lunar" then
        return 0.5
    end

    local lunar_level = stats ~= nil and stats.lunar_level or 0
    return math.min(0.5 + 0.1 * lunar_level, 1.0)
end

local function ApplyToClone(inst, stats, leader)
    if inst == nil or inst.components == nil or inst.components.combat == nil then
        return
    end

    local base = GetBaseMultiplier(stats, leader)

    -- Replicates the vanilla customdamagemultfn shape (including the shadow
    -- item weapon case) with our base multiplier.
    inst.components.combat.customdamagemultfn = function(_, target, weapon, multiplier, mount)
        if mount == nil and weapon ~= nil and weapon:HasTag("shadow_item") then
            return base * 0.5
        end
        return base
    end

    -- customspdamagemultfn (planar damage multiplier) stays vanilla.
end

return
{
    ApplyToClone = ApplyToClone,
}
