-- wx78_scannermodification.lua
-- 主要职责：
-- 1) 让 wx78_scanner / wx78_scanner_item 通过 container_proxy 打开专属容器。
-- 2) 注册稳定的左键动作，并在服务端做 RPC 兜底，减少“动作不可用”。
-- 3) 处理扫描仪与其容器在存档、读档、迁移（上下洞）时的数据保留。

local WMBKeybinds = require("wmb_keybinds")

local function OnScannerContainerOpen(inst)
    if inst.SoundEmitter ~= nil then
        inst.SoundEmitter:PlaySound("dontstarve/common/nightmareAddFuel")
    end
end

local function OnScannerContainerClose(inst)
    if inst.SoundEmitter ~= nil then
        inst.SoundEmitter:PlaySound("dontstarve/common/nightmareAddFuel")
    end
end

local function ScannerOpenDebug(...)
end

local RefreshScannerContainerProxy
local SCANNER_OPEN_ACTION = "WMB_SCANNER_OPEN_L"
local MOD_RPC_NAMESPACE = "wx78_mechanical_revolution"
local MOD_RPC_TOGGLE_SCANNER_CONTAINER = "TOGGLE_SCANNER_CONTAINER"
local TechStationScanner = require("prefabs/wx78_scanner_techstation")

TechStationScanner.RegisterHooks(AddPrefabPostInitAny, AddComponentPostInit)

-- 仅接受扫描仪本体和扫描仪物品作为容器代理动作目标。
local function IsScannerContainerTarget(inst)
    return inst ~= nil
        and (inst.prefab == "wx78_scanner" or inst.prefab == "wx78_scanner_item")
        and inst.components.container_proxy ~= nil
end

local function InsertUniqueAction(actions, action)
    if action == nil then
        return
    end
    for _, v in ipairs(actions) do
        if v == action then
            return
        end
    end
    table.insert(actions, action)
end

local function TryUnlockMushgnomeSpin(owner, target)
    if owner == nil or target == nil or target.prefab ~= "mushgnome" then
        return
    end

    local unlock = GLOBAL.rawget ~= nil and GLOBAL.rawget(GLOBAL, "WMB_UnlockMushgnomeSpin") or nil
    if unlock ~= nil then
        unlock(owner)
    end
end

-- 判断玩家是否已经打开了扫描仪对应的容器（包含目标代理与背包已开容器两条路径）。
local function IsScannerContainerOpenedByDoer(doer, target)
    if doer == nil then
        return false
    end

    if target ~= nil and target.components ~= nil and target.components.container_proxy ~= nil then
        if target.components.container_proxy:IsOpenedBy(doer) then
            return true
        end
    end

    local inventory = doer.replica ~= nil and doer.replica.inventory or nil
    if inventory == nil and doer.components ~= nil then
        inventory = doer.components.inventory
    end
    if inventory == nil or inventory.GetOpenContainers == nil then
        return false
    end

    local opencontainers = inventory:GetOpenContainers()
    if opencontainers == nil then
        return false
    end

    for container in pairs(opencontainers) do
        if container ~= nil and container:IsValid() and container.prefab == "scanner_container" then
            return true
        end
    end

    return false
end

local function CanUseScannerContainerHotkey(doer)
    return doer ~= nil
        and doer.prefab == "wx78"
        and doer.userid ~= nil
        and doer.components ~= nil
        and doer.components.inventory ~= nil
end

local function GetScannerContainerMasterForPlayer(doer)
    local get_or_create_scanner_container = GLOBAL.rawget ~= nil
        and GLOBAL.rawget(GLOBAL, "WMB_GetOrCreateScannerContainerForPlayer")
        or nil
    return get_or_create_scanner_container ~= nil and get_or_create_scanner_container(doer) or nil
end

