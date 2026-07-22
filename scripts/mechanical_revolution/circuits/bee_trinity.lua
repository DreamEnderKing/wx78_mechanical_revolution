local ALPHA_BUFF_SKILLS =
{
    wx78_circuitry_alphabuffs_1 = true,
    wx78_circuitry_alphabuffs_2 = true,
}

local HEALTH_ARMOR_SOURCE = "maxhealthmoduleskill"
local HUNGER_SOURCE = "wx78_mechanical_revolution_bee_trinity"

local function IsSkillActivated(wx, skill)
    return wx.components ~= nil
        and wx.components.skilltreeupdater ~= nil
        and wx.components.skilltreeupdater:IsActivated(skill)
end

local function GetActiveBeeModules(wx)
    local modules = {}
    if wx.components == nil or wx.components.upgrademoduleowner == nil then
        return modules
    end

    for _, module in ipairs(wx.components.upgrademoduleowner:GetAllModules()) do
        if module.prefab == "wx78module_bee"
            and module.components ~= nil
            and module.components.upgrademodule ~= nil
            and module.components.upgrademodule.activated
        then
            table.insert(modules, module)
        end
    end

    return modules
end

local function GetEffectiveBeeCount(wx, actual_count)
    if wx.components == nil or wx.components.upgrademoduleowner == nil then
        return actual_count
    end

    return math.max(actual_count, wx.components.upgrademoduleowner:GetModuleTypeCount("bee") or 0)
end

local function SetHealthMaxBonus(wx, amount, isloading)
    if wx.components == nil or wx.components.health == nil then
        return
    end

    local current_percent = wx.components.health:GetPercent()
    wx.components.health.maxhealth = wx.components.health.maxhealth + amount

    if not isloading then
        wx.components.health:SetPercent(current_percent)
        wx:PushEvent("forcehealthpulse", { up = amount > 0, down = amount < 0 })
    end
end

local function SetHungerMaxBonus(wx, amount, isloading)
    if wx.components == nil or wx.components.hunger == nil then
        return
    end

    local current_percent = wx.components.hunger:GetPercent()
    wx.components.hunger:SetMax(wx.components.hunger.max + amount)

    if not isloading then
        wx.components.hunger:SetPercent(current_percent, false)
    end
end

local function SetSanityExtraBonus(wx, amount, isloading)
    if wx.components == nil or wx.components.sanity == nil then
        return
    end

    local current_percent = wx.components.sanity:GetPercent()
    wx.components.sanity.dapperness = wx.components.sanity.dapperness
        + (amount / TUNING.WX78_MAXSANITY_BOOST) * TUNING.WX78_MAXSANITY_DAPPERNESS
    wx.components.sanity:SetMax(wx.components.sanity.max + amount)

    if not isloading then
        wx.components.sanity:SetPercent(current_percent, false)
    end
end

local function UpdateHealthArmor(wx, active_modules, effective_count)
    local actual_count = #active_modules
    local mult_per_module = actual_count > 0 and (TUNING.SKILLS.WX78.MAXHEALTH2_ARMOR_MULT * effective_count / actual_count) or nil

    for _, module in ipairs(active_modules) do
        module._skill_health_armor_mult = mult_per_module
    end

    if wx.components == nil or wx.components.combat == nil then
        return
    end

    local armor = 0
    if IsSkillActivated(wx, "wx78_circuitry_alphabuffs_2")
        and wx.components.upgrademoduleowner ~= nil
    then
        local base_armor = TUNING.SKILLS.WX78.MAXHEALTH_ARMOR_ALPHABUFF_2
        for _, module in ipairs(wx.components.upgrademoduleowner:GetAllModules()) do
            if module._skill_health_armor_mult ~= nil
                and module.components ~= nil
                and module.components.upgrademodule ~= nil
                and module.components.upgrademodule.activated
            then
                armor = armor + base_armor * module._skill_health_armor_mult
            end
        end
    end

    wx.components.combat.externaldamagetakenmultipliers:SetModifier(wx, 1 - armor, HEALTH_ARMOR_SOURCE)
end

local function UpdateHungerBurnRate(wx, effective_count)
    if wx.components == nil or wx.components.hunger == nil then
        return
    end

    local burnrate =
        IsSkillActivated(wx, "wx78_circuitry_alphabuffs_2") and TUNING.SKILLS.WX78.MAXHUNGER_SLOWPERCENT_ALPHABUFF_2 or
        IsSkillActivated(wx, "wx78_circuitry_alphabuffs_1") and TUNING.SKILLS.WX78.MAXHUNGER_SLOWPERCENT_ALPHABUFF or
        TUNING.WX78_MAXHUNGER_SLOWPERCENT

    if effective_count > 0 then
        wx.components.hunger.burnratemodifiers:SetModifier(wx, burnrate ^ effective_count, HUNGER_SOURCE)
    else
        wx.components.hunger.burnratemodifiers:RemoveModifier(wx, HUNGER_SOURCE)
    end
