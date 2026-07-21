local TechStationScanner = {}

local SCANNABLE_PROTOTYPER_TAG = "wmb_scannable_prototyper"
local TECH_STATION_SCAN_MODULE = "techstation"
local REGISTERED_TECH_STATION_SCANS = {}
local TECH_STATION_SCAN_DATA_BY_PREFAB = {}
local wx78_moduledefs = require("wx78_moduledefs")
local AddCreatureScanDataDefinition = wx78_moduledefs.AddCreatureScanDataDefinition
local GetCreatureScanDataDefinition = wx78_moduledefs.GetCreatureScanDataDefinition

local TECH_STATION_SCAN_CANT_TAGS = { "DECOR", "FX", "INLIMBO", "NOCLICK" }
local RING_FX_SCANNING = 1
local MAX_FLASH_TIME = 2
local TOP_LIGHT_FLASH_TIMERNAME = "toplightflash_tick"

local function IsRecipePermanentlyKnown(builder, recname)
    if builder == nil or builder.recipes == nil or recname == nil then
        return false
    end

    for _, known_recname in ipairs(builder.recipes) do
        if known_recname == recname then
            return true
        end
    end

    return false
end

local function CopyTechTreesForScannerSave(trees)
    if type(trees) ~= "table" then
        return nil
    end

    local copy = {}
    local has_positive_tech = false
    for tech_name, level in pairs(trees) do
        if type(level) == "number" then
            copy[tostring(tech_name)] = level
            if level > 0 then
                has_positive_tech = true
            end
        end
    end

    return has_positive_tech and copy or nil
end

local function RecipeMatchesTechStationTrees(recipe, trees)
    if recipe == nil or recipe.level == nil or type(trees) ~= "table" then
        return false
    end

    local has_required_tech = false
    for tech_name, required_level in pairs(recipe.level) do
        if type(required_level) == "number" and required_level > 0 then
            local station_level = trees[tostring(tech_name)]
            if station_level == nil or required_level > station_level then
                return false
            end
            has_required_tech = true
        end
    end

    return has_required_tech
end

local function CanUnlockRecipeFromTechStation(owner, recname, recipe, trees)
    if owner == nil or owner.components == nil or recname == nil or recipe == nil then
        return false
    end

    if recipe.nounlock or recipe.unlocks_from_skin ~= nil then
        return false
    end

    local builder = owner.components.builder
    return builder ~= nil
        and not IsRecipePermanentlyKnown(builder, recname)
        and builder:CanLearn(recname)
        and RecipeMatchesTechStationTrees(recipe, trees)
end

local function FindFirstUnlockableTechStationRecipe(owner, trees)
    if AllRecipes == nil then
        return nil
    end

    for recname, recipe in pairs(AllRecipes) do
        if CanUnlockRecipeFromTechStation(owner, recname, recipe, trees) then
            return recname
        end
    end

    return nil
end

local function HasUnlockableTechStationRecipe(owner, trees)
    return FindFirstUnlockableTechStationRecipe(owner, trees) ~= nil
end

local function CanOwnerUseScannableTechStation(owner, restrictedtag)
    return owner ~= nil and (restrictedtag == nil or owner:HasTag(restrictedtag))
end

local function IsValidScannablePrototyper(inst)
    return inst ~= nil
        and inst:IsValid()
        and inst.prefab ~= nil
        and inst.components ~= nil
        and inst.components.prototyper ~= nil
        and CopyTechTreesForScannerSave(inst.components.prototyper.trees) ~= nil
        and not (
            inst:HasTag("DECOR")
            or inst:HasTag("FX")
            or inst:HasTag("INLIMBO")
            or inst:HasTag("NOCLICK")
        )
end

local function GetTechStationScanRecipeToken(prefab)
    return "wmb_scan_tech_station_" .. tostring(prefab)
end

local function GetFirstLearnableTechStationScanToken(owner, prefab)
    if owner == nil or prefab == nil then
        return nil
    end

    local scan_data = TECH_STATION_SCAN_DATA_BY_PREFAB[prefab]
    if scan_data == nil or scan_data.trees == nil then
        return nil
    end
    if not CanOwnerUseScannableTechStation(owner, scan_data.restrictedtag) then
        return nil
    end

    return HasUnlockableTechStationRecipe(owner, scan_data.trees)
        and GetTechStationScanRecipeToken(prefab)
        or nil
