local assets =
{
    Asset("ANIM", "anim/ui_wx78_backupbody_5x3.zip"),
}

local _G = GLOBAL ~= nil and GLOBAL or _G

local OWNER_TAG_PREFIX = "wmb_scanner_owner_"
local FOLLOW_INTERVAL = 0.5
local unpack_compat = table.unpack or unpack

local SCANNER_SLOT_COLUMNS = 5
local SCANNER_TOTAL_SLOT_ROWS = 3
local GEARS_GENERATION_INTERVAL_DAYS = 2
local SCANNER_GENERATE_GEARS = GetModConfigData("scanner_generate_gears") ~= false
local MODULE_REPAIR_INTERVAL_SECONDS = 60
local MODULE_REPAIR_PERCENT = 0.01
local SCANNER_CONTAINER_PERISH_MULT = TUNING.PERISH_FRIDGE_MULT or 0.5
local BOOK_REPAIR_INTERVAL_SECONDS = TUNING.BOOKSTATION_RESTORE_TIME or 10
local BOOK_REPAIR_PERCENT = TUNING.BOOKSTATION_RESTORE_AMOUNT or 0.01
local AMULET_REPAIR_INTERVAL_SECONDS = 60
local AMULET_REPAIR_PERCENT = 0.01

local FindPlayerByUserId

local function GetOwnerTag(userid)
    return userid ~= nil and (OWNER_TAG_PREFIX .. userid) or nil
end

local function EnsureOwnerTag(player)
    if player == nil or player.userid == nil then
        return nil, nil
    end

    local owner_tag = GetOwnerTag(player.userid)
    if owner_tag ~= nil and not player:HasTag(owner_tag) then
        player:AddTag(owner_tag)
    end

    return player.userid, owner_tag
end

if AddPlayerPostInit ~= nil then
    AddPlayerPostInit(function(inst)
        if TheWorld ~= nil and TheWorld.ismastersim then
            EnsureOwnerTag(inst)
        end
    end)
end

local scanner_slotpos = {}
for y = SCANNER_TOTAL_SLOT_ROWS - 1, 0, -1 do
    for x = 0, SCANNER_SLOT_COLUMNS - 1 do
        table.insert(scanner_slotpos, Vector3(80 * x - 80 * 2, 80 * y - 80 * 2 - 42.5, 0))
    end
end

local function IsWx78Module(item)
    return (item.components ~= nil and item.components.upgrademodule ~= nil)
        or (item.replica ~= nil and item.replica.upgrademodule ~= nil)
        or (item.prefab ~= nil and string.sub(item.prefab, 1, 11) == "wx78module_")
end

local function IsBook(item)
    return item:HasTag("book")
        or item.prefab == "cookbook"
        or (item.components ~= nil and item.components.book ~= nil)
        or (item.replica ~= nil and item.replica.book ~= nil)
        or (item.prefab ~= nil and string.sub(item.prefab, 1, 5) == "book_")
end

local function IsAmulet(item)
    return item:HasTag("amulet")
        or (item.prefab ~= nil and string.find(item.prefab, "amulet", 1, true) ~= nil)
end

local function FindStackableSlotInContainer(container, prefab)
    if container == nil or prefab == nil then
        return nil
    end

    for slot = 1, container.numslots do
        local item = container:GetItemInSlot(slot)
        if item ~= nil
            and item.prefab == prefab
            and item.components ~= nil
            and item.components.stackable ~= nil
            and not item.components.stackable:IsFull()
        then
            return slot
        end
    end

    return nil
end

local function FindEmptySlotInContainer(container, item)
    if container == nil or item == nil then
        return nil
    end

    for slot = 1, container.numslots do
        if container:GetItemInSlot(slot) == nil and container:CanTakeItemInSlot(item, slot) then
            return slot
        end
    end

    return nil
end

local function FindStackableSlotInInventory(inventory, prefab)
    if inventory == nil or prefab == nil then
        return nil, nil
    end

    for slot = 1, inventory.maxslots do
        local item = inventory:GetItemInSlot(slot)
        if item ~= nil
            and item.prefab == prefab
            and item.components ~= nil
            and item.components.stackable ~= nil
            and not item.components.stackable:IsFull()
        then
            return inventory, slot
        end
    end

    local overflow = inventory:GetOverflowContainer()
    if overflow ~= nil then
        for slot = 1, overflow.numslots do
            local item = overflow:GetItemInSlot(slot)
            if item ~= nil
                and item.prefab == prefab
                and item.components ~= nil
                and item.components.stackable ~= nil
                and not item.components.stackable:IsFull()
            then
                return overflow, slot
            end
        end
    end

    return nil, nil
