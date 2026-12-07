# 天地星基线对当前版本的兼容性审查

审查日期：2026-12-07。下文保留修复前审查快照；15项后续修复及验证见[修复报告](BOT_TDX_COMPATIBILITY_FIXES_20261207.md)。审查对象是独立分支 `codex/tdx-baseline-7.42`，Bot代码 `748467fc1ea9da1f8daecb71d1a978e79725050f`，文档头 `f166785020515588f3fafaceb7c87d5155ca608e`。本轮只检查，没有迁入OHA英雄、修改运行代码、构建或开启对局。

## 版本和证据

- [Valve官方补丁列表](https://www.dota2.com/datafeed/patchnoteslist?language=english)最新为 **7.42a**；同时检查了[7.42](https://www.dota2.com/datafeed/patchnotes?version=7.42&language=english)和[7.42a](https://www.dota2.com/datafeed/patchnotes?version=7.42a&language=english)补丁数据。天地星自身标签为7.42、2026-11-24，不能仅凭标签判断各项已适配。
- 本机 `steam.inf`：Client/Server **7010**，SourceRevision **11310915**，VersionDate Dec 04 2026。直接从该客户端 `pak01_dir.vpk` 导出151份NPC/商店文本，逐文件校验VPK记录的CRC32，共9,016,237字节。没有用别的版本的GitHub master代替本机数据。
- 全量静态扫描53份英雄脚本的字面技能引用、槽位、加点表、施法调用、参数键、装备名及原生接管开关；人工追查下面列出的候选路径、条件升级和误报。共解析130条英雄记录、2549项技能/装备定义和188个商店条目。这里的静态扫描不等同于53名英雄的完整实战验收。
- 原始证据、解析输出和审查工具在本机 `D:/workspace/OpenHyperAI/temp_build/tdx-version-audit-20261207/`。`game-manifest.json`记录客户端信息、VPK目录摘要及导出文件摘要；`audit-summary.json`记录本轮核对结果。导出游戏数据未加入Git。
- 重新核对全部76份活动Lua的SHA256，均与已推送manifest一致。没有重新运行构建，也没有把旧57项离线测试说成本轮新问题已经通过的测试。

## 15项源码与当前定义明确不匹配

“明确不匹配”指代码与当前定义/升级机制的差异可定位；潜在行为影响仍需针对性运行验证。尤其是缺失KV键，不能仅凭静态数据断言引擎返回值必定为0。

| 编号/优先级 | 位置 | 已核对的差异与影响 | 建议处理 |
| --- | --- | --- | --- |
| T01 / P0 | `BotLib/hero_phantom_assassin.lua:29`；`ability_item_usage_generic.lua:78` | 三份加点表都向槽3 Blur投入4点；当前槽3技能为NOT_LEARNABLE、MaxLevel=1。共用加点器只在可升级时删除队首。两份构筑第4项、一份第2项即遇到该项，后续技能可能一直排在它后面。 | 按当前可学习槽位重做加点序列，同时检查队首无效时的处理；先复现对应等级的升级队列。 |
| T02 / P0 | `BotLib/hero_spectre.lua:29,146,203` | 当前槽2是Shadow Step、槽5是被动Desolate、槽6是无目标Haunt。脚本仍把槽6当单位目标Shadow Step、槽5当Haunt，槽2没有对应施法入口。此外加点表对最多4级的Spectral Dagger安排了5点。技能分派与加点队列均有独立问题。 | 先按当前明确名字绑定Dagger/Shadow Step/Reality/Haunt，再修正加点数量及持续时间状态；不能只互换一个变量。 |
| T03 / P1 | `BotLib/hero_bloodseeker.lua:179,247` | Bloodrage当前为NO_TARGET；代码仍寻找友军并通过UseAbilityOnEntity释放。选友军的前置条件也可能让自用增益错过时机。 | 改为自用无目标决策，去掉旧友军受益模型，再测追击、补刀和打野场景。 |
| T04 / P1 | `BotLib/hero_omniknight.lua:191,729` | Guardian Angel当前为无目标技能，神杖提供全图/建筑等效果；脚本统一按地点施法，并仍以1600等局部范围挑目标。 | 重新核对施法动作和团队覆盖范围，分别检查有无神杖。 |
| T05 / P1 | `BotLib/hero_silencer.lua:204` | Last Word当前为UNIT_TARGET，其定义没有神杖升级标记；脚本只要HasScepter就转成地点施法，沿用旧神杖模型。半径来自天赋也不能自动等同于地点施法。 | 依据当前行为标志、神杖实际升级对象和天赋分别判断；验证有神杖的Last Word出手。 |
| T06 / P1 | `BotLib/hero_bristleback.lua:190,219` | Viscous Nasal Goo当前为单位目标，定义没有旧`radius_scepter`；代码仍用该键做附近敌人扫描，并在有神杖时无目标释放Goo。 | 把Goo单位目标、当前神杖技能及各自范围分开，不再复用旧神杖群体Goo分支。 |
| T07 / P1 | `BotLib/hero_medusa.lua:265` | Gorgon's Grasp当前为MAGICAL，斩杀判断仍传PHYSICAL。其伤害还有每0.2秒结算的字段，现有`nDPS * duration`估算也需单独复核，不能把每次伤害直接当每秒伤害。 | 先修正伤害类型，再按实际结算间隔和命中段数校准估算。 |
| T08 / P1 | `BotLib/hero_arc_warden.lua:200` | Spark Wraith读取`spark_damage`、`activation_delay`，当前定义为`spark_damage_base`、`base_activation_delay`；直接影响代码中的斩杀筛选和预判位置。 | 用当前参数及浮点延迟重做读取，分别验证英雄/分身与不同目标。 |
| T09 / P1 | `BotLib/hero_jakiro.lua:616` | Macropyre读取`path_radius`，当前定义是`path_width`；这个值被直接用于FindAoELocation。 | 先确认宽度在API和找AOE函数中的含义，不能机械改名后把全宽当半径。 |
| T10 / P1 | `BotLib/hero_tidehunter.lua:409` | Anchor Smash读取旧`radius`。当前定义用`additional_range=225`，属于攻击范围之外的额外覆盖；代码据旧值做击杀、多人和距离判断。 | 按当前攻击范围和额外覆盖计算，不把additional_range直接当总半径。 |
| T11 / P1 | `BotLib/hero_sand_king.lua:475` | Epicenter仍读`epicenter_radius`并固定每波增加50。当前键为`epicenter_radius_base=450`、`epicenter_radius_increment=13`。 | 按当前波数、起始半径与增长量计算，核对第1波和末波边界。 |
| T12 / P1 | `BotLib/hero_ogre_magi.lua:850` | Unrefined Fireblast仍读`fireblast_damage`。当前伤害定义为`base_damage=150`加`str_multiplier=1.5`的力量系数。 | 使用当前完整伤害模型，并验证神杖解锁后的控制/击杀选择。 |
| T13 / P1 | `BotLib/hero_dazzle.lua:270`、`hero_nevermore.lua:329`、`hero_zuus.lua:183` | Dazzle把当前20级Nothl Projection冷却天赋当Poison Touch伤害加成；Shadow Fiend把当前15级Feast of Souls回血天赋加到影压伤害；Zeus把当前25级跳跃次数天赋加到伤害。按天赋数组序号取到句柄，并不表示天赋含义仍相同。 | 按当前天赋名字和作用重审计算，移除无关伤害加成；原本已含天赋的API值还要避免重复加成。 |
| T14 / P1 | 31份英雄脚本及通用物品路径 | 31处英雄代码在装备以太透镜后仍设`aetherRange=250`，当前物品`cast_range_bonus=200`；通用物品施法也有同类常量。代码据此扩大距离门槛。 | 读取当前有效加成，并确认GetCastRange是否已经包含相关加成，避免既写旧常量又重复计入。 |
| T15 / P1 | `BotLib/hero_bristleback.lua:47` | 普通出装分支仍购买`item_eternal_shroud`（永世法衣）；当前定义`ItemPurchasable=0`、`IsObsolete=1`。购买队列有等目标成装再推进的逻辑，存在购买失败或等待不前的风险。 | 删除失效购买目标，并验证配件展开、失败处理和后续大件推进；替代装备另按角色和对局选择。 |

## 已确认的Lua接入缺口，另计2类

不把“缺少Lua处理器”直接说成所有英雄都不会使用。原生开关为true时，原生逻辑可能补位；为false时对应Think已被本分支屏蔽。`BuybackUsageThink`确实调用SkillsComplement和ItemUsageComplement，并非因为AbilityUsageThink空函数就整套技能不执行。

1. **7.42新商店物品**：六个新名字未进入该发布版的英雄购买策略，也无对应Lua使用处理器。其中`item_ristuls_devotion`为被动；其余五件Bloodslinger、Caduceus、Berserker's Sabatons、Skypiercer、Star Forge均有主动/切换。应先核对实际使用目的，再按英雄恢复购买策略和主动处理；不建议一口气塞进所有出装。
2. **中立与战斗号角**：当前四阶中立池中有13个带主动行为的物品，在该发布版找不到Lua处理器：`item_ash_legion_shield`、`item_brick`、`item_crippling_crossbow`、`item_idol_of_screeauk`、`item_jidi_pollen_bag`、`item_kobold_cup`、`item_mana_draught`、`item_metamorphic_mandible`、`item_polliwog_charm`、`item_red_ledger`、`item_riftshadow_prism`、`item_seeds_of_serenity`、`item_stonefeather_satchel`。普通/大型战斗号角`item_horn_of_battle`、`item_horn_of_battle_greater`同样缺处理器。持有后是否实际使用，要按原生物品开关分别验证；拾取、制作和团队使用时机也未完成验收。

## 保持待核或暂缓的项目

- **新机制**：Dazzle Through the Realm、Pugna神杖重施法/多路Life Drain、Death Prophet重做升级等尚无本分支完整验证。默认购买暂缓是主动保留的边界，不能把它们算成已适配，也不能据此直接恢复购买。
- **Chaos Knight新先天Armageddon**：Lua只显式处理Q/W/R，未看到新冲锋决策。但该英雄`bDeafaultAbility=true`，保留原生技能处理，不能据Lua缺入口就断言整局不使用，需要实际原生覆盖证据。
- **神杖/天赋动态施法类型**：Lich神杖Gaze、Lion群羊、Luna神杖Eclipse、Tidehunter神杖Gush等，基础KV可能只列基础行为，升级后会动态变化。本轮未将这些自动扫描候选计入错误数。
- **中立制作及地图目标**：未发现这76份Lua中的新制作决策入口，但是否由客户端/原生补足尚未证实。`aba_site.lua`中的旧Roshan坐标也没有充分调用证据，不能单凭旧常量宣布Bot跑错肉山坑。Wisdom、地图通道、拉野点和新目标安排仍需单独逐调用路径检查。
- **其它天赋偏好和强度**：53份已有名称/槽位扫描，本轮重点定位了T13这类含义变化造成的计算错误；不宣称已重新评价所有天赋的最优选择或所有升级技能。

## 已排除的典型误报

- 火枪引用`zuus_thundergods_wrath`，实际是在查询己方Zeus队友，不是火枪找不到自己的技能。
- 圣堂刺客引用`templar_assassin_self_trap`，实际对象是陷阱召唤物，不是英雄默认槽位。
- 通用魔晶代码不是给全英雄无条件购入：`hasBuyShard`初始true，只有购买计划走到魔晶配件时才置false。已移除默认购买条目的英雄不会因为这个分支自动绕过暂缓策略。
- `item_*_outfit`、`item_broken_satanic`、旅行鞋2级、Dagon5级等不能仅凭商店列表缺项判成无效；有虚拟装备展开和升级配方。已确认的无效默认目标是T15，不把注册表或聊天名中的每个旧名字都算作故障。

## 建议先后顺序

先处理P0加点队列与技能错绑，再处理施法类型、伤害类型和50码射程偏差，然后清理失效购买和旧参数键。之后再按当前固定阵容的实际需求接入新机制与装备。当前固定五英雄没有被T01/T02覆盖，不能把修好其它英雄的兼容问题直接等同于上下路补刀改善。

本轮结果是待修清单。76份运行文件保持原样；没有客户端验证，不能保证修正后已经改善实战。
