local SKILLTREE_DATA = require("prefabs/skilltree_defs")
local SKILLTREE_DEFS = SKILLTREE_DATA.SKILLTREE_DEFS
local SkillTreeFns = SKILLTREE_DATA.FN

local WX78_MAX_SKILL_POINTS = 25

local function GetWX78PointsForSkillXP(self, skillxp, old_get_points)
    local vanilla_max = #TUNING.SKILL_THRESHOLDS
    if vanilla_max <= 0 then
        return 0
    end

    local vanilla_points = old_get_points(self, skillxp)
    return math.min(WX78_MAX_SKILL_POINTS, math.floor(vanilla_points * WX78_MAX_SKILL_POINTS / vanilla_max))
end

local function CountAllocatedSkills(skills)
    local total = 0
    if skills ~= nil then
        for _ in pairs(skills) do
            total = total + 1
        end
    end
    return total
end

local function PatchWX78AllegianceLocks()
    local skills = SKILLTREE_DEFS.wx78
    if skills == nil then
        return
    end

    if skills.wx78_allegiance_lunar_lock_1 ~= nil then
        skills.wx78_allegiance_lunar_lock_1.lock_open = function(prefabname, activatedskills, readonly)
            if SkillTreeFns.CountTags(prefabname, "wx78_maxbody", activatedskills) == 0 then
                return false
            end

            if readonly then
                return "question"
            end

            return TheGenericKV:GetKV("celestialchampion_killed") == "1"
        end
    end

    if skills.wx78_shadow_allegiance_lock_1 ~= nil then
        skills.wx78_shadow_allegiance_lock_1.lock_open = function(prefabname, activatedskills, readonly)
            if SkillTreeFns.CountTags(prefabname, "wx78_maxbody", activatedskills) == 0 then
                return false
            end

            if readonly then
                return "question"
            end

            return TheGenericKV:GetKV("fuelweaver_killed") == "1"
        end
    end
end

PatchWX78AllegianceLocks()

AddClassPostConstruct("skilltreedata", function(self)
    local old_get_available_skill_points = self.GetAvailableSkillPoints
    local old_validate_character_data = self.ValidateCharacterData
    local old_get_points_for_skill_xp = self.GetPointsForSkillXP

    function self:GetAvailableSkillPoints(characterprefab)
        if characterprefab ~= "wx78" then
            return old_get_available_skill_points(self, characterprefab)
        end

        return GetWX78PointsForSkillXP(self, self:GetSkillXP(characterprefab), old_get_points_for_skill_xp)
            - CountAllocatedSkills(self.activatedskills[characterprefab])
    end

    function self:ValidateCharacterData(characterprefab, activatedskills, skillxp)
        if characterprefab ~= "wx78" then
            return old_validate_character_data(self, characterprefab, activatedskills, skillxp)
        end

        local current_get_points_for_skill_xp = self.GetPointsForSkillXP
        self.GetPointsForSkillXP = function(inst, xp)
            return GetWX78PointsForSkillXP(inst, xp, old_get_points_for_skill_xp)
        end

        local success, message = old_validate_character_data(self, characterprefab, activatedskills, skillxp)
        self.GetPointsForSkillXP = current_get_points_for_skill_xp
        return success, message
    end
end)
