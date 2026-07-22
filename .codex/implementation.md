# WX78：机械革命实现细节

版本：1.0.0

本文档用于后续维护。玩家说明见 `docs/manual.md`。

## 硬约束

- 不修改 WX-78 电路槽位数量。
- 不主动 patch `SetMaxCharge`、`WX78_INITIAL_MAXCHARGELEVEL`、`WX78_MAXCHARGELEVEL_SKILL`、`wx78_circuitry_slot_1`。
- 原版 6/7 格技能树逻辑和切世界迁移逻辑交给原版处理。
- 优先修改电路效果、材料效果、配方和技能树校验包装，不碰低层加载和迁移时机。

## 入口文件

`modmain.lua` 按配置导入模块：

- `scripts/prefabs/scanner_container.lua`
- `scripts/prefabs/wx78_scannermodification.lua`
- `scripts/mechanical_revolution/material_items.lua`
- `scripts/mechanical_revolution/material_effects.lua`
- `scripts/mechanical_revolution/material_combat.lua`
- `scripts/mechanical_revolution/material_tech.lua`
- `scripts/mechanical_revolution/material_cooking.lua`
- `scripts/mechanical_revolution/convenience_recipes.lua`
- `scripts/mechanical_revolution/material_panel_ui.lua`
- `scripts/mechanical_revolution/skilltree_enhancement.lua`
- `scripts/mechanical_revolution/circuits/core.lua`
- `scripts/mechanical_revolution/circuits/bee_trinity.lua`
- `scripts/mechanical_revolution/circuits/stacksize_copy.lua`
- `scripts/mechanical_revolution/circuits/clockwork_crafting.lua`

## 材料数据

`scripts/mechanical_revolution/material_defs.lua` 是材料统计核心。

关键派生字段：

- `shadow_level`
- `lunar_level`
- `alignment_bonus_tag`
- `alignment_resist_tag`
- `alignment_damage_mult`
- `alignment_resist_mult`
- `planar_damage`
- `gear_damage_mult_bonus`
- 各类修复比例

暗影度/月亮度是本模组内部值。材料系统不要给 WX-78 添加 `player_shadow_aligned` 或 `player_lunar_aligned`。

## 材料效果

`material_effects.lua` 应用主要被动：

- 防水：`moisture.waterproofnessmodifiers`。
- 位面伤害：`planardamage:AddBonus`。
- 齿轮伤害倍率：`combat.externaldamagemultipliers`。
- 暗影/月亮差值克制：原版 `damagetypebonus` 和 `damagetyperesist`。
- 负面理智光环抗性：`sanity.neg_aura_modifiers`。
- 抗击飞：包装 `PushEvent("knockback")`。
- 材料减伤：包装 `combat:GetAttacked`。
- 电路计数增强：包装 `upgrademoduleowner:GetModuleTypeCount`。

暗影/月亮克制更新时会先移除本 mod 在 `shadow_aligned` 和 `lunar_aligned` 上的旧 modifier，再添加当前方向，避免双向残留。

## 装备修复

修复逻辑拆分在：

- `scripts/mechanical_revolution/equipment_repair.lua`
- `scripts/mechanical_revolution/prefab/equipment_repair_lists.lua`

修复目标优先使用显式 prefab 白名单。标签只能作为稳定后的辅助兼容手段。

## 技能树增强

`skilltree_enhancement.lua` 做两件事：

- 替换 WX-78 暗影/月亮阵营锁的 `lock_open`，移除互斥判断，但保留 Boss 击杀和额外身体前置。
- 包装 `skilltreedata`，只让 WX-78 按原版最大经验映射到 25 技能点。

不要直接修改 `TUNING.SKILL_THRESHOLDS`，否则会影响全部角色。

## 便利配方

`convenience_recipes.lua` 添加：

- `wx78_revolution_papyrus_to_scandata`
- `wx78_revolution_scandata_to_papyrus`
- `wx78_revolution_transistor_to_wagpunk_bits`
- `wx78_revolution_synthesize_gears`

三维合成齿轮中，生命和理智使用原版 `CHARACTER_INGREDIENT`。饱食没有原版角色材料类型，因此通过 `builder:DoBuild` 包装进行校验和扣除。

## 核心电路

`circuits/core.lua` 负责大部分电路增强：

- 加速和搬运重物减速。
- 再消化食物结算。
- 声波移动与伤害。
- 棋圣发条支援和影怪目标兼容。
- 敌对信号弹召唤扫描目标。
- 合唱盒配方和猪人扫描。
- 格挡护甲前减伤。

再消化逻辑：

- 未点 Gamma I：负面食物三维变为 0，正面食物三维翻倍。
- 点亮 `wx78_circuitry_gammabuffs_1`：负面食物三维反转为正面，正面仍翻倍。
- 齿轮被排除，保持原版 WX-78 食用收益。

再消化在每次食物结算时动态检查 Gamma 技能状态，因此洗点后不需要拔插电路。

## 豆增压

`circuits/bee_trinity.lua` 将豆增压定位为后期三维核心：

- 配方改为三个超级三维电路加蜂王浆。
- 保留原版豆增压回血、护盾行为。
- 使用 `upgrademoduleowner:GetModuleTypeCount("bee")`，因此废电线电路计数增强会生效。

## 空间扩展复制

`circuits/stacksize_copy.lua` 会读取最后若干个空间扩展格中的可堆叠物品，并按配置复制。

默认材料表：

- `scripts/mechanical_revolution/prefab/stacksize_copy_materials.lua`

齿轮故意不在默认复制表中，因为扫描仪产齿轮和三维合成齿轮已经提供稳定来源。

## 发条制造

`circuits/clockwork_crafting.lua` 添加：

- `wx78_revolution_clockwork_knight`
- `wx78_revolution_clockwork_bishop`
- `wx78_revolution_clockwork_rook`

要求：

- WX-78 builder tag。
- 已插入棋圣电路。
- 站在远古地皮。
- 原版 `clockworktracker` 仍有容量。

配方直接生成原版发条 prefab。生成后的 `onbuilt` 会设置 WX-78 为 leader，并注册到 `clockworktracker`。

## 测试清单

发版或大改前建议进游戏测试：

- 模组加载无 Lua 报错。
- WX-78 技能树能显示并允许 25 点。
- 暗影/月亮阵营技能能同时点亮。
- 电路槽位仍走原版逻辑。
- 再消化对普通正面食物、普通负面食物、Gamma 负面食物、齿轮分别表现正确。
- 三维合成齿轮正确扣生命、饱食、理智。
- 发条制造配方只在预期条件下出现，生成物会跟随 WX-78。
- 材料面板能显示暗影度/月亮度。
- 装备栏修复在装备栏变化后不报错。
- 空间扩展默认不会复制齿轮。

## 关键提交

- `7758729`：完成初版主体功能。
- `ea5ec62`：添加技能树增强开关。
- `9d9e2c9`：完成再消化 Gamma 行为并改为 1.0.0。
- `7d26ddb`：排除齿轮受再消化影响。
