local CopyMaterials = require("mechanical_revolution/prefab/stacksize_copy_materials")
local ScrapWire = require("mechanical_revolution/scrap_wire")

local COPY_TICK_SECONDS = 30

local function GetStacksizeCount(inst)
    return inst.components ~= nil
        and inst.components.upgrademoduleowner ~= nil
        and math.floor(inst.components.upgrademoduleowner:GetModuleTypeCount("stacksize") or 0) or 0
end

local function IsCopyable(item, material_days)
    return item ~= nil
        and item.prefab ~= nil
        and material_days[item.prefab] ~= nil
        and item.components ~= nil
        and item.components.stackable ~= nil
end

local function TryCopyItem(item)
    local old_size = item.components.stackable:StackSize()
    local copy = SpawnPrefab(item.prefab)
    if copy == nil then
        return false
    end

    if copy.components.stackable ~= nil then
        copy.components.stackable:SetStackSize(1)
    end

    local leftover = item.components.stackable:Put(copy)
    if leftover ~= nil then
        leftover:Remove()
    end

    return item.components.stackable:StackSize() > old_size
end

-- Returns elapsed in-game days since the last call, using TheWorld.state.cycles.
local function GetElapsedGameDays(inst)
    local current_cycles = TheWorld.state.cycles or 0
    local last_cycles = inst._wx78_revolution_stacksize_copy_last_cycles or current_cycles
    inst._wx78_revolution_stacksize_copy_last_cycles = current_cycles

    if current_cycles < last_cycles then
        return 0
    end

    local elapsed_days = current_cycles - last_cycles
    if elapsed_days <= 0 then
        return 0
    end

    return elapsed_days
end

-- Collect all copyable items from the scanner container in the given inventory slot.
local function CollectContainerItems(container_item, material_days)
    if container_item == nil
        or container_item.prefab ~= "wx78_inventorycontainer"
        or container_item.components == nil
        or container_item.components.container == nil
    then
        return {}
    end

    local result = {}
    local cont = container_item.components.container
    for cslot = 1, cont.numslots do
        local citem = cont:GetItemInSlot(cslot)
        if IsCopyable(citem, material_days) then
            table.insert(result, { item = citem, container_slot = cslot })
        end
    end
    return result
end

local function TickCopy(inst)
    local count = GetStacksizeCount(inst)
    if count <= 0 or inst.components.inventory == nil then
        inst._wx78_revolution_stacksize_copy_progress = {}
        return
    end

    local times = ScrapWire.GetScrapWireTimes(inst)
    local material_days = CopyMaterials.GetCopyMaterialDays()
    if next(material_days) == nil then
        return
    end

    local progress = inst._wx78_revolution_stacksize_copy_progress
    if progress == nil then
        progress = {}
        inst._wx78_revolution_stacksize_copy_progress = progress
    end

    local elapsed = GetElapsedGameDays(inst)
    if elapsed <= 0 then
        return
    end

    local numslots = inst.components.inventory:GetNumSlots()
    local first_slot = math.max(1, numslots - count + 1)
    local active_keys = {}

    for slot = first_slot, numslots do
        local container_item = inst.components.inventory:GetItemInSlot(slot)
        if container_item ~= nil and container_item.prefab == "wx78_inventorycontainer" then
            local container_items = CollectContainerItems(container_item, material_days)
            for _, entry in ipairs(container_items) do
                local citem = entry.item
                local cslot = entry.container_slot
                local key = tostring(slot) .. ":c" .. tostring(cslot) .. ":" .. citem.prefab
                active_keys[key] = true
                progress[key] = (progress[key] or 0) + elapsed
                local required = material_days[citem.prefab] / times
                if progress[key] >= required then
                    if TryCopyItem(citem) then
                        progress[key] = progress[key] - required
                    else
                        progress[key] = required
                    end
                end
            end
        end
    end

    for key in pairs(progress) do
        if not active_keys[key] then
            progress[key] = nil
        end
    end
end

AddPrefabPostInit("wx78", function(inst)
    if not TheWorld.ismastersim then
        return
    end

    inst._wx78_revolution_stacksize_copy_progress = {}
    inst._wx78_revolution_stacksize_copy_last_cycles = TheWorld.state.cycles or 0

    local _OnSave = inst.OnSave
    inst.OnSave = function(inst, data, ...)
        if _OnSave ~= nil then
            _OnSave(inst, data, ...)
        end
        if inst._wx78_revolution_stacksize_copy_progress ~= nil then
            data._wx78_revolution_stacksize_copy_progress = inst._wx78_revolution_stacksize_copy_progress
        end
        if inst._wx78_revolution_stacksize_copy_last_cycles ~= nil then
            data._wx78_revolution_stacksize_copy_last_cycles = inst._wx78_revolution_stacksize_copy_last_cycles
        end
    end

    local _OnLoad = inst.OnLoad
    inst.OnLoad = function(inst, data, ...)
        if _OnLoad ~= nil then
            _OnLoad(inst, data, ...)
        end
        if data ~= nil then
            if data._wx78_revolution_stacksize_copy_progress ~= nil then
                inst._wx78_revolution_stacksize_copy_progress = data._wx78_revolution_stacksize_copy_progress
            end
            if data._wx78_revolution_stacksize_copy_last_cycles ~= nil then
                inst._wx78_revolution_stacksize_copy_last_cycles = data._wx78_revolution_stacksize_copy_last_cycles
            end
        end
    end

    inst:DoPeriodicTask(COPY_TICK_SECONDS, TickCopy, COPY_TICK_SECONDS)
end)