end

local function RegisterScannableTechStation(inst)
    if TheWorld == nil or not TheWorld.ismastersim or not IsValidScannablePrototyper(inst) then
        return
    end

    local prefab = inst.prefab
    local trees = CopyTechTreesForScannerSave(inst.components.prototyper.trees)
    if prefab == nil or trees == nil then
        return
    end

    TECH_STATION_SCAN_DATA_BY_PREFAB[prefab] = {
        trees = trees,
        restrictedtag = inst.components.prototyper.restrictedtag,
    }

    if not REGISTERED_TECH_STATION_SCANS[prefab] then
        if GetCreatureScanDataDefinition(prefab) ~= nil then
            return
        end

        REGISTERED_TECH_STATION_SCANS[prefab] = true
        AddCreatureScanDataDefinition(prefab, TECH_STATION_SCAN_MODULE, 0, function(owner)
            return GetFirstLearnableTechStationScanToken(owner, prefab)
        end)
    end

    inst:AddTag(SCANNABLE_PROTOTYPER_TAG)
end

local function ClearScannableTechStationTags(inst)
    if inst == nil then
        return
    end

    inst:RemoveTag(SCANNABLE_PROTOTYPER_TAG)
end

function TechStationScanner.RegisterHooks(add_prefab_post_init_any, add_component_post_init)
    if add_prefab_post_init_any ~= nil then
        add_prefab_post_init_any(function(inst)
            RegisterScannableTechStation(inst)
        end)
    end

    if add_component_post_init == nil then
        return
    end

    add_component_post_init("prototyper", function(self)
        if TheWorld == nil or not TheWorld.ismastersim then
            return
        end

        if self.inst ~= nil and self.inst.DoTaskInTime ~= nil then
            self.inst:DoTaskInTime(0, RegisterScannableTechStation)
        end

        local _OnRemoveFromEntity = self.OnRemoveFromEntity
        self.OnRemoveFromEntity = function(self, ...)
            ClearScannableTechStationTags(self.inst)
            if _OnRemoveFromEntity ~= nil then
                return _OnRemoveFromEntity(self, ...)
            end
        end
    end)
end

function TechStationScanner.IsScannableTarget(target)
    return target ~= nil and target:HasTag(SCANNABLE_PROTOTYPER_TAG)
end

local function GetScannerOwner(scanner)
    local owner = scanner ~= nil
        and scanner.components ~= nil
        and scanner.components.follower ~= nil
        and scanner.components.follower:GetLeader()
        or nil
    if owner == nil and scanner ~= nil and scanner.OwnerFn ~= nil then
        owner = scanner:OwnerFn()
    end
    return owner
end

local function GetCreatureRecipeScan(owner, scandata)
    if scandata == nil then
        return nil
    end

    if scandata.recipename ~= nil then
        return FunctionOrValue(scandata.recipename, owner)
    end

    return scandata.module ~= nil and "wx78module_" .. scandata.module or nil
end

local function IsTrackedTechStationInScanRange(scanner)
    local target = scanner ~= nil
        and scanner.components ~= nil
        and scanner.components.entitytracker ~= nil
        and scanner.components.entitytracker:GetEntity("scantarget")
        or nil
    if target == nil then
        return false
    end

    local pos = target:GetPosition()
    local scandist = scanner:GetScannerScanDistance()
    return scanner:GetDistanceSqToPoint(pos) < scandist * scandist
end

local function CleanupTechStationScan(scanner, target)
    if scanner == nil then
        return
    end

    if scanner._wmb_tech_station_scan_update ~= nil
        and scanner.components ~= nil
        and scanner.components.updatelooper ~= nil
    then
        scanner.components.updatelooper:RemoveOnUpdateFn(scanner._wmb_tech_station_scan_update)
    end
    scanner._wmb_tech_station_scan_update = nil

    target = target
        or (
            scanner.components ~= nil
            and scanner.components.entitytracker ~= nil
            and scanner.components.entitytracker:GetEntity("scantarget")
        )
        or nil
    if target ~= nil and scanner._wmb_tech_station_scan_onremove ~= nil then
        scanner:RemoveEventCallback("onremove", scanner._wmb_tech_station_scan_onremove, target)
    end
    scanner._wmb_tech_station_scan_onremove = nil
