--[[
    Material removal via the Circuit Extractor (wx78_moduleremover).

    While holding the extractor, clicking a material icon in the panel removes
    it from the embedded pool (1 per click, the whole stack with Shift+Click)
    and returns the item to the inventory (dropped at the feet when full).
    The extractor itself is not consumed and has no durability cost.
]]

local ENABLE = GetModConfigData("material_removal") ~= false

-- The Circuit Extractor is used as the active item (selected in the inventory
-- cursor), not equipped in hands -- same as the vanilla module tray check.
local function IsUsingExtractor(player)
    if player == nil or player.components == nil or player.components.inventory == nil then
        return false
    end

    local item = player.components.inventory:GetActiveItem()
    return item ~= nil and item.components ~= nil and item.components.upgrademoduleremover ~= nil
end

local function DropItemAtFeet(player, item)
    local x, y, z = player.Transform:GetWorldPosition()
    item.Transform:SetPosition(x, y, z)
    if item.components.inventoryitem ~= nil then
        item.components.inventoryitem:OnDropped(true)
    end
end

local function RemoveMaterial(player, prefab, amount)
    if not ENABLE or player == nil or player.components == nil then
        return
    end
    if player.prefab ~= "wx78" or not IsUsingExtractor(player) then
        return
    end

    local materials = player.components.wx78_revolution_materials
    if materials == nil or prefab == nil or not materials:IsKnownMaterial(prefab) then
        return
    end

    amount = amount ~= nil and math.max(math.floor(amount), 1) or 1
    local removed = materials:RemoveMaterial(prefab, amount)
    if removed <= 0 then
        return
    end

    for i = 1, removed do
        local item = SpawnPrefab(prefab)
        if item ~= nil then
            if player.components.inventory ~= nil and not player.components.inventory:IsFull() then
                player.components.inventory:GiveItem(item)
            else
                DropItemAtFeet(player, item)
            end
        end
    end
end

AddModRPCHandler("wx78_revolution", "remove_material", function(player, prefab, amount)
    RemoveMaterial(player, prefab, amount)
end)