end

local function FindEmptySlotInInventory(inventory, item)
    if inventory == nil or item == nil then
        return nil, nil
    end

    for slot = 1, inventory.maxslots do
        if inventory:GetItemInSlot(slot) == nil and inventory:CanTakeItemInSlot(item, slot) then
            return inventory, slot
        end
    end

    local overflow = inventory:GetOverflowContainer()
    if overflow ~= nil then
        for slot = 1, overflow.numslots do
            if overflow:GetItemInSlot(slot) == nil and overflow:CanTakeItemInSlot(item, slot) then
                return overflow, slot
            end
        end
    end

    return nil, nil
end

local function GiveGeneratedGearsToTarget(target, gears, slot)
    if target == nil or gears == nil or slot == nil then
        return false
    end

    if target.GetOverflowContainer ~= nil then
        return target:GiveItem(gears, slot) ~= nil
    end

    return target:GiveItem(gears, slot, nil, false) == true
end

local function TryGenerateGears(inst)
    if inst == nil or inst.components.container == nil then
        return false
    end

    local gears = SpawnPrefab("gears")
    if gears == nil then
        return false
    end

    local owner = FindPlayerByUserId(inst._owner_userid)
    local inventory = owner ~= nil and owner.components ~= nil and owner.components.inventory or nil

    local container_slot = FindStackableSlotInContainer(inst.components.container, "gears")
    if container_slot ~= nil and GiveGeneratedGearsToTarget(inst.components.container, gears, container_slot) then
        return true
    end

    local inventory_target, inventory_slot = FindStackableSlotInInventory(inventory, "gears")
    if inventory_target ~= nil and GiveGeneratedGearsToTarget(inventory_target, gears, inventory_slot) then
        return true
    end

    container_slot = FindEmptySlotInContainer(inst.components.container, gears)
    if container_slot ~= nil and GiveGeneratedGearsToTarget(inst.components.container, gears, container_slot) then
        return true
    end

    inventory_target, inventory_slot = FindEmptySlotInInventory(inventory, gears)
    if inventory_target ~= nil and GiveGeneratedGearsToTarget(inventory_target, gears, inventory_slot) then
        return true
    end

    local x, y, z = inst.Transform:GetWorldPosition()
    if owner ~= nil and owner.Transform ~= nil then
        x, y, z = owner.Transform:GetWorldPosition()
    end
    gears.Transform:SetPosition(x, y, z)
    if gears.components.inventoryitem ~= nil then
        gears.components.inventoryitem:OnDropped(true)
    end
    return false
end

local function OnCyclesChanged(inst, cycles)
    if cycles == nil then
        return
    end

    if inst._next_gears_cycle == nil then
        inst._next_gears_cycle = cycles + GEARS_GENERATION_INTERVAL_DAYS
        return
    end

    while cycles >= inst._next_gears_cycle do
        TryGenerateGears(inst)
        inst._next_gears_cycle = inst._next_gears_cycle + GEARS_GENERATION_INTERVAL_DAYS
    end
end

local function ForEachScannerContainerItem(inst, fn)
    if inst == nil or inst.components == nil or inst.components.container == nil or fn == nil then
        return
    end

    for slot, item in pairs(inst.components.container.slots) do
        if item ~= nil and item:IsValid() then
            fn(item, slot)
        end
    end
end

local function RepairAllModules(inst)
    if inst == nil or inst.components.container == nil then
        return
    end

    ForEachScannerContainerItem(inst, function(item)
        if not IsWx78Module(item) then
            return
        end

        local finiteuses = item.components ~= nil and item.components.finiteuses or nil
        if finiteuses == nil then
            return
        end

        local current_percent = finiteuses:GetPercent()
        if current_percent < 1 then
            finiteuses:SetPercent(math.min(1, current_percent + MODULE_REPAIR_PERCENT))
        end
    end)
end