local function ToggleScannerContainerForPlayer(doer)
    if not TheWorld.ismastersim or not CanUseScannerContainerHotkey(doer) then
        return false
    end

    local master = GetScannerContainerMasterForPlayer(doer)
    local container = master ~= nil and master.components.container or nil
    if container == nil then
        return false, "INUSE"
    end

    if container:IsOpenedBy(doer) then
        container:Close(doer)
        ScannerOpenDebug("close_ok_hotkey", "doer=", doer.prefab .. ":" .. tostring(doer.userid))
        return true
    end

    if container:IsRestricted(doer) then
        return false, "RESTRICTED"
    end

    if not container:CanOpen() then
        return false, "INUSE"
    end

    doer:PushEvent("opencontainer", { container = master })
    container:Open(doer)
    ScannerOpenDebug("open_ok_hotkey", "doer=", doer.prefab .. ":" .. tostring(doer.userid))
    return true
end

if AddModRPCHandler ~= nil then
    AddModRPCHandler(MOD_RPC_NAMESPACE, MOD_RPC_TOGGLE_SCANNER_CONTAINER, function(player)
        ToggleScannerContainerForPlayer(player)
    end)
end

-- RUMMAGE 默认优先级太低，左键会被其他动作覆盖；单独注册一个高优先级动作给扫描仪容器使用。
local scanner_open_action = Action({ priority = 10, mount_valid = true })
scanner_open_action.id = SCANNER_OPEN_ACTION
scanner_open_action.str = STRINGS.ACTIONS.RUMMAGE
scanner_open_action.strfn = function(act)
    local target = act.target or act.invobject
    if IsScannerContainerOpenedByDoer(act.doer, target) then
        return "CLOSE"
    end
    return nil
end
scanner_open_action.fn = function(act)
    local target = act.target or act.invobject
    if target ~= nil and target.prefab == "wx78_scanner_item" and (target.components.container_proxy == nil) then
        local doer = act.doer
        local get_or_create_scanner_container = GLOBAL.rawget ~= nil
            and GLOBAL.rawget(GLOBAL, "WMB_GetOrCreateScannerContainerForPlayer")
            or nil
        local master = (doer ~= nil and get_or_create_scanner_container ~= nil) and get_or_create_scanner_container(doer) or nil
        local container = master ~= nil and master.components.container or nil
        if doer == nil or container == nil then
            ScannerOpenDebug("open_fail_item_no_proxy_no_master")
            return false, "INUSE"
        end

        if container:IsOpenedBy(doer) then
            container:Close(doer)
            ScannerOpenDebug("close_ok_item_fallback", "doer=", doer.prefab .. ":" .. tostring(doer.userid))
            return true
        end
        if container:IsRestricted(doer) then
            return false, "RESTRICTED"
        end
        if not container:IsOpenedBy(doer) and not container:CanOpen() then
            return false, "INUSE"
        end
        doer:PushEvent("opencontainer", { container = master })
        container:Open(doer)
        ScannerOpenDebug("open_ok_item_fallback", "doer=", doer.prefab .. ":" .. tostring(doer.userid))
        return true
    end

    if not IsScannerContainerTarget(target) then
        ScannerOpenDebug("invalid_target", "target=", tostring(target), "prefab=", target ~= nil and target.prefab or "nil")
        return false, "INUSE"
    end

    if TheWorld.ismastersim and RefreshScannerContainerProxy ~= nil then
        RefreshScannerContainerProxy(target, nil, act.doer)

        local master = target.components.container_proxy:GetMaster()
        if not target.components.container_proxy:CanBeOpened() or master == nil or master.components.container == nil then
            ScannerOpenDebug(
                "precheck_fail",
                "doer=", act.doer ~= nil and (act.doer.prefab .. ":" .. tostring(act.doer.userid)) or "nil",
                "canbeopened=", tostring(target.components.container_proxy:CanBeOpened()),
                "master=", tostring(master),
                "has_container=", tostring(master ~= nil and master.components.container ~= nil)
            )
            return false, "INUSE"
        end
    end

    local proxy = target.components.container_proxy
    local master = proxy ~= nil and proxy:GetMaster() or nil
    local container = master ~= nil and master.components.container or nil
    local doer = act.doer
    if proxy == nil or master == nil or container == nil or doer == nil then
        ScannerOpenDebug("open_fail_missing_refs")
        return false, "INUSE"
    end

    -- 左键作为容器开关：直接操作主容器，避免 scanner 实体移除时被 proxy 强制关闭。
    if container:IsOpenedBy(doer) then
        container:Close(doer)
        ScannerOpenDebug("close_ok", "doer=", doer.prefab .. ":" .. tostring(doer.userid))
        return true
    end

    if container:IsRestricted(doer) then
        ScannerOpenDebug("open_fail_restricted", "doer=", doer.prefab .. ":" .. tostring(doer.userid))
        return false, "RESTRICTED"
    end
    if not container:IsOpenedBy(doer) and not container:CanOpen() then
        ScannerOpenDebug("open_fail_inuse", "doer=", doer.prefab .. ":" .. tostring(doer.userid))
        return false, "INUSE"
    end
    if not proxy:CanBeOpened() then
        ScannerOpenDebug("open_fail_cannotbeopened", "doer=", doer.prefab .. ":" .. tostring(doer.userid))
        return false, "INUSE"
    end

    doer:PushEvent("opencontainer", { container = master })
    container:Open(doer)
    ScannerOpenDebug("open_ok", "doer=", doer.prefab .. ":" .. tostring(doer.userid))
    return true