end

local function CleanupVanillaBeeState(wx)
    wx._bee_modcount = 0

    if wx._bee_regentask ~= nil then
        wx._bee_regentask:Cancel()
        wx._bee_regentask = nil
    end

    if wx.components ~= nil and wx.components.wx78_shield ~= nil then
        wx.components.wx78_shield:SetCurrent(0)
        wx.components.wx78_shield:RemoveChargeSource(wx, "BEE_CIRCUIT")
    end
end

local function RefreshBeeTrinity(wx, isloading)
    if wx == nil or wx.components == nil or not TheWorld.ismastersim then
        return
    end

    local active_modules = GetActiveBeeModules(wx)
    local actual_count = #active_modules
    local effective_count = GetEffectiveBeeCount(wx, actual_count)

    local old_health_bonus = wx._wx78_revolution_bee_health_bonus or 0
    local new_health_bonus = effective_count * TUNING.WX78_MAXHEALTH_BOOST * TUNING.WX78_MAXHEALTH2_MULT
    if new_health_bonus ~= old_health_bonus then
        SetHealthMaxBonus(wx, new_health_bonus - old_health_bonus, isloading)
        wx._wx78_revolution_bee_health_bonus = new_health_bonus
    end

    local old_hunger_bonus = wx._wx78_revolution_bee_hunger_bonus or 0
    local new_hunger_bonus = effective_count * TUNING.WX78_MAXHUNGER_BOOST
    if new_hunger_bonus ~= old_hunger_bonus then
        SetHungerMaxBonus(wx, new_hunger_bonus - old_hunger_bonus, isloading)
        wx._wx78_revolution_bee_hunger_bonus = new_hunger_bonus
    end

    local old_sanity_extra = wx._wx78_revolution_bee_sanity_extra or 0
    local new_sanity_extra = math.max(0, effective_count - actual_count) * TUNING.WX78_MAXSANITY_BOOST
    if new_sanity_extra ~= old_sanity_extra then
        SetSanityExtraBonus(wx, new_sanity_extra - old_sanity_extra, isloading)
        wx._wx78_revolution_bee_sanity_extra = new_sanity_extra
    end

    if actual_count > 0 then
        wx._bee_modcount = effective_count
    else
        CleanupVanillaBeeState(wx)
    end

    wx._wx78_revolution_bee_effective_count = effective_count
    UpdateHealthArmor(wx, active_modules, effective_count)
    UpdateHungerBurnRate(wx, effective_count)
end

local function AttachWX78(inst)
    if not TheWorld.ismastersim then
        return
    end

    inst:ListenForEvent("wx78_revolution_materials_changed", function(wx)
        RefreshBeeTrinity(wx)
    end)

    inst:ListenForEvent("onactivateskill_server", function(wx, data)
        if data ~= nil and ALPHA_BUFF_SKILLS[data.skill] then
            RefreshBeeTrinity(wx)
        end
    end)

    inst:ListenForEvent("ondeactivateskill_server", function(wx, data)
        if data ~= nil and (ALPHA_BUFF_SKILLS[data.skill] or data.force) then
            RefreshBeeTrinity(wx)
        end
    end)
end

local function PatchBeeModule(inst)
    if not TheWorld.ismastersim or inst.components == nil or inst.components.upgrademodule == nil then
        return
    end

    local upgrademodule = inst.components.upgrademodule
    local old_activate = upgrademodule.onactivatedfn
    local old_deactivate = upgrademodule.ondeactivatedfn

    upgrademodule.onactivatedfn = function(module, wx, isloading, ...)
        if old_activate ~= nil then
            old_activate(module, wx, isloading, ...)
        end
        RefreshBeeTrinity(wx, isloading)
    end

    upgrademodule.ondeactivatedfn = function(module, wx, ...)
        if old_deactivate ~= nil then
            old_deactivate(module, wx, ...)
        end
        module._skill_health_armor_mult = nil
        RefreshBeeTrinity(wx)
    end
end

local function PatchBeeRecipe(recipe)
    recipe.ingredients = {
        Ingredient("wx78module_maxhealth2", 1),
        Ingredient("wx78module_maxsanity", 1),
        Ingredient("wx78module_maxhunger", 1),
        Ingredient("royal_jelly", 1),
    }
end

AddPrefabPostInit("wx78", AttachWX78)
AddPrefabPostInit("wx78module_bee", PatchBeeModule)
AddRecipePostInit("wx78module_bee", PatchBeeRecipe)
