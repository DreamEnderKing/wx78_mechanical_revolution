if TheNet ~= nil and TheNet:IsDedicated() then
    return
end

local ImageButton = require("widgets/imagebutton")
local Widget = require("widgets/widget")

local panel_hud = nil
local POS_KEY = "wx78_revolution_material_panel_button_pos_v1"
local DEFAULT_X = -56
local DEFAULT_Y = 660
local DRAG_THRESHOLD_SQ = 25

local pos_x = DEFAULT_X
local pos_y = DEFAULT_Y
local pos_loaded = false
local pos_loading = false
local pos_touched = false

local function ParseSavedPos(str)
    if type(str) ~= "string" then
        return nil, nil
    end
    local sx, sy = string.match(str, "^%s*([%-%d%.]+)%s*,%s*([%-%d%.]+)%s*$")
    return tonumber(sx), tonumber(sy)
end

local function SaveButtonPosition(x, y)
    pos_x = x
    pos_y = y
    pos_touched = true
    if TheSim ~= nil then
        TheSim:SetPersistentString(POS_KEY, string.format("%.2f,%.2f", x, y), false)
    end
end

local function EnsureButtonPositionLoaded()
    if pos_loaded or pos_loading or TheSim == nil then
        return
    end
    pos_loading = true
    TheSim:GetPersistentString(POS_KEY, function(success, data)
        if not pos_touched and success and data ~= nil and data ~= "" then
            local x, y = ParseSavedPos(data)
            if x ~= nil and y ~= nil then
                pos_x = x
                pos_y = y
            end
        end
        pos_loaded = true
        pos_loading = false
        if panel_hud ~= nil and panel_hud.wx78_revolution_material_button ~= nil then
            panel_hud.wx78_revolution_material_button:SetPosition(pos_x, pos_y, 0)
        end
    end)
end

local function CanShow(player)
    return player ~= nil
        and player.prefab == "wx78"
        and player._wx78_revolution_material_nets ~= nil
end

local function EnsurePanel(hud)
    if hud == nil or hud.wx78_revolution_material_panel ~= nil then
        return
    end
    if hud.controls == nil then
        return
    end

    local root = hud.controls:AddChild(Widget("wx78_revolution_material_panel_root"))
    root:SetScaleMode(SCALEMODE_PROPORTIONAL)
    root:SetHAnchor(ANCHOR_MIDDLE)
    root:SetVAnchor(ANCHOR_MIDDLE)
    hud.wx78_revolution_material_panel_root = root

    local Panel = require("widgets/wx78_revolution_material_panel")
    hud.wx78_revolution_material_panel = root:AddChild(Panel())
    hud.wx78_revolution_material_panel:SetPosition(0, 0, 0)
    hud.wx78_revolution_material_panel:Hide()
end

local function TogglePanel()
    local hud = panel_hud
    if hud == nil then
        return
    end
    EnsurePanel(hud)
    local panel = hud.wx78_revolution_material_panel
    if panel == nil then
        return
    end
    if not CanShow(ThePlayer) then
        panel:Hide()
        return
    end

    panel:SetOwner(ThePlayer)
    if panel.shown then
        panel:Hide()
    else
        panel:MoveToFront()
        panel:Show()
        panel:Refresh()
    end
end

local function EnsureButton(hud)
    if hud == nil or hud.wx78_revolution_material_button ~= nil then
        return
    end
    if hud.controls == nil or hud.controls.bottomright_root == nil then
        return
    end

    EnsureButtonPositionLoaded()

    local atlas, tex = "images/avatars.xml", "avatar_wx78.tex"
    if GetCharacterAvatarTextureLocation ~= nil then
        atlas, tex = GetCharacterAvatarTextureLocation("wx78")
    end

    local btn = hud.controls.bottomright_root:AddChild(ImageButton(atlas, tex))
    btn.move_on_click = false
    btn.scale_on_focus = false
    btn:SetPosition(pos_x, pos_y, 0)
    btn:SetScale(0.8)
    btn:SetTooltip("机械革命")

    btn._wx78_revolution_dragging = false
    btn._wx78_revolution_moved = false

    btn:SetOnDown(function()
        local mouse = TheInput:GetScreenPosition()
        local pos = btn:GetPosition()
        btn._wx78_revolution_dragging = true
        btn._wx78_revolution_moved = false
        btn._wx78_revolution_start_mouse_x = mouse.x
        btn._wx78_revolution_start_mouse_y = mouse.y
        btn._wx78_revolution_start_x = pos.x
        btn._wx78_revolution_start_y = pos.y
        btn.o_pos = nil
        TheFrontEnd:LockFocus(true)
    end)

    btn:SetWhileDown(function()
        if not btn._wx78_revolution_dragging then
            return
        end
        local mouse = TheInput:GetScreenPosition()
        if mouse == nil then
            return
        end
        local dx = mouse.x - (btn._wx78_revolution_start_mouse_x or mouse.x)
        local dy = mouse.y - (btn._wx78_revolution_start_mouse_y or mouse.y)
        if not btn._wx78_revolution_moved and dx * dx + dy * dy <= DRAG_THRESHOLD_SQ then
            return
        end
        btn._wx78_revolution_moved = true
        btn:SetPosition((btn._wx78_revolution_start_x or 0) + dx, (btn._wx78_revolution_start_y or 0) + dy, 0)
    end)

    btn:SetOnClick(function()
        local moved = btn._wx78_revolution_moved
        if moved then
            local pos = btn:GetPosition()
            SaveButtonPosition(pos.x, pos.y)
        end
        btn._wx78_revolution_dragging = false
        btn._wx78_revolution_moved = false
        TheFrontEnd:LockFocus(false)
        if not moved then
            TogglePanel()
        end
    end)

    local old_lose_focus = btn.OnLoseFocus
    btn.OnLoseFocus = function(self, ...)
        if btn._wx78_revolution_dragging and btn._wx78_revolution_moved then
            local pos = btn:GetPosition()
            SaveButtonPosition(pos.x, pos.y)
        end
        btn._wx78_revolution_dragging = false
        btn._wx78_revolution_moved = false
        TheFrontEnd:LockFocus(false)
        if old_lose_focus ~= nil then
            return old_lose_focus(self, ...)
        end
    end

    btn:MoveToFront()
    hud.wx78_revolution_material_button = btn
end

AddClassPostConstruct("screens/playerhud", function(self)
    panel_hud = self
    self.wx78_revolution_material_panel = nil
    self.wx78_revolution_material_panel_root = nil

    local old_on_update = self.OnUpdate
    self.OnUpdate = function(hud, dt)
        old_on_update(hud, dt)
        EnsureButton(hud)
        EnsurePanel(hud)

        if hud.wx78_revolution_material_button ~= nil then
            if CanShow(ThePlayer) then
                hud.wx78_revolution_material_button:Show()
            else
                hud.wx78_revolution_material_button:Hide()
            end
        end

        if hud.wx78_revolution_material_panel ~= nil and hud.wx78_revolution_material_panel.shown then
            if CanShow(ThePlayer) then
                hud.wx78_revolution_material_panel:SetOwner(ThePlayer)
            else
                hud.wx78_revolution_material_panel:Hide()
            end
        end
    end

    self.inst:ListenForEvent("onremove", function()
        if panel_hud == self then
            panel_hud = nil
        end
    end)
end)