end
AddAction(scanner_open_action)
scanner_open_action = nil

AddComponentAction("SCENE", "container_proxy", function(inst, doer, actions, right)
    if right then
        return
    end

    if inst ~= nil
        and doer ~= nil
        and doer.replica ~= nil
        and inst.prefab == "wx78_scanner"
        and inst.components.container_proxy ~= nil
        and doer.replica.inventory ~= nil
        and not (doer.replica.rider ~= nil and doer.replica.rider:IsRiding())
    then
        InsertUniqueAction(actions, ACTIONS[SCANNER_OPEN_ACTION])
    end
end)

AddComponentAction("INVENTORY", "container_proxy", function(inst, doer, actions, right)
    if right == false then
        return
    end

    if inst ~= nil
        and doer ~= nil
        and doer.replica ~= nil
        and inst.prefab == "wx78_scanner_item"
        and doer.replica.inventory ~= nil
        and not (doer.replica.rider ~= nil and doer.replica.rider:IsRiding())
    then
        InsertUniqueAction(actions, ACTIONS[SCANNER_OPEN_ACTION])
    end
end)

-- 兜底：基于 inspectable 注册一份右键物品栏动作，避免客户端未挂载 container_proxy 时丢动作。
AddComponentAction("INVENTORY", "inspectable", function(inst, doer, actions, right)
    if right == false then
        return
    end

    if inst ~= nil
        and doer ~= nil
        and doer.replica ~= nil
        and inst.prefab == "wx78_scanner_item"
        and doer.replica.inventory ~= nil
        and not (doer.replica.rider ~= nil and doer.replica.rider:IsRiding())
    then
        InsertUniqueAction(actions, ACTIONS[SCANNER_OPEN_ACTION])
    end
end)

AddComponentAction("ISVALID", "container_proxy", function(inst, action, right)
    if action ~= ACTIONS[SCANNER_OPEN_ACTION] or inst == nil then
        return false
    end

    if inst.prefab == "wx78_scanner" then
        return right ~= true
    end

    return false
end)

AddComponentAction("ISVALID", "inspectable", function(inst, action, right)
    return action == ACTIONS[SCANNER_OPEN_ACTION]
        and inst ~= nil
        and inst.prefab == "wx78_scanner_item"
        and right ~= false
end)

AddStategraphActionHandler("wilson", ActionHandler(ACTIONS[SCANNER_OPEN_ACTION], "doshortaction"))
AddStategraphActionHandler("wilson_client", ActionHandler(ACTIONS[SCANNER_OPEN_ACTION], "doshortaction"))

