local SKILLTREE_DATA = require("prefabs/skilltree_defs")
local SKILLTREE_DEFS = SKILLTREE_DATA.SKILLTREE_DEFS
local SkillTreeFns = SKILLTREE_DATA.FN

local WX78_MAX_SKILL_POINTS = 25

-- Dual-allegiance socket coexistence.
-- Vanilla gives every wx78-family entity one socket and picks SHADOW or
-- GESTALTTRAPPER with an if/elseif, so activating both allegiances makes the
-- gestalt trapper (moon possession) socket disappear. We give the family two
-- sockets: position 1 keeps the vanilla priority layout, position 2 hosts the
-- other allegiance's socketable while both allegiances are active.

local WX78Common = require("prefabs/wx78_common")

local WX78_SOCKET_PREFABS =
{
    wx78 = true,
    wx78_backupbody = true,
    wx78_possessedbody = true,
}

local SOCKET_SHADOW_POSITION = 2

local function HasAllegiance(owner, skill)
    return owner ~= nil
        and owner.components ~= nil
        and owner.components.skilltreeupdater ~= nil
        and owner.components.skilltreeupdater:IsActivated(skill)
end

local function SyncPlayerSockets(inst)
    if inst == nil or inst.components == nil or inst.components.socketholder == nil then
        return
    end
    if inst.components.socketholder.maxsockets ~= nil
        and inst.components.socketholder.maxsockets < SOCKET_SHADOW_POSITION then
        return
    end

    local has_shadow = HasAllegiance(inst, "wx78_allegiance_shadow")
    local has_lunar = HasAllegiance(inst, "wx78_allegiance_lunar")

    -- Position 1 mirrors the vanilla shadow heart socket.
    inst.components.socketholder:SetSocketPositionName(1, has_shadow and SOCKETNAMES.SHADOW or 0)
    -- Position 2 exists so shadow socketables can move between the player and
    -- backup bodies while both allegiances are active.
    inst.components.socketholder:SetSocketPositionName(
        SOCKET_SHADOW_POSITION,
        (has_shadow and has_lunar) and SOCKETNAMES.SHADOW or 0)
end

local function SyncBodySockets(body, owner)
    if body == nil or body.components == nil or body.components.socketholder == nil then
        return
    end
    if body.components.socketholder.maxsockets ~= nil
        and body.components.socketholder.maxsockets < SOCKET_SHADOW_POSITION then
        return
    end

    local has_shadow = HasAllegiance(owner, "wx78_allegiance_shadow")
    local has_lunar = HasAllegiance(owner, "wx78_allegiance_lunar")

    if has_shadow and not has_lunar then
        -- Vanilla single-allegiance layout: shadow socket at position 1.
        body.components.socketholder:SetSocketPositionName(1, SOCKETNAMES.SHADOW)
        body.components.socketholder:SetSocketPositionName(SOCKET_SHADOW_POSITION, 0)
    elseif has_lunar then
        body.components.socketholder:SetSocketPositionName(1, SOCKETNAMES.GESTALTTRAPPER)
        body.components.socketholder:SetSocketPositionName(
            SOCKET_SHADOW_POSITION,
            has_shadow and SOCKETNAMES.SHADOW or 0)
    else
        body.components.socketholder:SetSocketPositionName(1, 0)
        body.components.socketholder:SetSocketPositionName(SOCKET_SHADOW_POSITION, 0)
    end
end

local function ForEachLinkedBody(owner, fn)
    if owner ~= nil
        and TheWorld ~= nil
        and TheWorld.components ~= nil
        and TheWorld.components.linkeditemmanager ~= nil
    then
        for prefab in pairs(WX78_SOCKET_PREFABS) do
            if prefab ~= "wx78" then
                TheWorld.components.linkeditemmanager:ForEachLinkedItemForPlayerOfPrefab(
                    owner, prefab, function(item) fn(item, owner) end)
            end
        end
    end
end

local function SyncAllSockets(inst)
    SyncPlayerSockets(inst)
    ForEachLinkedBody(inst, SyncBodySockets)
end

-- Neutralize vanilla's single-socket writes while the allegiance handlers run,
-- then apply our dual-socket layout. This also prevents socketed items from
-- being popped out when a position name would briefly change.
local function RunWithoutVanillaSocketWrites(fn)
    local old_activate = WX78Common.ActivateSocketsIn
    local old_deactivate = WX78Common.DeactivateSocketsIn
    WX78Common.ActivateSocketsIn = function() end
    WX78Common.DeactivateSocketsIn = function() end

    fn()

    WX78Common.ActivateSocketsIn = old_activate
    WX78Common.DeactivateSocketsIn = old_deactivate
end

local function WrapAllegianceSocketHandlers()
    local skills = SKILLTREE_DEFS.wx78
    if skills == nil then
        return
    end

    local function WrapSkill(skillname)
        local skill = skills[skillname]
        if skill == nil then
            return
        end

        local old_onactivate = skill.onactivate
        local old_ondeactivate = skill.ondeactivate

        skill.onactivate = function(inst)
            RunWithoutVanillaSocketWrites(function()
                if old_onactivate ~= nil then
                    old_onactivate(inst)
                end
            end)
            SyncAllSockets(inst)
        end

        skill.ondeactivate = function(inst)
            RunWithoutVanillaSocketWrites(function()
                if old_ondeactivate ~= nil then
                    old_ondeactivate(inst)
                end
            end)
            SyncAllSockets(inst)
        end
    end

    WrapSkill("wx78_allegiance_shadow")
    WrapSkill("wx78_allegiance_lunar")
end

-- Give the wx78 family two socket positions instead of one. The vanilla
-- helper is called during prefab construction on both client and server, so
-- this wrapper keeps the netvar layout consistent.
--
-- NOTE: mods run in a sandbox environment, so the wrapper must be installed on
-- the real global table (GLOBAL.*), otherwise vanilla Initialize_Common still
-- calls the original function and the second socket never exists.
-- MakeInstSocketHolder_Client is only ever called by wx78_common's
-- Initialize_Common (with socketnames == 1), so intercepting it is safe.
local ORIGINAL_MAKE_INST_SOCKET_HOLDER = GLOBAL.MakeInstSocketHolder_Client
GLOBAL.MakeInstSocketHolder_Client = function(inst, socketnames)
    if socketnames == 1 and inst ~= nil then
        local socketholder = inst.components.socketholder or inst:AddComponent("socketholder")
        socketholder:SetMaxSockets(2)
        return
    end

    if ORIGINAL_MAKE_INST_SOCKET_HOLDER ~= nil then
        return ORIGINAL_MAKE_INST_SOCKET_HOLDER(inst, socketnames)
    end
end

-- Backup bodies refresh socket state on attach and skill-tree initialization.
AddPrefabPostInit("wx78_backupbody", function(inst)
    if not TheWorld.ismastersim then
        return
    end

    local old_check_sockets = inst.CheckSocketStatesFrom
    inst.CheckSocketStatesFrom = function(self, owner)
        RunWithoutVanillaSocketWrites(function()
            if old_check_sockets ~= nil then
                old_check_sockets(self, owner)
            end
        end)
        SyncBodySockets(self, owner)
    end
end)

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
WrapAllegianceSocketHandlers()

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