local function RepairAllBooks(inst)
    if inst == nil or inst.components.container == nil then
        return
    end

    ForEachScannerContainerItem(inst, function(item)
        if not IsBook(item) then
            return
        end

        local finiteuses = item.components ~= nil and item.components.finiteuses or nil
        if finiteuses == nil then
            return
        end

        local current_percent = finiteuses:GetPercent()
        if current_percent < 1 then
            finiteuses:SetPercent(math.min(1, current_percent + BOOK_REPAIR_PERCENT))
        end
    end)
end

local function RepairAllAmulets(inst)
    if inst == nil or inst.components.container == nil then
        return
    end

    ForEachScannerContainerItem(inst, function(item)
        if not IsAmulet(item) then
            return
        end

        local finiteuses = item.components ~= nil and item.components.finiteuses or nil
        if finiteuses ~= nil then
            local current_percent = finiteuses:GetPercent()
            if current_percent < 1 then
                finiteuses:SetPercent(math.min(1, current_percent + AMULET_REPAIR_PERCENT))
            end
            return
        end

        local fueled = item.components ~= nil and item.components.fueled or nil
        if fueled ~= nil then
            local current_percent = fueled:GetPercent()
            if current_percent < 1 then
                fueled:SetPercent(math.min(1, current_percent + AMULET_REPAIR_PERCENT))
            end
        end
    end)
end

local function GetScannerPerishRateMultiplier(inst, item)
    if item ~= nil and inst ~= nil and inst.components ~= nil and inst.components.container ~= nil then
        local slot = inst.components.container:GetItemSlot(item)
        if slot ~= nil then
            return SCANNER_CONTAINER_PERISH_MULT
        end
    end

    return TUNING.PERISH_FOOD_PRESERVER_MULT
end

local scanner_container =
{
    widget =
    {
        slotpos = scanner_slotpos,
        animbank = "ui_wx78_backupbody_5x3",
        animbuild = "ui_wx78_backupbody_5x3",
        pos = Vector3(0, 280, 0),
        side_align_tip = 160,
    },
    type = "scanner_chest",
}

local containers = require("containers")
containers.params.scanner_container = scanner_container
containers.params.wx78_scanner = scanner_container
containers.MAXITEMSLOTS = math.max(
    containers.MAXITEMSLOTS,
    scanner_container.widget.slotpos ~= nil and #scanner_container.widget.slotpos or 0
)

local function IsScannerContainerReplica(container_replica)
    return container_replica ~= nil
        and container_replica.inst ~= nil
        and container_replica.inst.prefab == "scanner_container"
end

if AddClassPostConstruct ~= nil then
    AddClassPostConstruct("components/container_replica", function(self)
        if not IsScannerContainerReplica(self) or self._wmb_scanner_opener_patch then
            return
        end

        self._wmb_scanner_opener_patch = true

        local old_AttachOpener = self.AttachOpener
        local old_DetachOpener = self.DetachOpener

        local function ClearOpenerListener(replica)
            if replica.opener ~= nil and type(replica.ondetachopener) == "function" then
                replica.inst:RemoveEventCallback("onremove", replica.ondetachopener, replica.opener)
            end

            replica.opener = nil
            replica.ondetachopener = nil
        end

        local function ReplaceOpenerListener(replica, opener)
            if opener == nil or type(replica.ondetachopener) ~= "function" then
                return
            end

            local unsafe_onremove = replica.ondetachopener
            replica.inst:RemoveEventCallback("onremove", unsafe_onremove, opener)

            replica.ondetachopener = function()
                if replica.opener == opener then
                    replica:DetachOpener()
                end
            end

            replica.inst:ListenForEvent("onremove", replica.ondetachopener, opener)
        end

        self.AttachOpener = function(replica, opener, ...)
            if replica.opener == opener and type(replica.ondetachopener) == "function" then
                return
            end

            if replica.opener ~= nil then
                ClearOpenerListener(replica)
            end

            local results = old_AttachOpener ~= nil and { old_AttachOpener(replica, opener, ...) } or nil
            ReplaceOpenerListener(replica, opener)

            if results ~= nil then
                return unpack_compat(results)
            end
        end

        self.DetachOpener = function(replica, ...)
            if replica.opener == nil or type(replica.ondetachopener) ~= "function" then
                replica.opener = nil
                replica.ondetachopener = nil

                if replica.opentask ~= nil then
                    replica.opentask:Cancel()
                    replica.opentask = nil
                end

                return
            end

            return old_DetachOpener(replica, ...)
        end

        ReplaceOpenerListener(self, self.opener)
    end)
end