local function LocalHUDAllowsScannerContainerInput(hud)
    local active_screen = TheFrontEnd ~= nil and TheFrontEnd:GetActiveScreen() or nil
    return hud ~= nil
        and (active_screen == nil or active_screen == hud)
        and not (TheFrontEnd ~= nil and TheFrontEnd.textProcessorWidget ~= nil)
        and not (hud.IsPauseScreenOpen ~= nil and hud:IsPauseScreenOpen())
        and not (hud.IsChatInputScreenOpen ~= nil and hud:IsChatInputScreenOpen())
        and not (hud.IsConsoleScreenOpen ~= nil and hud:IsConsoleScreenOpen())
        and not (hud.IsMapScreenOpen ~= nil and hud:IsMapScreenOpen())
        and not (hud.IsUpgradeModuleWidgetInputFocus ~= nil and hud:IsUpgradeModuleWidgetInputFocus())
        and not (IsPaused ~= nil and IsPaused())
        and not (TheNet ~= nil and TheNet:IsServerPaused())
end

local function GetClientScannerContainerTarget(hud)
    local hud_owner = hud ~= nil and hud.owner or nil
    if hud_owner ~= nil and hud_owner.prefab == "wx78" then
        return hud_owner
    end

    if ThePlayer ~= nil and ThePlayer.prefab == "wx78" then
        return ThePlayer
    end
end

local function SendClientScannerContainerToggleRequest()
    if SendModRPCToServer ~= nil
        and MOD_RPC ~= nil
        and MOD_RPC[MOD_RPC_NAMESPACE] ~= nil
        and MOD_RPC[MOD_RPC_NAMESPACE][MOD_RPC_TOGGLE_SCANNER_CONTAINER] ~= nil
    then
        SendModRPCToServer(MOD_RPC[MOD_RPC_NAMESPACE][MOD_RPC_TOGGLE_SCANNER_CONTAINER])
        return true
    end

    return false
end

local function RequestClientScannerContainerToggle(hud)
    if LocalHUDAllowsScannerContainerInput(hud) and GetClientScannerContainerTarget(hud) ~= nil then
        SendClientScannerContainerToggleRequest()
    end
end

local WMB_SCANNER_CONTAINER_ACTIVE_HUD = nil
local WMB_SCANNER_CONTAINER_HOTKEY_HANDLER = nil

AddClassPostConstruct("screens/playerhud", function(self)
    WMB_SCANNER_CONTAINER_ACTIVE_HUD = self

    if not self._wmb_scanner_container_hotkey_hud_patch then
        self._wmb_scanner_container_hotkey_hud_patch = true

        local old_OnDestroy = self.OnDestroy
        self.OnDestroy = function(self, ...)
            if WMB_SCANNER_CONTAINER_ACTIVE_HUD == self then
                WMB_SCANNER_CONTAINER_ACTIVE_HUD = nil
            end

            if old_OnDestroy ~= nil then
                return old_OnDestroy(self, ...)
            end
        end
    end

    if WMB_SCANNER_CONTAINER_HOTKEY_HANDLER == nil and TheInput ~= nil then
        WMB_SCANNER_CONTAINER_HOTKEY_HANDLER = WMBKeybinds.AddKeyUpHandler(
            GetModConfigData ~= nil and GetModConfigData("scanner_container_hotkey") or nil,
            KEY_B,
            function()
                local hud = WMB_SCANNER_CONTAINER_ACTIVE_HUD or (ThePlayer ~= nil and ThePlayer.HUD or nil)
                RequestClientScannerContainerToggle(hud)
            end
        )
    end
end)

-- container_proxy 默认每帧执行距离检测并自动关闭；这里允许按实例关闭该行为。
AddComponentPostInit("container_proxy", function(self)
    if not TheWorld.ismastersim then
        return
    end

    local _OnUpdate = self.OnUpdate
    self.OnUpdate = function(self, dt)
        if self.skipautoclose then
            if self.opencount == 0 then
                self.inst:StopUpdatingComponent(self)
            end
            return
        end

        return _OnUpdate(self, dt)
    end
end)

