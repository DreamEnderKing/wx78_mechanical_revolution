local Widget = require("widgets/widget")
local Text = require("widgets/text")
local Image = require("widgets/image")
local ImageButton = require("widgets/imagebutton")
local TextButton = require("widgets/textbutton")

local MaterialDefs = require("mechanical_revolution/material_defs")

local PANEL_W = 820
local PANEL_H = 560
local ATTR_ROWS = 24
local ATTR_FONT = 17
local COUNT_FONT = 15

local MATERIAL_TEXT =
{
    rope = "防水，满级 +15%",
    boards = "物理防御与防水，满级 +5% 物理防御、+20% 防水",
    cutstone = "物理防御与抗击飞，满级 +5% 物理防御、+10% 抗击飞",
    marble = "高密度机身，满级 +10% 物理防御、+20% 抗击飞",
    moonrocknugget = "月岩外壳，满级 +10% 物理防御、+10% 疯狂光环抵抗",
    thulecite = "远古结构强化，满级 +10% 物理防御，并启用远古装备修复",
    nightmarefuel = "暗影固定防御，满级 +5 固定防御、+1 暗影度",
    moonglass = "月亮固定防御，满级 +5 固定防御、+1 月亮度",
    horrorfuel = "纯粹暗影固定防御，满级 +10 固定防御、+2 暗影度",
    moonglass_charged = "注能月亮固定防御，满级 +10 固定防御、+2 月亮度",
    purebrilliance = "月亮位面输出，满级 +20 位面伤害、+2 月亮度",
    dreadstone = "暗影位面输出，满级 +20 位面伤害、+2 暗影度",
    beeswax = "防水封蜡，满级 +60% 防水",
    charcoal = "热效率优化，每级减少 2% 烹饪时间",
    twigs = "支撑结构，满级获得防滑",
    trinket_6 = "废电线并联，线性提高电路计数倍率",
    gears = "传动系统，满级额外 +2.0 攻击倍率",
    goldnugget = "科学与炼金接口，阶段性解锁科学、炼金、书籍与威尔逊转化",
    livinglog = "魔法与文明接口，阶段性解锁魔法、天体、远古、暗影/月亮制作",
    redgem = "攻击吸血，满级按造成伤害 5% 回复生命",
    bluegem = "冻结累积，5 级每 10 次攻击冻结，满级每 5 次",
    yellowgem = "吞噬转换，击杀后按目标最大生命 5% 回复饱食",
    orangegem = "光速引擎，满级获得移速与夜视",
    purplegem = "催眠累积，满级每 10 次攻击催眠",
    greengem = "建造优化，满级永久材料减半",
    opalpreciousgem = "虹彩修复核心，解锁暗影/月亮装备自动修复",
    transistor = "电子传输，线性修复电能装备",
}

local function GetDisplayName(prefab)
    local key = string.upper(prefab)
    return STRINGS.NAMES[key] or prefab
end

local function GetItemIcon(prefab)
    local tex = prefab .. ".tex"
    local atlas = GetInventoryItemAtlas ~= nil and (GetInventoryItemAtlas(tex, true) or GetInventoryItemAtlas(tex)) or nil
    return atlas or "images/ui.xml", atlas ~= nil and tex or "blank.tex"
end

local function Round(value, decimals)
    local mult = math.pow(10, decimals or 0)
    return math.floor(value * mult + 0.5) / mult
end

local function Percent(value, decimals)
    return tostring(Round((value or 0) * 100, decimals or 0)) .. "%"
end

local function SignedNumber(value, decimals)
    value = Round(value or 0, decimals or 0)
    return (value >= 0 and "+" or "") .. tostring(value)
end

local TENDENCY_PHYSICAL_DEFENSE = 0.20
local TENDENCY_PLANAR_DEFENSE = 10
local TENDENCY_PLANAR_DAMAGE = 20