function containers.params.scanner_container.itemtestfn(container, item, slot)
    return item ~= nil and item.prefab ~= "wx78_scanner_item"
end

local function FindContainerByUserId(userid)
    if userid == nil then
        return nil
    end

    for _, ent in pairs(Ents) do
        if ent ~= nil and ent:IsValid() and ent.prefab == "scanner_container" and ent._owner_userid == userid then
            return ent
        end
    end

    return nil
end

FindPlayerByUserId = function(userid)
    if userid == nil or AllPlayers == nil then
        return nil
    end

    for _, player in ipairs(AllPlayers) do
        if player ~= nil and player:IsValid() and player.userid == userid then
            return player
        end
    end

    return nil
end

local function SyncContainerPositionToPlayer(inst, player)
    if inst == nil or player == nil or inst.Transform == nil or player.Transform == nil then
        return
    end

    inst.Transform:SetPosition(player.Transform:GetWorldPosition())
end

local function FollowOwnerPositionTask(inst)
    local owner = FindPlayerByUserId(inst._owner_userid)
    if owner ~= nil then
        SyncContainerPositionToPlayer(inst, owner)
    end
end

local function StopFollowOwnerTask(inst)
    if inst._follow_owner_task ~= nil then
        inst._follow_owner_task:Cancel()
        inst._follow_owner_task = nil
    end
end

local function StartFollowOwnerTask(inst)
    if inst._follow_owner_task == nil then
        inst._follow_owner_task = inst:DoPeriodicTask(FOLLOW_INTERVAL, FollowOwnerPositionTask, 0)
    end
end

_G.rawset(_G, "WMB_GetOrCreateScannerContainerForPlayer", function(player)
    if TheWorld == nil or not TheWorld.ismastersim or player == nil then
        return nil
    end

    local userid, owner_tag = EnsureOwnerTag(player)
    if userid == nil then
        return nil
    end

    local inst = FindContainerByUserId(userid)
    if inst == nil then
        inst = SpawnPrefab("scanner_container")
        if inst ~= nil and player.Transform ~= nil then
            inst.Transform:SetPosition(player.Transform:GetWorldPosition())
        end
    end

    if inst ~= nil and inst.SetOwnerUserId ~= nil then
        inst:SetOwnerUserId(userid)
    end

    if owner_tag ~= nil and not player:HasTag(owner_tag) then
        player:AddTag(owner_tag)
    end

    if inst ~= nil then
        SyncContainerPositionToPlayer(inst, player)
    end

    return inst
end)

local RemoveAllContainerItems

local function SerializeContainerEntity(inst, consume_items)
    if inst == nil or not inst:IsValid() or inst.components.container == nil then
        return nil
    end

    local slots = {}
    for slot, item in pairs(inst.components.container.slots) do
        if item ~= nil and item.GetSaveRecord ~= nil then
            local record = item:GetSaveRecord()
            if record ~= nil then
                table.insert(slots, { slot = slot, item = record })
            end
        end
    end

    if consume_items then
        RemoveAllContainerItems(inst, true)
    end

    return {
        owner_userid = inst._owner_userid,
        slots = slots,
    }
end

RemoveAllContainerItems = function(inst, destroy_items)
    local container = inst ~= nil and inst.components ~= nil and inst.components.container or nil
    if container == nil then
        return
    end

    container:Close()

    local old_ignoreoverstacked = container.ignoreoverstacked
    container.ignoreoverstacked = true
    local removed_items = container:RemoveAllItems() or {}
    container.ignoreoverstacked = old_ignoreoverstacked

    if destroy_items then
        for _, item in pairs(removed_items) do
            if item ~= nil and item:IsValid() then
                item.persists = false
                item:Remove()
            end
        end
    end
end

local function RestoreContainerEntity(inst, savedata, player)
    if inst == nil or not inst:IsValid() or inst.components.container == nil or savedata == nil then
        return false
    end

    RemoveAllContainerItems(inst, true)

    local x, y, z = inst.Transform:GetWorldPosition()
    if player ~= nil and player.Transform ~= nil then
        x, y, z = player.Transform:GetWorldPosition()
    end

    local entries = {}
    if savedata.slots ~= nil then
        entries = savedata.slots
    elseif savedata.items ~= nil then
        for i, record in ipairs(savedata.items) do
            table.insert(entries, { slot = i, item = record })
        end
    end

    table.sort(entries, function(a, b)
        return (a.slot or 0) < (b.slot or 0)
    end)

    for _, entry in ipairs(entries) do
        local record = entry ~= nil and entry.item or nil
        local item = record ~= nil and SpawnSaveRecord(record) or nil
        if item ~= nil then
            if not inst.components.container:GiveItem(item, entry.slot, nil, false) then
                item.Transform:SetPosition(x, y, z)
                if item.components.inventoryitem ~= nil then
                    item.components.inventoryitem:OnDropped(true)
                end
            end
        end
    end

    return true
