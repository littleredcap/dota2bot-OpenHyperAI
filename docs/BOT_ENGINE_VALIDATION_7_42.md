# 7.42 Bot 引擎边界与实战验收

适用基线：Dota 2 7.42 / build 6997、本地主机、标准规则，不启用 FretBots 或 Buff。本文区分公开参考、本仓库可复现测试和当前客户端实测；三者不得互相替代。

## 技术参考

- [Valve Bot Scripting Wiki](https://developer.valvesoftware.com/wiki/Dota_Bot_Scripting) 是入口，本次网页访问返回 403。已核对本机随客户端安装的 `bots_example/ability_item_usage_lina.lua`、`mode_defend_ally_*.lua`；[SteamTracking 镜像](https://github.com/SteamTracking/GameTracking-Dota2/tree/master/game/dota/scripts/vscripts/bots_example) 方便对照。官方样例的能力回调读取当前模式并另行发出技能指令，因此不能视模式逻辑为唯一指令来源。
- [ModDota Bot API](https://docs.moddota.com/lua_bots/) 列出 `GetActiveMode`、`GetActiveModeDesire`、`GetCurrentActionType`、`NumQueuedActions` 等可观测量。多种 `Action_*` 返回 void；从 Lua 返回不能证明引擎开始或完成了订单。不要把旧文档的调用顺序、默认回退、数值枚举和路径行为当成 6997 上的保证。
- [Valve 问题追踪 #36665](https://github.com/ValveSoftware/Dota2-Gameplay/issues/36665) 有玩家记录普通人机入口未传入部分 Workshop ID、静默退回默认 Bot，本地主机大厅则成功。它不是本专项所有失败的结论；须正向核对双方脚本身份。
- [Ranked Matchmaking AI](https://github.com/adam3q/dota2ai) 和 [Tinkering ABo(u)t](https://github.com/ryndrb/dota2bot) 适合作默认机制叠加与本地主机使用的对照。后者的 README 推荐额外 GPM/XPM 脚本，公平试验不要启用。
- [Dota2-FullOverwrite](https://github.com/Nostrademous/Dota2-FullOverwrite) 展示显式仲裁的参考结构；[VUL-FT](https://github.com/Yewchi/vulft) 展示任务分配并记录全接管下的符点问题。两者只作架构参考，不当作 6997 的兼容性或胜率证明，不直接移植。
- [Clarity](https://github.com/skadistats/clarity) 与 [OpenDota Parser](https://github.com/odota/parser) 用于交叉校验实际事件。录像能证明移动、伤害、库存等结果，通常不能单独证明 Lua 被哪个分支拦下。`m_iBotDebugData` 与已观测的模式对照后才可用，不凭一个数值全局解码。

## 验收：先确认最早断点，再修规则

| 分层 | 必须拿到的证据 | 不足时如何标记 |
|---|---|---|
| 装载 | 路径、双方脚本身份、实际 build、运行 SHA、配置哈希、首个运行/入口标记 | 不计策略样本；仅靠阵容或名字不等于目标回调在跑 |
| 候选与仲裁 | 同一个游戏钟窗口记录可见条件、候选分数、当前模式/分数、回调是否进入，以及阻止原因 | 只推断怀疑分支，不称已证实 |
| 发令与执行 | 一条命令关联模式或回调、目标、队列/当前动作；短窗口后核对动作和位置、读条、库存或命中，标出替换/无进展 | void 返回不算成功；无结果但缺乏抢占证据时不归咎于引擎 |
| 收益、代价 | 相关录像事件、波次与金钱，并计停留、回城、重复 TP、死亡等代价 | 没触发写“未覆盖”；仅一例执行写“实战已执行”，不能声称同类复发已消除 |

优先三个复现窗口，先用现有默认关闭的 `TraceLaneDecisions`；仅在缺失处加默认关闭、按事件或每英雄限频的观测，普通对局不刷屏。测日志前后语义保持一致。只读 Bot 合规可见信息，整张地图的录像只作赛后分析。

1. **Watcher 或类似长停位。** `bots/mode_roam_generic.lua` 的候选当前固定返回 0.86；`tests/test_7_42_combat_transitions.lua` 随后直接调用 `Think()`，没有验证引擎是否选择该模式。运行中分别记录有无安全出口、模式和分数、是否调用移动、短窗口位移及同时发生的攻击/持续施法。只有当记录说明没有获得执行权，才考虑调度；若已发令未移动，查路径、限制状态和重发覆盖，不能继续加分硬抢。保留危险区退出、读条保护及有效站位。
2. **回防 TP。** 从见到压塔到记录候选、选人、发令、读条、落点、落地 15 秒内清线或掩护。注明蓝量、目标塔/可见威胁以及是否改用步行。没有 TP 不等于失败；能安全清线而无有效清线才是守塔断点。
3. **对线补给。** 从请求、真实购买结果、信使出发、交付入包、消耗到恢复及下一波补刀。镜像局须核对队伍和玩家槽，不能仅凭英雄名归属购买或治疗。离线发信使命令不是实战送达。
4. **补刀与团后转化。** 区分能否及时进入攻击范围、合法攻击是否完成、是否命中并收金；团后区分目标没分配、到达太晚、到了但没拆。伤害持续发生不是挂机。只优先处理有净资产损失且在多个决策机会复现的共同根因。

先以原行为 SHA 做短诊断局，不把诊断局混入可比的 25 分钟快测。先在 1× 记录回调/执行链，再检查 4× 上同一种命令类型能否重现；不因不同对局事件不完全相同就断言倍速导致回归。改动后先在同类窗口证实旧版如何失败、新版实际执行，再做正式固定基准，以及不同对手或阵营的单独泛化检查。执行[分阶段评审](BOT_MATCH_RECORDING.md#竞技强度的分层评审)：前中期快测、中期战术专项与完整胜负验收各自判断，单条证据链或离线通过不能替代实战。

## R186新增实际接口边界（build6999）

[9113865972](BOT_MATCH_REGRESSION_9113865972.md)，实载f0e87f8、配置92DBC154…：自体HasModifier、modifier index/name/正duration及自身GetTeam有真实观测；活动Word instance的`GetModifierSourceAbility` lookup为nil，未调用GetCaster或来源GetTeam。66条采样包含5段有观测友方Word和与其它hostile叠加状态，不能按66次独立失败。参考文档列出或proxy实现成功不代表该方法在本build可用；不能把未知所有权当敌伤或安全友疗，也不能从其未调用推断GetCaster本身失败。

共同安全输入已阻止部分Bonds伪strictSafe，但来源缺失让友方治疗的新接近也被保守拒绝，正常经济反例尚未通过。后续先固定公开可得输入/未知降级和成对回退，不以新增猜测API、读回放真值或隐藏caster状态补洞。R186零死仍10分−4353、两路普通源钱确定亏，不能以无Lua异常、字段正确或offline通过验收策略。

R185/R186的原生加速设置和裸变量查询均已发，但无可靠CVar值读回，应排除严格速度可比。下次按本仓库已验证的`help host_timescale`读当前值，计划中的“应确认4x”不能冒充实际确认；在未获值时先修控制核验，再开始可比样本。