-- The polarity tendency's off-side passives (full 5) are applied server-side
-- in polarity.lua; mirror them here so the panel shows the real values.
local function GetTendencyPassives(owner, stats)
    local net = owner ~= nil and owner._wx78_revolution_polarity_net or nil
    if net == nil then
        return nil
    end

    local stored = net:value() or 0
    local effective
    if stored == 1 then
        effective = "shadow"
    elseif stored == 2 then
        effective = "lunar"
    elseif (stats.shadow_level or 0) > (stats.lunar_level or 0) then
        effective = "shadow"
    elseif (stats.lunar_level or 0) > (stats.shadow_level or 0) then
        effective = "lunar"
    end
    if effective == nil then
        return nil
    end

    local off_level = effective == "shadow" and (stats.lunar_level or 0)
        or (stats.shadow_level or 0)
    if off_level < 5 then
        return nil
    end

    return
    {
        physical = TENDENCY_PHYSICAL_DEFENSE,
        planar_defense = TENDENCY_PLANAR_DEFENSE,
        planar_damage = TENDENCY_PLANAR_DAMAGE,
    }
end

-- The tendency physical reduction is a separate multiplier server-side, so the
-- combined reduction is 1 - (1 - absorb) * (1 - extra).
local function CombinePhysicalReduction(absorb, extra)
    return 1 - (1 - math.min(absorb or 0, 0.95)) * (1 - (extra or 0))
end

local function ReadAmount(owner, prefab)
    if owner == nil then
        return 0
    end
    if owner.components ~= nil and owner.components.wx78_revolution_materials ~= nil then
        return owner.components.wx78_revolution_materials:GetAmount(prefab)
    end
    local nets = owner._wx78_revolution_material_nets
    return nets ~= nil and nets[prefab] ~= nil and nets[prefab]:value() or 0
end

local function MakeMaterialReader(owner)
    return {
        GetAmount = function(_, prefab)
            return ReadAmount(owner, prefab)
        end,
    }
end

local function BuildAttributeLines(owner)
    local reader = MakeMaterialReader(owner)
    local stats = MaterialDefs.GetStats(reader)
    local blue = ReadAmount(owner, "bluegem")
    local gold = ReadAmount(owner, "goldnugget")
    local livinglog = ReadAmount(owner, "livinglog")
    local tendency = GetTendencyPassives(owner, stats)

    local lines =
    {
        "防水: " .. Percent(stats.waterproof, 1),
        "物理防御: " .. Percent(CombinePhysicalReduction(stats.physical_absorb, tendency ~= nil and tendency.physical or 0), 1),
        "固定防御: " .. SignedNumber(stats.flat_defense, 1),
        "抗击飞: " .. Percent(stats.knockback_resist, 1),
        "疯狂光环抵抗: " .. Percent(1 - stats.sanity_neg_aura_mult, 1),
        "位面伤害: " .. SignedNumber(stats.planar_damage + (tendency ~= nil and tendency.planar_damage or 0), 1),
        "位面减伤: " .. SignedNumber(tendency ~= nil and tendency.planar_defense or 0, 1),
        "攻击倍率: x" .. tostring(Round(1 + stats.gear_damage_mult_bonus, 2)),
        "废电线强化: x" .. tostring(Round(1 + stats.circuit_count_mult_bonus, 2)),
        "暗影度: " .. tostring(stats.shadow_level or 0) .. "/5",
        "月亮度: " .. tostring(stats.lunar_level or 0) .. "/5",
        "远古装备修复: " .. Percent(stats.ancient_repair_ratio, 0),
        "电能装备修复: " .. Percent(stats.electric_repair_ratio, 0),
        "暗影/月亮修复: " .. (stats.shadow_lunar_repair_unlocked and "已解锁" or "未解锁"),
        "吸血: " .. Percent(0.05 * math.min(ReadAmount(owner, "redgem"), 10) / 10, 1),
        "吞噬: " .. Percent(0.05 * math.min(ReadAmount(owner, "yellowgem"), 10) / 10, 1),
        "冰冻攻击: " .. (blue >= 10 and "每 5 次" or blue >= 5 and "每 10 次" or "未解锁"),
        "催眠攻击: " .. (ReadAmount(owner, "purplegem") >= 5 and "每 10 次" or "未解锁"),
        "光速引擎: " .. (ReadAmount(owner, "orangegem") >= 5 and "已启用" or "未启用"),
        "建造优化: " .. (ReadAmount(owner, "greengem") >= 5 and "材料减半" or "未解锁"),
        "防滑: " .. (ReadAmount(owner, "twigs") >= 10 and "已启用" or "未启用"),
        "烹饪时间: -" .. tostring(Round(math.min(ReadAmount(owner, "charcoal"), 40) * 2, 0)) .. "%",
        "黄金科技: " .. tostring(math.min(gold, 20)) .. "/20",
        "活木科技: " .. tostring(math.min(livinglog, 20)) .. "/20",
    }
    return lines