end

local function OnTechStationScanUpdate(scanner, dt)
    if scanner._donescanning or scanner._scantime == nil then
        return
    end

    local target = scanner.components.entitytracker ~= nil
        and scanner.components.entitytracker:GetEntity("scantarget")
        or nil
    if target == nil then
        return
    end

    local owner = GetScannerOwner(scanner)
    local ent_scandata = GetCreatureScanDataDefinition(target)
    local recipename = ent_scandata ~= nil and GetCreatureRecipeScan(owner, ent_scandata) or nil
    if owner == nil
        or owner.components == nil
        or owner.components.builder == nil
        or owner.components.dataanalyzer == nil
        or not target:IsValid()
        or target:HasAnyTag("INLIMBO", "NOCLICK")
        or (
            owner.components.dataanalyzer:GetData(target) <= 0
            and (
                ent_scandata == nil
                or recipename == nil
                or owner.components.builder:KnowsRecipe(recipename)
            )
        )
    then
        CleanupTechStationScan(scanner, target)
        scanner:StopScanFX()
        scanner:OnScanFailed()
        return
    end

    if IsTrackedTechStationInScanRange(scanner) then
        scanner._scantime = scanner._scantime + dt
        scanner:StartScanFX(target)

        local target_time = target:HasTag("epic")
            and TUNING.WX78_SCANNER_MODULETARGETSCANTIME_EPIC
            or TUNING.WX78_SCANNER_MODULETARGETSCANTIME
        if scanner._scantime > target_time then
            CleanupTechStationScan(scanner, target)
            scanner:OnSuccessfulScan()
            scanner:StopScanFX()
        end
    else
        scanner:StopScanFX()
    end
end

local function StartTechStationScan(scanner, target)
    if scanner == nil
        or target == nil
        or scanner.components == nil
        or scanner.components.entitytracker == nil
        or scanner.components.updatelooper == nil
        or scanner.components.timer == nil
    then
        return false
    end

    CleanupTechStationScan(scanner)

    if scanner.SoundEmitter ~= nil then
        scanner.SoundEmitter:PlaySound(scanner.skin_sound and scanner.skin_sound.locked_on or "WX_rework/scanner/locked_on")
    end
    if scanner.AnimState ~= nil then
        scanner.AnimState:Hide("bottom_light")
    end
    if scanner._showringfx ~= nil and scanner._showringfx.set ~= nil then
        scanner._showringfx:set(RING_FX_SCANNING)
    end

    scanner.components.entitytracker:TrackEntity("scantarget", target)
    scanner._wmb_tech_station_scan_onremove = function()
        CleanupTechStationScan(scanner, target)
        scanner:OnScanFailed()
    end
    scanner:ListenForEvent("onremove", scanner._wmb_tech_station_scan_onremove, target)

    scanner._scantime = 0
    scanner.components.timer:StartTimer(TOP_LIGHT_FLASH_TIMERNAME, MAX_FLASH_TIME)
    scanner.components.updatelooper:AddOnUpdateFn(scanner.IsInRangeOfPlayer)

    scanner._wmb_tech_station_scan_update = OnTechStationScanUpdate
    scanner.components.updatelooper:AddOnUpdateFn(scanner._wmb_tech_station_scan_update)
    return true
end

function TechStationScanner.CleanupScan(scanner)
    CleanupTechStationScan(scanner)
end

