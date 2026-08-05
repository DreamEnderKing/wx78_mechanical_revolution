--[[
    Chat commands:
      /wx78revolution reload             - force-refresh all event-driven passives
      /wx78revolution cheat little|more|super
                                           little: small starter module set
                                           more:   big module set (+ orange gems)
                                           super:  fill every material slot
]]

local MaterialDefs = require("mechanical_revolution/material_defs")

local BEE_TRINITY_ENABLED = GetModConfigData("bee_trinity_circuit") ~= false

local CHEAT_LITTLE =
{
    "wx78module_maxhealth",   -- 小血量
    "wx78module_maxsanity1",  -- 小理智
    "wx78module_maxhunger1",  -- 小饱腹
    "wx78module_light2",      -- 超级照明
    "wx78module_music",       -- 合唱盒
    "wx78module_digestion",   -- 再消化
}

-- With the Beanbooster trinity switch on, the big three stat chips are merged
-- into the Beanbooster, so give it instead of the three separate chips.
local CHEAT_MORE_ITEMS = BEE_TRINITY_ENABLED and
{
    "wx78module_bee",         -- 豆增压（合并三维）
    "wx78module_movespeed2",  -- 超级加速
    "wx78module_music",       -- 合唱盒
    "wx78module_spin",        -- 旋转周期
    "wx78module_digestion",   -- 再消化
}
or
{
    "wx78module_maxhealth2",  -- 大血量
    "wx78module_maxsanity",   -- 大理智
    "wx78module_maxhunger",   -- 大饱腹
    "wx78module_movespeed2",  -- 超级加速
    "wx78module_music",       -- 合唱盒
    "wx78module_spin",        -- 旋转周期
    "wx78module_digestion",   -- 再消化
}

local function GiveItemOrDrop(player, item)
    if player.components.inventory ~= nil and not player.components.inventory:IsFull() then
        player.components.inventory:GiveItem(item)
        return
    end

    local x, y, z = player.Transform:GetWorldPosition()
    item.Transform:SetPosition(x, y, z)
    if item.components.inventoryitem ~= nil then
        item.components.inventoryitem:OnDropped(true)
    end
end

local function GiveItems(player, prefabs)
    if player == nil or player.components == nil or player.components.inventory == nil then
        return
    end

    for _, prefab in ipairs(prefabs) do
        local item = SpawnPrefab(prefab)
        if item ~= nil then
            GiveItemOrDrop(player, item)
        end
    end
end

local function FillMaterial(player, prefab)
    if player == nil or player.components == nil then
        return
    end

    local materials = player.components.wx78_revolution_materials
    local def = materials ~= nil and MaterialDefs.MATERIALS[prefab] or nil
    if def ~= nil then
        materials:AddMaterial(prefab, def.max)
    end
end

local function FillAllMaterials(player)
    if player == nil or player.components == nil then
        return
    end

    local materials = player.components.wx78_revolution_materials
    if materials == nil then
        return
    end
    for prefab, def in pairs(MaterialDefs.MATERIALS) do
        materials:AddMaterial(prefab, def.max)
    end
end

-- Force-refresh: re-trigger every event-driven passive (materials passives,
-- tech unlock, polarity, scrap wire, bee trinity, clone mirror) and re-run the
-- module activation refresh (digestion food mod, scrap attribute/thermal,
-- chess sync).
local function RefreshPlayer(player)
    if player == nil or player.components == nil then
        return
    end

    if player.components.wx78_revolution_materials ~= nil then
        player.components.wx78_revolution_materials:SyncNetVars()
    end
    player:PushEvent("wx78_revolution_materials_changed")
    if player.components.upgrademoduleowner ~= nil then
        player.components.upgrademoduleowner:UpdateActivatedModules()
    end
end

print("[WX78Revolution] commands.lua loaded, registering wx78revolution command")

AddUserCommand("wx78revolution", {
    prettyname = "WX78 Revolution",
    desc = "WX78 Revolution: /wx78revolution reload, /wx78revolution cheat little|more|super",
    permission = COMMAND_PERMISSION.USER,
    slash = true,
    usermenu = false,
    servermenu = false,
    params = { "subcommand", "tier" },
    paramsoptional = { false, true },
    vote = false,
    serverfn = function(params, caller)
        local ok, err = pcall(function()
            local sub = params ~= nil and params.subcommand or nil
            print("[WX78Revolution] command run: sub=" .. tostring(sub)
                .. " tier=" .. tostring(params ~= nil and params.tier or nil)
                .. " caller=" .. tostring(caller ~= nil and (caller.prefab or caller.userid) or "nil"))
            if sub == "reload" then
                RefreshPlayer(caller)
            elseif sub == "cheat" then
                local tier = params.tier
                print("[WX78Revolution] cheat tier=" .. tostring(tier))
                if tier == "little" then
                    GiveItems(caller, CHEAT_LITTLE)
                elseif tier == "more" then
                    GiveItems(caller, CHEAT_MORE_ITEMS)
                    -- 超级照明 -> fill the orange gem slot (lightspeed engine).
                    FillMaterial(caller, "orangegem")
                elseif tier == "super" then
                    FillAllMaterials(caller)
                end
            end
        end)
        if not ok then
            print("[WX78Revolution] command error: " .. tostring(err))
            print(debug.traceback())
        end
    end,
})