-- 左键点击跟随物时，服务端会重新计算一次鼠标动作；扫描仪属于动态目标，重算经常和客户端不一致，
-- 从而报“动作不可用”。这里对本动作做一次服务端兜底，直接执行目标动作。
AddComponentPostInit("playercontroller", function(self)
    if not TheWorld.ismastersim then
        return
    end

    local _OnRemoteLeftClick = self.OnRemoteLeftClick
    self.OnRemoteLeftClick = function(self, actioncode, position, target, isreleased, controlmodscode, noforce, mod_name, spellbook, spell_id)
        local scanner_action = ACTIONS[SCANNER_OPEN_ACTION]
        if scanner_action ~= nil
            and actioncode == scanner_action.code
            and mod_name == scanner_action.mod_name
            and not isreleased
            and target ~= nil
            and target:IsValid()
            and target.prefab == "wx78_scanner"
            and self.ismastersim
            and self:IsEnabled()
            and self.handler == nil
        then
            self.remote_controls[CONTROL_PRIMARY] = 0

            local act = BufferedAction(self.inst, target, scanner_action)
            if scanner_action.canforce and not noforce then
                act:SetActionPoint(self:GetRemotePredictPosition() or self.inst:GetPosition())
                act.forced = true
            end
            self:DoAction(act, spellbook)

            return
        end

        if scanner_action ~= nil and actioncode == scanner_action.code and mod_name == scanner_action.mod_name then
            ScannerOpenDebug(
                "remote_leftclick_not_handled",
                "target=", tostring(target),
                "target_prefab=", target ~= nil and target.prefab or "nil",
                "enabled=", tostring(self:IsEnabled()),
                "handler_nil=", tostring(self.handler == nil),
                "ismastersim=", tostring(self.ismastersim)
            )
        end

        return _OnRemoteLeftClick(self, actioncode, position, target, isreleased, controlmodscode, noforce, mod_name,
            spellbook, spell_id)
    end
end)

RefreshScannerContainerProxy = function(inst, new_leader, fallback_owner)
    if not TheWorld.ismastersim or inst.components.container_proxy == nil then
        return
    end

    -- 优先使用跟随者 leader，其次使用事件传入的 owner（如放入背包场景）。
    local owner = new_leader
    if owner == nil and inst.components.follower ~= nil then
        owner = inst.components.follower.leader
    end
    if owner == nil and fallback_owner ~= nil and fallback_owner:HasTag("player") then
        owner = fallback_owner
    end

    local get_or_create_scanner_container = GLOBAL.rawget ~= nil
        and GLOBAL.rawget(GLOBAL, "WMB_GetOrCreateScannerContainerForPlayer")
        or nil

    -- 成功绑定后，允许从扫描仪代理打开玩家专属 scanner_container。
    if owner ~= nil and owner:HasTag("player") and owner.userid ~= nil and get_or_create_scanner_container ~= nil then
        local master = get_or_create_scanner_container(owner)
        if master ~= nil then
            if inst.components.container_proxy:GetMaster() ~= master then
                inst.components.container_proxy:SetMaster(master)
            end
            inst.components.container_proxy:SetCanBeOpened(true)
            return
        end
    end

    ScannerOpenDebug(
        "bind_fail",
        "scanner=", tostring(inst),
        "owner=", owner ~= nil and (owner.prefab .. ":" .. tostring(owner.userid)) or "nil",
        "has_getter=", tostring(get_or_create_scanner_container ~= nil)
    )

    inst.components.container_proxy:Close()
    inst.components.container_proxy:SetCanBeOpened(false)
    inst.components.container_proxy:SetMaster(nil)
end

local function GetScannerOwner(inst)
    local owner = inst.components.follower ~= nil and inst.components.follower:GetLeader() or nil
    if owner == nil and inst.OwnerFn ~= nil then
        owner = inst:OwnerFn()
    end
    return owner
end

local function CanTeachScannedRecipe(owner, recipe)
    if owner == nil or recipe == nil or owner.components == nil then
        return false
    end

    local builder = owner.components.builder
    if builder == nil
        or builder:KnowsRecipe(recipe, true)
        or not builder:CanLearn(recipe)
    then
        return false
    end

    if owner.components.health ~= nil and owner.components.health:IsDead() then
        return false
    end

    if recipe == "wx78_drone_zap_remote"
        and owner.components.skilltreeupdater ~= nil
        and not owner.components.skilltreeupdater:IsActivated("wx78_zapdrone_1")
    then
        return false
    end

    return true
end