end

_G.rawset(_G, "WMB_SerializeScannerContainerForPlayer", function(player, consume_items)
    if TheWorld == nil or not TheWorld.ismastersim or player == nil or player.userid == nil then
        return nil
    end

    local inst = FindContainerByUserId(player.userid)
    if inst == nil then
        return nil
    end

    SyncContainerPositionToPlayer(inst, player)
    return SerializeContainerEntity(inst, consume_items == true)
end)

_G.rawset(_G, "WMB_RestoreScannerContainerForPlayer", function(player, savedata)
    if TheWorld == nil or not TheWorld.ismastersim or player == nil or savedata == nil then
        return false
    end

    local get_or_create = _G.rawget ~= nil and _G.rawget(_G, "WMB_GetOrCreateScannerContainerForPlayer") or nil
    if get_or_create == nil then
        return false
    end

    local inst = get_or_create(player)
    if inst == nil then
        return false
    end

    if savedata.owner_userid ~= nil and inst.SetOwnerUserId ~= nil then
        inst:SetOwnerUserId(savedata.owner_userid)
    end
    SyncContainerPositionToPlayer(inst, player)
    return RestoreContainerEntity(inst, savedata, player)
end)

local function SetOwnerUserId(inst, userid)
    if inst._owner_userid == userid then
        return
    end

    local old_userid = inst._owner_userid
    local old_tag = GetOwnerTag(inst._owner_userid)
    if old_tag ~= nil and inst:HasTag(old_tag) then
        inst:RemoveTag(old_tag)
    end

    inst._owner_userid = userid

    local owner_tag = GetOwnerTag(userid)
    if owner_tag ~= nil then
        inst:AddTag(owner_tag)
    end

    if inst.components.container ~= nil then
        inst.components.container.restrictedtag = owner_tag
    end

    if userid ~= nil then
        StartFollowOwnerTask(inst)
    else
        StopFollowOwnerTask(inst)
    end

end

local function OnSave(inst, data)
    data.owner_userid = inst._owner_userid
    if SCANNER_GENERATE_GEARS then
        data.next_gears_cycle = inst._next_gears_cycle
    end
end

local function OnLoad(inst, data)
    if data ~= nil then
        inst:SetOwnerUserId(data.owner_userid)
    end

    if SCANNER_GENERATE_GEARS then
        local current_cycles = (TheWorld ~= nil and TheWorld.state ~= nil and TheWorld.state.cycles) or 0
        inst._next_gears_cycle = (data ~= nil and data.next_gears_cycle) or (current_cycles + GEARS_GENERATION_INTERVAL_DAYS)
        OnCyclesChanged(inst, current_cycles)
    end
end

local function OnRemoveEntity(inst)
    StopFollowOwnerTask(inst)
    inst:StopWatchingWorldState("cycles", OnCyclesChanged)
    if inst._module_repair_task ~= nil then
        inst._module_repair_task:Cancel()
        inst._module_repair_task = nil
    end
    if inst._book_repair_task ~= nil then
        inst._book_repair_task:Cancel()
        inst._book_repair_task = nil
    end
    if inst._amulet_repair_task ~= nil then
        inst._amulet_repair_task:Cancel()
        inst._amulet_repair_task = nil
    end