end

-- The Circuit Extractor is used as the active item, same as the vanilla module
-- tray check.
local function IsUsingExtractorClient()
    if ThePlayer == nil or ThePlayer.replica == nil or ThePlayer.replica.inventory == nil then
        return false
    end
    local item = ThePlayer.replica.inventory:GetActiveItem()
    return item ~= nil
        and item.HasActionComponent ~= nil
        and item:HasActionComponent("upgrademoduleremover")
end

-- Click = remove 1, Shift+Click = remove the whole stack. Only active while
-- holding the Circuit Extractor.
local function ClickMaterial(prefab)
    if ThePlayer == nil
        or ThePlayer._wx78_revolution_material_nets == nil
        or GetModRPC == nil
        or not IsUsingExtractorClient()
    then
        return
    end

    local amount = 1
    if TheInput:IsKeyDown(KEY_SHIFT) then
        local net = ThePlayer._wx78_revolution_material_nets[prefab]
        amount = net ~= nil and net:value() or 0
        if amount <= 0 then
            return
        end
    end

    SendModRPCToServer(GetModRPC("wx78_revolution", "remove_material"), prefab, amount)
end

local MaterialPanel = Class(Widget, function(self)
    Widget._ctor(self, "wx78_revolution_material_panel")

    self.owner = nil
    self.attr_rows = {}
    self.material_rows = {}
    self._refresh_acc = 0

    self.bg = self:AddChild(Image("images/global.xml", "square.tex"))
    self.bg:SetSize(PANEL_W, PANEL_H)
    self.bg:SetTint(0.035, 0.045, 0.055, 0.84)
    self.bg:SetClickable(false)

    self.title = self:AddChild(Text(HEADERFONT, 28, "WX78: 机械革命"))
    self.title:SetPosition(0, PANEL_H * 0.5 - 28)
    self.title:SetColour(0.96, 0.84, 0.46, 1)

    self.left_title = self:AddChild(Text(CHATFONT, 19, "人物属性"))
    self.left_title:SetPosition(-250, PANEL_H * 0.5 - 68)
    self.left_title:SetColour(0.96, 0.84, 0.46, 1)

    self.right_title = self:AddChild(Text(CHATFONT, 19, "材料进度"))
    self.right_title:SetPosition(225, PANEL_H * 0.5 - 68)
    self.right_title:SetColour(0.96, 0.84, 0.46, 1)

    self.close_button = self:AddChild(ImageButton("images/global_redux.xml", "close.tex"))
    self.close_button:SetPosition(PANEL_W * 0.5 - 22, PANEL_H * 0.5 - 22)
    self.close_button:SetScale(0.75)
    self.close_button:SetTooltip("关闭")
    self.close_button:SetOnClick(function()
        self:Hide()
    end)

    self.polarity_button = self:AddChild(TextButton("wx78_revolution_polarity_button"))
    self.polarity_button:SetFont(CHATFONT)
    self.polarity_button:SetTextSize(17)
    self.polarity_button:SetPosition(-375, PANEL_H * 0.5 - 40)
    self.polarity_button:SetTextColour(0.96, 0.84, 0.46, 1)
    self.polarity_button:SetTextFocusColour(1, 1, 1, 1)
    self.polarity_button:SetOnClick(function()
        if GetModRPC ~= nil then
            SendModRPCToServer(GetModRPC("wx78_revolution", "toggle_polarity"))
        end
    end)

    for i = 1, ATTR_ROWS do
        local row = self:AddChild(Text(CHATFONT, ATTR_FONT, ""))
        row:SetPosition(-375, PANEL_H * 0.5 - 100 - (i - 1) * 19)
        row:SetRegionSize(310, 20)
        row:SetHAlign(ANCHOR_LEFT)
        row:SetColour(0.90, 0.90, 0.84, 1)
        self.attr_rows[i] = row
    end

    local cols = 4
    local start_x = 35
    local start_y = PANEL_H * 0.5 - 108
    local step_x = 95
    local step_y = 66
    for i, prefab in ipairs(MaterialDefs.ORDER) do
        local idx = i - 1
        local col = idx % cols
        local row_idx = math.floor(idx / cols)
        local x = start_x + col * step_x
        local y = start_y - row_idx * step_y
        local atlas, tex = GetItemIcon(prefab)

        local icon = self:AddChild(ImageButton(atlas, tex))
        icon:SetPosition(x, y)
        icon:SetScale(0.32)
        icon.scale_on_focus = false
        icon.move_on_click = false
        icon:SetTooltip(GetDisplayName(prefab) .. "\n" .. (MATERIAL_TEXT[prefab] or ""))
        icon:SetOnClick(function()
            ClickMaterial(prefab)
        end)

        local count = self:AddChild(Text(CHATFONT, COUNT_FONT, "0/0"))
        count:SetPosition(x, y - 31)
        count:SetColour(1, 0.96, 0.82, 1)

        self.material_rows[prefab] = { icon = icon, count = count }
    end

    self:Hide()
    self:StartUpdating()
end)

