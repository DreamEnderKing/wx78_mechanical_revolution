local ENABLE_PASSIVES = GetModConfigData("material_passives") ~= false
local CHARCOAL_MAX = 40
local CHARCOAL_COOK_TIME_DELTA_PER_LEVEL = 0.02

local function GetCharcoalCookTimeMultiplier(doer)
    if not ENABLE_PASSIVES
        or doer == nil
        or doer.prefab ~= "wx78"
        or doer.components == nil
        or doer.components.wx78_revolution_materials == nil
    then
        return nil
    end

    local charcoal = math.clamp(doer.components.wx78_revolution_materials:GetAmount("charcoal") or 0, 0, CHARCOAL_MAX)
    return charcoal > 0 and math.max(1 - CHARCOAL_COOK_TIME_DELTA_PER_LEVEL * charcoal, 0) or nil
end

local function StartCookingWithCharcoalMultiplier(start_cooking_fn, self, doer, ...)
    local charcoal_mult = GetCharcoalCookTimeMultiplier(doer)
    if charcoal_mult == nil then
        return start_cooking_fn(self, doer, ...)
    end

    local base_cooktimemult = self.cooktimemult or 1
    self.cooktimemult = base_cooktimemult * charcoal_mult
    local result = start_cooking_fn(self, doer, ...)
    self.cooktimemult = base_cooktimemult
    return result
end

AddComponentPostInit("stewer", function(self)
    if self._wx78_revolution_stewer_wrapped then
        return
    end
    self._wx78_revolution_stewer_wrapped = true

    local old_start_cooking = self.StartCooking
    function self:StartCooking(doer, ...)
        return StartCookingWithCharcoalMultiplier(old_start_cooking, self, doer, ...)
    end
end)