end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.entity:AddNetwork()

    inst:AddTag("NOBLOCK")
    inst:AddTag("NOCLICK")
    inst:AddTag("scanner_container")

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        inst.OnEntityReplicated = function(inst_)
            if inst_.replica.container ~= nil then
                inst_.replica.container:WidgetSetup("scanner_container", scanner_container)
            end
        end
        return inst
    end

    inst._owner_userid = nil
    inst._follow_owner_task = nil
    inst._next_gears_cycle = nil
    inst._module_repair_task = nil
    inst._book_repair_task = nil
    inst._amulet_repair_task = nil
    inst.SetOwnerUserId = SetOwnerUserId

    if SCANNER_GENERATE_GEARS then
        inst:WatchWorldState("cycles", OnCyclesChanged)
        local current_cycles = (TheWorld ~= nil and TheWorld.state ~= nil and TheWorld.state.cycles) or 0
        inst._next_gears_cycle = current_cycles + GEARS_GENERATION_INTERVAL_DAYS
    end
    inst._module_repair_task = inst:DoPeriodicTask(MODULE_REPAIR_INTERVAL_SECONDS, RepairAllModules)
    inst._book_repair_task = inst:DoPeriodicTask(BOOK_REPAIR_INTERVAL_SECONDS, RepairAllBooks)
    inst._amulet_repair_task = inst:DoPeriodicTask(AMULET_REPAIR_INTERVAL_SECONDS, RepairAllAmulets)

    inst:AddComponent("container")
    inst.components.container:WidgetSetup("scanner_container", scanner_container)
    inst.components.container.skipclosesnd = true
    inst.components.container.skipopensnd = true
    inst.components.container.skipautoclose = true
    inst.components.container.canbeopened = true
    inst.components.container:EnableInfiniteStackSize(true)

    inst:AddComponent("preserver")
    inst.components.preserver:SetPerishRateMultiplier(GetScannerPerishRateMultiplier)

    inst.OnSave = OnSave
    inst.OnLoad = OnLoad
    inst.OnRemoveEntity = OnRemoveEntity

    return inst
end

local function WrapScannerPriorityAction(action)
    if action == nil or action.fn == nil or action._wmb_scanner_pickharvest_wrapped then
        return
    end

    local old_fn = action.fn
    action.fn = function(act, ...)
        local doer = act ~= nil and act.doer or nil
        local set_context = doer ~= nil and doer.prefab == "wx78"

        if set_context then
            doer._wmb_scanner_pickharvest_context = true
        end

        local results = { old_fn(act, ...) }

        if set_context and doer ~= nil and doer:IsValid() then
            doer._wmb_scanner_pickharvest_context = nil
        end

        return unpack_compat(results)
    end

    action._wmb_scanner_pickharvest_wrapped = true
end

if ACTIONS ~= nil then
    WrapScannerPriorityAction(ACTIONS.PICKUP)
    WrapScannerPriorityAction(ACTIONS.PICK)
end

local function ScannerContainerHasSamePrefab(container, item)
    if container == nil or item == nil then
        return false
    end

    for _, stored in pairs(container.slots) do
        if stored ~= nil and stored.prefab == item.prefab then
            return true
        end
    end

    return false
end

local function TryRedirectPickupOrHarvestToScannerContainer(inventory, item, slot, src_pos)
    if inventory == nil or inventory.inst == nil or item == nil then
        return false
    end

    local owner = inventory.inst
    if owner.prefab ~= "wx78" or not owner._wmb_scanner_pickharvest_context then
        return false
    end

    if slot ~= nil then
        return false
    end

    local get_or_create_scanner_container = _G.rawget ~= nil
        and _G.rawget(_G, "WMB_GetOrCreateScannerContainerForPlayer")
        or nil
    if get_or_create_scanner_container == nil then
        return false
    end

    local scanner_container_inst = get_or_create_scanner_container(owner)
    local scanner_container = scanner_container_inst ~= nil and scanner_container_inst.components.container or nil
    if scanner_container == nil then
        return false
    end

    if not ScannerContainerHasSamePrefab(scanner_container, item) then
        return false
    end

    return scanner_container:GiveItem(item, nil, src_pos, false) == true
end

AddComponentPostInit("inventory", function(self)
    if self == nil or self._wmb_scanner_priority_wrapped then
        return
    end

    self._wmb_scanner_priority_wrapped = true

    local old_give_item = self.GiveItem
    self.GiveItem = function(self_, item, slot, src_pos, ...)
        if TheWorld ~= nil and TheWorld.ismastersim then
            if TryRedirectPickupOrHarvestToScannerContainer(self_, item, slot, src_pos) then
                return true
            end
        end

        return old_give_item(self_, item, slot, src_pos, ...)
    end
end)

local scanner_container_prefab = Prefab("scanner_container", fn, assets)

if RegisterPrefabs ~= nil and (Prefabs == nil or Prefabs["scanner_container"] == nil) then
    RegisterPrefabs(scanner_container_prefab)
end

return scanner_container_prefab
