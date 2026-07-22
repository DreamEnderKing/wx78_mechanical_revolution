local CopyMaterials = require("mechanical_revolution/prefab/stacksize_copy_materials")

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
        and not item.components.stackable:IsFull()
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

local function TickCopy(inst)
    local count = GetStacksizeCount(inst)
    if count <= 0 or inst.components.inventory == nil then
        inst._wx78_revolution_stacksize_copy_progress = {}
        return
    end

    local material_days = CopyMaterials.GetCopyMaterialDays()
    if next(material_days) == nil then
        return
    end

    local progress = inst._wx78_revolution_stacksize_copy_progress
    if progress == nil then
        progress = {}
        inst._wx78_revolution_stacksize_copy_progress = progress
    end

    local numslots = inst.components.inventory:GetNumSlots()
    local first_slot = math.max(1, numslots - count + 1)
    local active_keys = {}

    for slot = first_slot, numslots do
        local item = inst.components.inventory:GetItemInSlot(slot)
        if IsCopyable(item, material_days) then
            local key = tostring(slot) .. ":" .. item.prefab
            active_keys[key] = true
            progress[key] = (progress[key] or 0) + COPY_TICK_SECONDS / TUNING.TOTAL_DAY_TIME
            if progress[key] >= material_days[item.prefab] then
                if TryCopyItem(item) then
                    progress[key] = progress[key] - material_days[item.prefab]
                else
                    progress[key] = material_days[item.prefab]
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
    inst:DoPeriodicTask(COPY_TICK_SECONDS, TickCopy, COPY_TICK_SECONDS)
end)