function MaterialPanel:SetOwner(owner)
    self.owner = owner
end

function MaterialPanel:RefreshPolarityButton()
    local btn = self.polarity_button
    if btn == nil then
        return
    end

    local owner = self.owner
    local net = owner ~= nil and owner._wx78_revolution_polarity_net or nil
    if net == nil then
        btn:Hide()
        return
    end
    btn:Show()

    local stored = net:value() or 0
    local stats = MaterialDefs.GetStats(MakeMaterialReader(owner))
    local shadow = stats.shadow_level or 0
    local lunar = stats.lunar_level or 0

    local label
    if stored == 1 then
        label = "倾向: 暗影（点击切换）"
    elseif stored == 2 then
        label = "倾向: 月亮（点击切换）"
    elseif shadow > lunar then
        label = "倾向: 自动(暗影)（点击切换）"
    elseif lunar > shadow then
        label = "倾向: 自动(月亮)（点击切换）"
    else
        label = "倾向: 自动（点击切换）"
    end
    btn:SetText(label)
end

function MaterialPanel:Refresh()
    local lines = BuildAttributeLines(self.owner)
    for i, row in ipairs(self.attr_rows) do
        local line = lines[i]
        row:SetString(line or "")
        if line == nil then
            row:Hide()
        else
            row:Show()
        end
    end

    for _, prefab in ipairs(MaterialDefs.ORDER) do
        local data = self.material_rows[prefab]
        if data ~= nil then
            local amount = ReadAmount(self.owner, prefab)
            local max = MaterialDefs.MATERIALS[prefab].max or 0
            data.count:SetString(tostring(amount) .. "/" .. tostring(max))
            if max > 0 and amount >= max then
                data.count:SetColour(0.48, 1, 0.50, 1)
                data.icon:SetImageNormalColour(0.92, 1, 0.92, 1)
                data.icon:SetImageFocusColour(0.78, 1, 0.78, 1)
            else
                data.count:SetColour(1, 0.96, 0.82, 1)
                data.icon:SetImageNormalColour(1, 1, 1, 1)
                data.icon:SetImageFocusColour(1, 1, 1, 1)
            end
        end
    end

    -- While holding the Circuit Extractor, material icons show "remove" instead
    -- of their passive description.
    local holding_extractor = IsUsingExtractorClient()
    if holding_extractor ~= self._wx78_holding_extractor then
        self._wx78_holding_extractor = holding_extractor
        for prefab, data in pairs(self.material_rows) do
            if holding_extractor then
                data.icon:SetTooltip("拆除 " .. GetDisplayName(prefab))
            else
                data.icon:SetTooltip(GetDisplayName(prefab) .. "\n" .. (MATERIAL_TEXT[prefab] or ""))
            end
        end
    end

    self:RefreshPolarityButton()
end

function MaterialPanel:OnUpdate(dt)
    if not self.shown then
        return
    end
    self._refresh_acc = self._refresh_acc + dt
    if self._refresh_acc >= 0.2 then
        self._refresh_acc = 0
        self:Refresh()
    end
end

return MaterialPanel