function TechStationScanner.TryFindTarget(scanner)
    if scanner == nil
        or scanner._donescanning
        or scanner.components == nil
        or scanner.components.entitytracker == nil
    then
        return nil
    end

    if scanner.components.entitytracker:GetEntity("scantarget") ~= nil then
        return nil
    end

    local owner = GetScannerOwner(scanner)
    if owner == nil or owner.components == nil or owner.components.builder == nil then
        return nil
    end

    if scanner.IsInRangeOfPlayer ~= nil and not scanner:IsInRangeOfPlayer() then
        return nil
    end

    local x, y, z = scanner.Transform:GetWorldPosition()
    local potential_scans = TheSim:FindEntities(
        x,
        y,
        z,
        TUNING.WX78_SCANNER_RANGE,
        { SCANNABLE_PROTOTYPER_TAG },
        TECH_STATION_SCAN_CANT_TAGS
    )

    for _, target in ipairs(potential_scans) do
        local prototyper = target.components ~= nil and target.components.prototyper or nil
        local trees = IsValidScannablePrototyper(target)
            and prototyper ~= nil
            and CopyTechTreesForScannerSave(prototyper.trees)
            or nil
        local restrictedtag = prototyper ~= nil and prototyper.restrictedtag or nil
        if trees ~= nil
            and GetCreatureScanDataDefinition(target) ~= nil
            and CanOwnerUseScannableTechStation(owner, restrictedtag)
            and HasUnlockableTechStationRecipe(owner, trees)
            and StartTechStationScan(scanner, target)
        then
            break
        end
    end

    return nil
end

function TechStationScanner.TryCapturePendingScan(scanner, target, owner)
    if scanner == nil or not TechStationScanner.IsScannableTarget(target) then
        if scanner ~= nil then
            scanner._wmb_pending_tech_station_scan = nil
        end
        return true
    end

    local prototyper = target.components ~= nil and target.components.prototyper or nil
    local trees = IsValidScannablePrototyper(target)
        and CopyTechTreesForScannerSave(prototyper.trees)
        or nil
    local restrictedtag = prototyper ~= nil and prototyper.restrictedtag or nil
    if trees == nil
        or not CanOwnerUseScannableTechStation(owner, restrictedtag)
        or not HasUnlockableTechStationRecipe(owner, trees)
    then
        scanner._wmb_pending_tech_station_scan = nil
        return false
    end

    scanner._wmb_pending_tech_station_scan = {
        prefab = target.prefab,
        trees = trees,
        restrictedtag = restrictedtag,
    }
    return true
end

function TechStationScanner.UnlockPendingRecipes(scanner, owner)
    if scanner == nil or owner == nil or owner.components == nil then
        return false
    end

    local scan_data = scanner._wmb_pending_tech_station_scan
    if scan_data == nil or scan_data.trees == nil then
        return false
    end
    if not CanOwnerUseScannableTechStation(owner, scan_data.restrictedtag) then
        return false
    end

    local builder = owner.components.builder
    if builder == nil or AllRecipes == nil then
        return false
    end

    local unlocked = false
    for recname, recipe in pairs(AllRecipes) do
        if CanUnlockRecipeFromTechStation(owner, recname, recipe, scan_data.trees) then
            builder:UnlockRecipe(recname, true)
            unlocked = true
        end
    end

    return unlocked
end

function TechStationScanner.ClearPending(scanner)
    if scanner ~= nil then
        scanner._wmb_pending_tech_station_scan = nil
    end
end

function TechStationScanner.OnSave(scanner, data)
    if scanner == nil or data == nil then
        return
    end

    local scan_data = scanner._wmb_pending_tech_station_scan
    if scan_data ~= nil and scan_data.trees ~= nil then
        data.wmb_pending_tech_station_scan = {
            prefab = scan_data.prefab,
            trees = CopyTechTreesForScannerSave(scan_data.trees) or scan_data.trees,
            restrictedtag = scan_data.restrictedtag,
        }
    end
end

function TechStationScanner.OnLoad(scanner, data)
    if scanner == nil then
        return
    end

    local scan_data = data ~= nil and data.wmb_pending_tech_station_scan or nil
    if scan_data ~= nil and type(scan_data.trees) == "table" then
        scanner._wmb_pending_tech_station_scan = {
            prefab = scan_data.prefab,
            trees = CopyTechTreesForScannerSave(scan_data.trees) or scan_data.trees,
            restrictedtag = scan_data.restrictedtag,
        }
    else
        scanner._wmb_pending_tech_station_scan = nil
    end
end

return TechStationScanner