local function TeachScannedRecipe(inst, owner)
    local recipe = inst._module_recipe_to_teach
    if not CanTeachScannedRecipe(owner, recipe) then
        return false
    end

    owner.components.builder:UnlockRecipe(recipe)
    owner:PushEvent("learnrecipe", { teacher = inst, recipe = recipe })
    inst._module_recipe_to_teach = nil
    return true
end

local function ScannerContainerHasPrefab(container, prefab)
    if container == nil or prefab == nil then
        return false
    end

    for _, item in pairs(container.slots) do
        if item ~= nil and item.prefab == prefab then
            return true
        end
    end

    return false
end

local function TryGiveScanDataToScannerContainer(owner, item, src_pos)
    local get_or_create_scanner_container = GLOBAL.rawget ~= nil
        and GLOBAL.rawget(GLOBAL, "WMB_GetOrCreateScannerContainerForPlayer")
        or nil
    if get_or_create_scanner_container == nil then
        return false
    end

    local scanner_container_inst = get_or_create_scanner_container(owner)
    local scanner_container = scanner_container_inst ~= nil and scanner_container_inst.components.container or nil
    if scanner_container == nil or not ScannerContainerHasPrefab(scanner_container, item.prefab) then
        return false
    end

    return scanner_container:GiveItem(item, nil, src_pos, false) == true
end

local function GiveOrDropScanData(owner, scanner, amount)
    if owner == nil or amount == nil or amount <= 0 then
        return false
    end

    local scandata = SpawnPrefab("scandata")
    if scandata == nil then
        return false
    end

    if scandata.components.stackable ~= nil then
        scandata.components.stackable:SetStackSize(amount)
    end
    if scandata.components.inventoryitem ~= nil then
        scandata.components.inventoryitem:SetLanded(true, true)
    end

    local src_pos = scanner ~= nil and scanner:GetPosition() or owner:GetPosition()
    if TryGiveScanDataToScannerContainer(owner, scandata, src_pos) then
        return true
    end

    if owner.components.inventory ~= nil and owner.components.inventory:GiveItem(scandata, nil, src_pos) then
        return true
    end

    scandata.Transform:SetPosition(owner.Transform:GetWorldPosition())
    return true
end

local function FinishSuccessfulScanAndContinue(inst)
    local owner = GetScannerOwner(inst)
    TechStationScanner.UnlockPendingRecipes(inst, owner)
    TeachScannedRecipe(inst, owner)

    if inst.SoundEmitter ~= nil then
        inst.SoundEmitter:PlaySound("WX_rework/scanner/print")
    end

    if inst.SpawnData ~= nil then
        inst:SpawnData()
    end

    inst._module_recipe_to_teach = nil
    inst._scanned_id = nil
    TechStationScanner.ClearPending(inst)
    inst._donescanning = false

    if inst.components.activatable ~= nil then
        inst.components.activatable.inactive = true
    end

    if inst.sg ~= nil then
        inst.sg:GoToState("idle")
    end
end

-- 替换原版扫描数据
AddPrefabPostInit("wx78_scanner", function(inst)
    if inst.components.container_proxy == nil then
        inst:AddComponent("container_proxy")
    end
    inst.components.container_proxy.skipautoclose = true
    inst.components.container_proxy:SetCanBeOpened(false)

    if not TheWorld.ismastersim then
        return
    end

    -- 扫描仪移速
    if inst.components.locomotor ~= nil then
        inst.components.locomotor:SetExternalSpeedMultiplier(inst, "WMB_scannerspeedmult", 2)
    end

    -- 右键维持原版扫描仪逻辑；左键由 container_proxy 提供 RUMMAGE 打开容器
    if inst.components.activatable ~= nil then
        inst.components.activatable.forcerightclickaction = true
    end

    inst.components.container_proxy:SetOnOpenFn(OnScannerContainerOpen)
    inst.components.container_proxy:SetOnCloseFn(OnScannerContainerClose)

    if inst.components.follower ~= nil then
        local _OnChangedLeader = inst.components.follower.OnChangedLeader
        inst.components.follower.OnChangedLeader = function(inst, new_leader, old_leader)
            if _OnChangedLeader ~= nil then
                _OnChangedLeader(inst, new_leader, old_leader)
            end
            RefreshScannerContainerProxy(inst, new_leader)
        end
    end

    inst:DoTaskInTime(0, RefreshScannerContainerProxy)

    local _StopAllScanning = inst.StopAllScanning
    inst.StopAllScanning = function(inst, status, ...)
        TechStationScanner.CleanupScan(inst)
        if _StopAllScanning ~= nil then
            return _StopAllScanning(inst, status, ...)
        end
    end

    local _TryFindTarget = inst.TryFindTarget
    inst.TryFindTarget = function(inst, ...)
        local result = nil
        if _TryFindTarget ~= nil then
            result = { _TryFindTarget(inst, ...) }
        end

        local target = inst.components.entitytracker ~= nil
            and inst.components.entitytracker:GetEntity("scantarget")
            or nil
        if target == nil then
            TechStationScanner.TryFindTarget(inst)
        end

        if result ~= nil then
            return unpack(result)
        end
    end

    local _OnSuccessfulScan = inst.OnSuccessfulScan
    inst.OnSuccessfulScan = function(inst, ...)
        local target = inst.components.entitytracker ~= nil
            and inst.components.entitytracker:GetEntity("scantarget")
            or nil
        local owner = GetScannerOwner(inst)

        if not TechStationScanner.TryCapturePendingScan(inst, target, owner) then
            if inst.OnScanFailed ~= nil then
                return inst:OnScanFailed()
            end
            return
        end

        TryUnlockMushgnomeSpin(owner, target)

        if _OnSuccessfulScan ~= nil then
            return _OnSuccessfulScan(inst, ...)
        end
    end

    local _OnSave = inst.OnSave
    inst.OnSave = function(inst, data, ...)
        local result = nil
        if _OnSave ~= nil then
            result = { _OnSave(inst, data, ...) }
        end

        TechStationScanner.OnSave(inst, data)

        if result ~= nil then
            return unpack(result)
        end
    end

    local _OnLoad = inst.OnLoad
    inst.OnLoad = function(inst, data, ...)
        TechStationScanner.OnLoad(inst, data)

        if _OnLoad ~= nil then
            return _OnLoad(inst, data, ...)
        end
    end

    inst.OnReturnedAfterSuccessfulScan = function(inst, ...)
        FinishSuccessfulScanAndContinue(inst)
        return true
    end

    local _SpawnData = inst.SpawnData
    inst.SpawnData = function(inst, ...)
        local owner = GetScannerOwner(inst)
        if owner ~= nil and owner.components.dataanalyzer ~= nil and inst._scanned_id ~= nil then
            local amount = owner.components.dataanalyzer:SpendData(inst._scanned_id)
            if amount > 0 then
                GiveOrDropScanData(owner, inst, amount)
            end
            inst._scanned_id = nil
            return
        end

        if _SpawnData ~= nil then
            return _SpawnData(inst, ...)
        end

        inst._scanned_id = nil
    end

    inst:RemoveTag("scarytoprey")
end)

AddPrefabPostInit("wx78_scanner_item", function(inst)
    if inst.components.container_proxy == nil then
        inst:AddComponent("container_proxy")
    end
    inst.components.container_proxy.skipautoclose = true
    inst.components.container_proxy:SetCanBeOpened(false)

    if not TheWorld.ismastersim then
        return
    end

    inst.components.container_proxy:SetOnOpenFn(OnScannerContainerOpen)
    inst.components.container_proxy:SetOnCloseFn(OnScannerContainerClose)

    -- 物品形态时，归属者变化会影响容器代理主对象，需要实时重绑。
    inst:ListenForEvent("onputininventory", function(inst, data)
        RefreshScannerContainerProxy(inst, nil, data ~= nil and data.owner or nil)
    end)
    inst:ListenForEvent("ondropped", function(inst)
        RefreshScannerContainerProxy(inst, nil, nil)
    end)

    inst:DoTaskInTime(0, function(inst)
        local owner = inst.components.inventoryitem ~= nil and inst.components.inventoryitem.owner or nil
        RefreshScannerContainerProxy(inst, nil, owner)
    end)
end)

AddPrefabPostInit("fireflies", function(inst)
    inst:AddTag("smallcreature")
end)

-- 来自为爽melon:生物扫描分析仪wx78_scanner跟随下地
AddPrefabPostInit("wx78", function(inst)
    if not TheWorld.ismastersim then
        return
    end

    local _OnDespawn = inst.OnDespawn
    inst.wx78_scanner_save2hm = nil
    inst.wmb_scanner_container_save2hm = nil

    inst.OnDespawn = function(inst, migrationdata, ...)
        local serialize_scanner_container = GLOBAL.rawget ~= nil
            and GLOBAL.rawget(GLOBAL, "WMB_SerializeScannerContainerForPlayer")
            or nil
        if migrationdata ~= nil and serialize_scanner_container ~= nil then
            local savedata = serialize_scanner_container(inst, true)
            inst.wmb_scanner_container_save2hm = savedata
            if type(migrationdata) == "table" then
                migrationdata.wmb_scanner_container_save2hm = savedata
            end
        else
            inst.wmb_scanner_container_save2hm = nil
        end

        for k, v in pairs(inst.components.leader.followers) do
            if k.prefab == "wx78_scanner" then
                inst.wx78_scanner_save2hm = k:GetSaveRecord()
                -- 迁移前移除扫描仪跟随者，避免跨世界时实体残留。
                k:AddTag("notarget")
                k:AddTag("NOCLICK")
                k.persists = false
                k:DoTaskInTime(0.1, function(k)
                    local fx = SpawnPrefab("spawn_fx_small")
                    fx.Transform:SetPosition(k.Transform:GetWorldPosition())
                    if not k.components.colourtweener then
                        k:AddComponent("colourtweener")
                    end
                    k.components.colourtweener:StartTween({ 0, 0, 0, 1 }, 13 * FRAMES, k.Remove)
                end)
                -- break -- 只1个
            end
        end
        return _OnDespawn(inst, migrationdata, ...)
    end

    local _OnSave = inst.OnSave
    inst.OnSave = function(inst, data, ...)
        data.wx78_scanner_save2hm = inst.wx78_scanner_save2hm
        data.wmb_scanner_container_save2hm = inst.wmb_scanner_container_save2hm
        if _OnSave ~= nil then
            return _OnSave(inst, data, ...)
        end
    end

    local _OnLoad = inst.OnLoad
    inst.OnLoad = function(inst, data, ...)
        -- 先恢复容器数据，再恢复扫描仪跟随者，避免代理主对象为空。
        local scanner_container_savedata = data ~= nil
            and (data.wmb_scanner_container_save2hm
                or (data.migration ~= nil and data.migration.wmb_scanner_container_save2hm)
                or nil)
            or nil
        if scanner_container_savedata ~= nil then
            inst:DoTaskInTime(0.1, function(inst)
                local restore_scanner_container = GLOBAL.rawget ~= nil
                    and GLOBAL.rawget(GLOBAL, "WMB_RestoreScannerContainerForPlayer")
                    or nil
                if restore_scanner_container ~= nil then
                    restore_scanner_container(inst, scanner_container_savedata)
                end
                inst.wmb_scanner_container_save2hm = nil
            end)
        else
            inst.wmb_scanner_container_save2hm = nil
        end

        if data and data.wx78_scanner_save2hm then
            inst:DoTaskInTime(0.1, function(inst)
                local follower = SpawnSaveRecord(data.wx78_scanner_save2hm)
                inst.components.leader:AddFollower(follower)
                follower:DoTaskInTime(0, function(follower)
                    if inst:IsValid() and not follower:IsNear(inst, 8) then
                        follower.Transform:SetPosition(inst.Transform:GetWorldPosition())
                        follower.sg:GoToState("idle")
                    end
                end)
                local fx = SpawnPrefab("spawn_fx_small")
                fx.Transform:SetPosition(follower.Transform:GetWorldPosition())
            end)
        end
        if _OnLoad ~= nil then
            return _OnLoad(inst, data, ...)
        end
    end
end)
