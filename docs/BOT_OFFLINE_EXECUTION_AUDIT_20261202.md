# 离线执行链审计：发令后没有兑现动作（2026-12-02）

第 1–9 节保留最初只排查阶段的证据；用户随后授权修复，第 10 节记录修复与第二轮离线复审。重点是移动、攻击、施法与模式交接的执行可靠性。未启动对局或运行构建；当前没有证据把所有边路损失归到一个根因，也没有完成这些修复的实战验收。

用户要求再次审查后的进展见[第三轮执行链复审](BOT_OFFLINE_EXECUTION_REVIEW_20261202.md)。它更新第 10 节中 E18、E20–E23、E28 的部分未关闭状态，不将旧报告的待验证结论冒充当前已经验收。

## 1. 版本、范围与主要结论

- 审计 HEAD：`f953c97ead8754b1db70be5272d68a2d5bad2656`；最近行为提交：`3af7112b46c72ddf7e7435dffe5fad3d32db350a`。文档提交不作行为版本。
- 本轮未运行客户端。历史证据的客户端是 7.42/build 6999，不把历史版本记录当成本轮重新实测接口。
- 他人未提交的 `bots/BotLib/hero_warlock.lua`、`tests/test_7_42_ability_parameters.lua` 保留；不将其工作树内容归作已实战版本。动作普查另在 HEAD 内容上复算。
- HEAD 的文本普查识别 184 个 Lua 文件、1,378 处动作 API 调用，其中 `Action_ClearActions` 85 处、`Action_MoveToLocation` 167 处、`Action_AttackUnit` 65 处。含不同英雄、召唤物和条件分支；**这是调用位置数量，不是可达入口、运行次数或 bug 数**。不把经济、聊天等 `ActionImmediate_*` 当作移动取消者。
- 已得到三类优先处理的活动代码证据：**旧任务取消权限缺口、共享队列索引错误、Roam 同一次回调连续执行两个动作处理器**。十个取消入口归并为一个权限问题，不拆成十个根因。
- 另发现一处确定的休眠函数错误、若干生命周期风险和引擎待验证项。下面共列 **28 个审计项**，它们不是 28 个已证实的实战故障。

原基线离线反例见 [历史审计脚本](evidence/EXECUTION_AUDIT_20261202.lua)，在 `f953c97` 的 Lua 5.1.5 执行通过 36 项诊断断言。修复后不再要求这些错误成立，当前回归入口为 `tests/test_action_execution_contract.lua`。它们直接截取并调用生产函数，以显式 API 边界替身记录调用；**不模拟引擎、不证明实际回调顺序、寻路、动画或任何历史停滞的唯一原因**。

## 2. 先说明“未兑现”在哪一层

一次行为至少分为：候选选中 → 最终资格通过 → 实际调用动作 API → 动作/队列保持或合法抢占 → 位移、攻击释放或施法启动 → 命中/结算。

`Action_*` 的调用通常返回 `void`，正常返回不能当引擎执行成功回执。`MOVE → IDLE` 可以是正常到点；攻击目标句柄、RUN 动画、排队数或脚本 receipt 也各自不能证明任务正在推进。取消者要区分显式 Clear、后续新动作、原生模式接管、控制效果、目标失效和正常完成。

可查的 API 定义说明 Clear 会清动作栈并回到 idle，移动、攻击和施法接口分别接受相应目标类型；没有提供“这次命令已到达/命中”的成功返回值。[ModDota Bot API 定义](https://docs.moddota.com/lua_bots/)

## 3. 旧任务能取消后来动作：十个具体入口，一类根因

以下 E01–E10 均已用真实取消函数离线重放：保留旧任务标志 → 通过现有入口提交新移动 → 调旧取消函数 → 实际调用 `Action_ClearActions`。新移动的身份记录仍在，说明取消路径没有参加该身份交接。

这些反例证明**函数边界不阻止这种干扰**，不表示每场必有该交错，也不证明取消在真实场景下一定不该发生。尤其 OnEnd 的实际时序仍须记录；需要合法的高优先级撤退时，仍必须允许抢占。

| 项 | 入口与位置 | 现有依据／缺口 | 影响与修复方向 |
| --- | --- | --- | --- |
| E01 | `mode_farm_generic.lua:146`，`CancelFarmOrder` | 只有 `issuedFarmOrder` 布尔；直接 Clear，无当前动作身份校验 | Farm Think/OnEnd 可以清后来接近动作；统一交接与取消权限，不逐处加冷却。 |
| E02 | `FunLib/aba_push.lua:1261`，`CancelPushOrder` | `_ohaIssuedPushOrder` 加可行动保护；无法区分后来同类型移动 | 推塔取消可能影响施法接近／后撤；在原职责内提交、取消使用同一身份。TS 源同时维护。 |
| E03 | `mode_rune_generic.lua:115`，`CancelBountyMove` | `issuedBountySpot` 是符点，不是引擎动作身份 | 旧抢符任务失效不能直接证明当前移动仍属它。 |
| E04 | `mode_rune_generic.lua:146`，`CancelRiverMove` | 仅 `issuedRiverMove` 布尔 | 同 E03，合并进 Rune 生命周期。 |
| E05 | `mode_rune_generic.lua:151`，`CancelWisdomMove` | 检查旧时间字段是否存在及施法保护，不验证该动作来源 | 同 E03；过期任务元数据与实际取消权应分开。 |
| E06 | `mode_team_roam_generic.lua:64`，`CancelRescueOrder` | 有旧救援目标就 Clear，目标清理又是另一条件 | 救援任务结束可能取消后来移动；目标元数据不是取消权。 |
| E07 | `FunLib/override_generic/mode_attack_generic.lua:35`，`CancelCombatOrder` | `issuedCombatOrder` 不随所有外部动作交接失效 | 自定义 Attack 模式与英雄技能接近存在同类边界缺口；此 override 不代表镜像五英雄都使用它。 |
| E08 | `FunLib/aba_defend.lua:1846`，`OnEnd` | 旧 `ohaIssuedOuterHold == lane`，加施法保护后 Clear | 同一路名不能证明当前移动还是原守塔令；需核 OnEnd 与新令真实顺序。TS 源同时维护。 |
| E09 | `FunLib/jmz_func.lua:3827`，`RunSideLaneCreepDrag` | 留存的勾兵点超时或失效时直接 Clear | 两阶段勾兵中间可能有后来动作；应只结束自己的假攻击／拉回步骤。 |
| E10 | `FunLib/jmz_func.lua:2958`，`HoldLaningAttack` | 目标有效就 Clear，未验证当前攻击是否来自这次尾刀 | “等血线”不应无条件清后来任务；尾刀提交、等待、释放与终止需要同一身份。 |

另有 `CancelFocusOrder`、Lane 的 `laneShot/contactShot`、`side-fallback-danger`、`hold-tower` 等 Clear 路径。部分会比对目标或动作类型，但仍不是完整提交身份。列入同一族排查，不宣称都已复现。

### E11：现有移动身份约束的覆盖缺口

`FunLib/lane_move_owner.lua:14–32` 只知道走过自己 Submit 的移动。新移动若由共享 helper 或其他模式直接发出，旧身份不会自动失效。离线已复现“Submit(A) → 直接 Move(B) → Cancel(A) 仍为 true 并 Clear”。

`3af7112` 解决的是已迁移主 Lane 与 WK/DK/SS 技能接近之间的旧记录误清；没有宣称全局动作仲裁。不能以本审计抹掉已有修复，也不能将局部身份模块包装成全局已经安全。修复前先列全所有会与本职责交错的发令／取消入口，收进**最小完整职责**，并停用被替代执行路。

### E12：同类型／同目标不等于同一动作

`mode_laning_generic.lua:977/1019/1029/1227/1576/1642` 等分支还按攻击目标、MOVE 类型或旧勾兵状态清动作；`mode_team_roam_generic.lua:343` 按相同 focus 目标取消。后来移动可能服务于同一个敌人，故只比较目标并不能排除技能接近被旧任务取消。静态风险，尚未逐个证明真实交错。应纳入 E01–E11 同一边界，不加第二套平行动作锁。

## 4. 队列与同回调派发

| 项 | 位置与证据 | 判断／处理方向 |
| --- | --- | --- |
| E13 | `FunLib/utils.lua:1222/2256`；TS `utils.ts:663/2055`：两个循环均读 `1..N` | 零基队列首项为 0，现有循环漏 0、访问 N。离线单项队列已证；R188 日志另有 `GetQueuedActionType(0)` 返回实际动作的正例。引擎对越界究竟返回 nil、NONE 或抛错本轮未实测；三种边界替身分别导致误判忙、漏保护、回调错误，不能任取一种叫实战原因。后续一次性修正两个共享接口及 TS 源。 |
| E14 | `mode_roam_generic.lua:969`，`GeneralReactToStackedDebuff` | 调 `NumActionTypeInQueue` 缺 bot 参数，且 `not count <= 2` 会拿布尔与数字比较，离线两步均复现。**全仓只找到定义，无当前调用者**，不能拿它解释 R187；后续删除死代码或连调用契约一起修，不能凭“修了一个 bug”算收益。 |
| E15 | `mode_roam_generic.lua:111/217–225/793` | `GetDesireHelper` 选 Tango 后提前返回，旧 general 标志未刷新；Think 连调 Individual、General，前者的 return 只退出自身。真实选择函数＋真实 Think＋真实两处理器已重放“吃树 → 残留出泉 AttackMove”。这是同一回调内可证的连续发令。应让一个经过仲裁的分支拥有本次执行，并在同一决策快照上选行为；不能仅添一个施法状态检测赌引擎即时更新。 |
| E16 | `FunLib/jmz_func.lua:7068`，`SetQueuePtToINT` | 无条件 Clear(false)，然后排魂戒／切鞋。多数调用者随后排技能，清旧移动可能正是预期接手；但 helper 自身不表达任务优先级和抢占原因。查调用方保护，不全面禁止 Clear，也不把函数名“切鞋”误认无动作副作用。 |
| E17 | `jmz_func.lua:101/117` 与 `ability_item_usage_generic.lua:1008` | 任意非空队列可同时阻止模式、技能、道具重审。保护正常组合技是必要的；若队首过期、被卡或无效，尚缺统一的进展／过期终止合同。引擎是否会自行移除各类无效队首须实测，不能离线宣称已有死锁。 |

E13 的活跃 `IsBotThinkingMeaningfulAction` 消费者包括 Farm、Roam、Defend、Push、Ward、Outpost、SecretShop、SideShop 八类；不少消费者前面还有 `CanNotUseAction`，正常非空队列可能先被保护，故实际触达错误循环的机会必须核调用路径。`NumActionTypeInQueue` 的当前唯一查得引用在 E14 的休眠函数内，不把它说成当前普遍触发。

## 5. 已提交之后的生命周期风险

| 项 | 位置与机制 | 本轮结论／后续证伪方法 |
| --- | --- | --- |
| E18 | `utils.lua:2231/2256` 将 RUN、攻击、施法动画或缓存结果视作 meaningful | 有动画／队列不等于有进展；卡住的 RUN 可能使消费者不断提前返回。静态风险。核旧订单距目标变化与动画，不为了促进行动打断正常前摇。 |
| E19 | Lane `1218`；Push `1280/1292/1304/1375/1419` 等只因 `GetAttackTarget()==目标` 不重发 | 一次攻击结束／中断后句柄可能仍留存。守塔已有 `IssueTowerDefenseAttack` 的有限防重发逻辑，不代表其他入口同样覆盖。查 action、释放时间、目标与真实攻击过程，再统一生命周期；禁止每帧盲重发。 |
| E20 | `jmz_func.lua:10492` 的 0.5 秒接近点复用；Lane `:71` 的 0.65 秒 stance 复用 | 同目标／同 MOVE 或点没变就视作原步骤仍有效，未完整比对提交身份和进展。可能复用已经被覆盖的旧阶段。部分安全重审仍存在，不能说整段完全不检查。 |
| E21 | `jmz_func.lua:2934` 在 Attack API 前记尾刀目标／时间；Lane `:286` 在 Submit 前执行 `onQualified` | 元数据提前表示“本次接手”，API 异常或无效调用可留下计划状态。`lane_move_owner` 已是 API 正常返回后记身份，属于正常反例。需要区分 selected/submitted/started/released，并把异常／否决终态闭合。 |
| E22 | `jmz_func.lua:10087/10108` 的预报控制占位 | `NoteFightDisable` 在技能真正释放前登记；未见与本次订单取消关联的撤销，队友可据此延后控制。离线证实未发技能也可产生等待，且会在 `delay+0.22` 到期，**不是永久挂机**。预报本身有价值，需保留预报与真实前摇／弹道的区别及撤销条件。 |
| E23 | `aba_global_overrides.lua:312/322` 对 `Action_UseAbility`／Push 包装 | nil／hidden 能在进入原生 API 前被拒绝并正常返回 nil；而原生动作本身也无成功返回值。属于现有保护＋观测缺口，不是证明合法技能被错拒。需记录包装层拒绝，分清脚本调用和原生调用；不能套到未包装的所有 Queue/Entity/Location 接口。 |
| E24 | `jmz_func.lua:87`，`HasQueuedAction` 对 `bot ~= GetBot()` 返回 false | 对其他单位／克隆的判断并不等价于其队列为空。镜像五英雄的自身调用未因此被证实失效；跨单位 helper／召唤物迁移时需明确语义，不随意删此限制。 |
| E25 | `utils.lua:2183/2222` 的 GetSafeDestination／MoveBotSafely 与各处 IsLocationPassable | 找不到点可返回当前位置，随后仍提交 Move；点可走也不证明整条路径、碰撞或动态树障碍可通过。需要标记“原地安全等待／无路”，再判断实际路径进展。不能用换 MoveDirectly 作为通用修复。 |
| E26 | R187 反复短 Move；外部 dotaservice 短距离记载 | 是引擎终点容差／局部导航的候选假设，未被本轮实测。R188 有 68/93 单位移动成功，R187 也有 150 单位移动不成功；不存在已证的统一 100/128/250 阈值。禁止据旧社区记录改固定距离门。 |
| E27 | `lane_creep_execution_trace.lua:10` 等追踪限制 | 只在游戏前 150 秒注册部分主 Lane 移动，位置采样有间隔、仅包部分回调且受原期限限制；无全部 Attack/Cast/Clear 的身份链。可定位回调内变化，回调之间变化仍未知。扩观测时按单 actor／单订单／短窗有界记录，不全局高频刷日志。 |
| E28 | `ability_item_usage_generic.lua:985–1001/1052` | `SetUseItem` 对错误 unit 目标类型可不调用动作；上层仍可能记录道具已选及后续元数据。合法现有调用是否会传错未证。应有“拒绝／已提交”状态，实际扣蓝、CD、效果另作执行证据，不以选中道具替代使用。 |

根缠绕、眩晕、缴械、必要施法／TP 保护、正常等血线、正常短段到点都可能导致无位移；这些是反例条件，不能自动列为 bug。单次技能造成多跳伤害也不等于多次下令。

## 6. 上游继承还是本分支引入

以下根据本地完整 Git 历史的 blame，而非作者姓名猜测当前远端最新代码：

| 机制 | 历史证据 | 归属边界 |
| --- | --- | --- |
| meaningful 队列 `1..N` | `854276d0`，2025-09-17；计数函数更早见 `f9a6fc36/50dfb6cb`，2024 年 | 已存在于继承的上游历史；本轮未宣称上游最新 HEAD 仍未修。TS 源也有同样索引。 |
| Roam 两处理器连调 | `aa918ffd`，2024-09-17；Tango 分支可追溯至 `854276d0` | 上游继承结构；当前分支保留。 |
| 休眠 `GeneralReactToStackedDebuff` 错调用 | `50dfb6cb`，2024-09-21 | 上游历史错误，但当前无调用者。 |
| Farm 布尔取消器 | `06c6eaa1`，2026-11-27 | 本分支后续修改；不能都推给上游。 |
| Bounty 旧符点清动作 | `ff7b8a25`，2026-11-26；后来增加 Suspend | 本分支后续修改。 |
| 预报控制占位 | `51f9e14d/0a2d0216`，2026-11-27/28 | 本分支后续修改；目前为需验证的有界风险。 |

## 7. 外部资料：可用结论与不可外推部分

检索日期 2026-12-02。只将开发者自己的接口定义、项目记录和原始 issue 作为技术证据。GitHub issue 位于 Valve 仓库，并不表示 Valve 已确认或修复其内容；自动 stale/关闭也不表示问题已修。

1. **官方入口**：[Valve Bot Scripting](https://developer.valvesoftware.com/wiki/Dota_Bot_Scripting)。本轮正文与 raw 入口均无法通过检索工具读取，不能声称已完整核对官网。另读取本机保留的客户端 `bots_example/ability_item_usage_lina.lua`：示例在使用能力时先保护 IsUsingAbility，选定动作后立即结束该决策函数。示例不提供完整引擎时序保证。
2. **API 定义**：[ModDota Lua Bots](https://docs.moddota.com/lua_bots/)。确认动作签名、void 返回、Clear 语义及分开的普通／Queue／Push 接口；不能从定义推出每次调用必成功、固定取消距离或回调全序。
3. **旧短距线索**：[TimZaman/dotaservice NOTES](https://github.com/TimZaman/dotaservice/blob/master/NOTES.md)。项目维护记录称短距离 MoveToLocation 存在量化；与本项目现有短距成功样本不构成统一阈值结论，只保留为待区分假设。
4. **寻路问题报告**：[Valve #35470](https://github.com/ValveSoftware/Dota2-Gameplay/issues/35470)。原报告描述英雄／信使在树障碍前卡住。提示需核障碍与导航，但没有证明我们的场景就是同一个引擎 bug。
5. **移动与施法互扰报告**：[Valve #31789](https://github.com/ValveSoftware/Dota2-Gameplay/issues/31789)。描述玩家持续方向移动且碰障碍时技能使用受影响；输入机制不同，不能直接套到 Bot Action API。
6. **不同 API 的 Vector 问题**：[Valve #29189](https://github.com/ValveSoftware/Dota2-Gameplay/issues/29189)。涉及自定义游戏 `MoveToPositionAggressive/vectorws`；不是当前 Bot `Action_MoveToLocation`。不能照抄该帖改 ExecuteOrderFromTable。
7. **Bot API 兼容性汇总**：[Valve #23152](https://github.com/ValveSoftware/Dota2-Gameplay/issues/23152)。含新英雄原生模式／能力类型等开发者报告；属旧补丁背景，不能用来解释本镜像五英雄的全部问题，也不贸然调用已报告危险的 GetAvoidanceZones。
8. **上游同类症状**：[OHA #104](https://github.com/forest0xia/dota2bot-OpenHyperAI/issues/104)、[OHA #120](https://github.com/forest0xia/dota2bot-OpenHyperAI/issues/120)。有绕圈、停位、不工作报告；贡献者提出模式切换振荡的解释。这是排查方向，不是我们已证的唯一原因，仍需实测当前 desire／执行来源／取消链。

## 8. 修复分组与验收：避免继续堆补丁

按 [止补丁与局部重写规范](BOT_REWRITE_POLICY.md)，已经有代码反例证明多入口共享动作而没有共同取消权限；该职责应冻结局部补丁，先写唯一合同。**本节为最初审计建议；后续授权实施记录见第 10 节。**

### A. 先修确定的基础契约

- 队列读统一为经当前客户端确认的 `[0,N)`，未知／越界不伪作正常动作。修 Lua 与 TS，不跑构建。补单项、多项、空队列、缺 getter 和异常返回的真实消费者用例；E14 休眠代码不混作收益改进。
- Roam 一个决策快照、一个被选执行分支。处理函数要明确报告“未处理／已提交／保护等待／拒绝”，上层按结果结束；清掉上一种行为的残留选择。保留合法逃生抢占与正常吃树。

### B. 重写最小完整的执行所有权职责

首个范围应覆盖**会交错的边路资源移动、技能接近，以及能结束它们的共享取消／交接入口**，而非一次重写所有英雄与战术。取消必须依据当前同一提交身份或明确的高优先级抢占；目标／动作类型／旧布尔不再独立授予 Clear 权。后续再按清晰的边界迁移守塔／推塔，不让两套执行器同时发令。

合同至少包含：actor、任务与命令编号、来源／优先级、目标、原期限、允许抢占的原因、正常完成与失效终态、施法／TP／攻击释放保护，以及订单被替换后元数据如何释放。普通提交、Queue 组合、Push 紧急动作各自有明确权限。**不采用全局“同帧只准一条 API”粗禁令**，它会破坏合法组合；由同一执行者一次提交明确的动作序列。

### C. 用最小窗口定位尚不明的引擎／交接问题

先重放 R187 WK `0:40.83–0:45.47` 和 `1:35–1:47`，并保留 R188 短 Move 到点后收刀的正常反例。单个 actor 的提交、实际替换／Clear 来源、回调前后状态、原队列、位置、当前前摇／受控状态必须能相互关联。若没有脚本替换、没有控制而仍不进展，再安排独立客户端微实验区分目标容差、碰撞与寻路。**本轮仅离线审计，未开展客户端实验。**

离线通过只能关闭代码契约反例；历史长停位与经济收益仍待实战验证。不用“无错误日志／订单很多／到达小段终点”替代真正释放、收钱、存活及边路源波收入。暂不新增任何风险阈值、英雄特判、无限重试、自动延长任务或无所有权的兜底 Move。

## 9. 证据与可复算性

- 固定审计脚本：`docs/evidence/EXECUTION_AUDIT_20261202.lua`；运行：`lua5.1 docs/evidence/EXECUTION_AUDIT_20261202.lua`，从仓库根目录执行。它针对本页基线重放，后续修复应把反例转成新的正确行为回归，不保留“必须存在 bug”的 CI 门槛。
- 工作证据：`temp_build/execution-audit-20261202/` 下的动作调用位置 JSON、HEAD 复算计数、9 段 blame 和实际 Lua 输出。调用普查是文本扫描，有可达性限制；具体结论以上文真实函数复核为准。
- 本轮未运行完整 Bot 回归，因为未修改行为；执行了针对本问题的 36 条离线诊断断言。未编译 Bot、未开新局、未把对局循环恢复为 active。
- 当前 R190 仍是提前中止、完整复盘待补的旧状态；本页不是新的单局报告，也不替代 R190 的全死亡／全 actions 停位审计。

## 10. 修复及第二轮离线复审

状态：确定代码缺陷已实施修复并通过离线回归；未实战验收。行为提交 `64654f4`（Unify action cancellation ownership and fix queue and Roam dispatch）。未恢复对局循环，也未改变比赛目标或 R190 的归档状态。唯一合同见 [ACTION-OWNER](BOT_REWRITE_ACTION_EXECUTION_OWNER.md)。

### 10.1 已实施内容

1. **共同提交身份与取消权限**：在已有 API 适配层下观察普通、Queue、Push 的实际调用。旧 Farm／Push／Rune／救援／集火／旧 TeamRoam／Tormentor／自定义 Attack／Defend／勾兵／尾刀及 Lane 清理只能取消自己仍持有的提交；未迁移的直接 Lua API 调用也会使旧权限失效。既有 Lane owner 归并为兼容入口，不增加第二个执行器。
2. **队列索引**：两个共享接口和对应 TS 源均从 `1..N` 改为 `0..N-1`，覆盖空、单项和多项队列。原正常组合技不拆散。
3. **Roam 单次执行选择**：GetDesireHelper 明确选中 Individual 或 General；Think 只运行选中者。覆盖 Tango 后残留出泉状态的反例，并验证下一轮正常 General 仍会执行。无调用者的损坏函数删除，单独列明，不计收益。
4. **提交元数据**：尾刀 API 正常调用并获得身份后才发布尾刀目标与时限；nil/hidden 技能在既有过滤器提前拒绝时不取得新身份。调用异常、nil-bearing 返回、actor 隔离及重复安装有回归。

### 10.2 第二轮复审找到并补齐的遗漏

| 复审发现 | 首个失败点 | 已实施处理与正常对照 |
| --- | --- | --- |
| Defend 共享 hold/contest/attack helper 也发动作 | 只包装直接发令会漏掉实际守塔动作，OnEnd 无法正常结束自己订单 | helper 前后身份发生变化才接手；没有发令的 handled 返回不接手他人订单。保留守塔与 TP 回归。 |
| Opening.Walk 可返回 true 但不发令 | Rune 将未变化的当前身份认成新抢符订单 | 比较调用前后身份，只保存实际新提交。 |
| 旧 TeamRoam／Tormentor.OnEnd 还按攻击目标清理 | 残留目标不表示当前动作仍是自己的攻击 | 保存对应真实订单，取消精确身份。掉落物移动保留独立来源，不被旧作战职责认领。 |
| 外塔停位及战斗停止追击读取残留 AttackTarget | MOVE 同样可能留存该目标，随后被 Clear | 新鲜停止攻击决定额外要求当前实际 ATTACK；保留真实停止追击对照。 |
| 战斗接近 0.5 秒缓存复用旧移动 | 其订单已被新动作覆盖，缓存仍返回 handled 而不再发令 | 只有自己仍持有的提交才复用；新动作覆盖后重新执行本次原有选择，元数据在实际调用后更新。保留同一订单不盲重发的对照。 |

再次扫描生产 Lua 的所有 Clear 位置、普通／Queue／Push 方法、上述取消器及旧布尔／目标路径。当前仓库使用的这三类动作方法均在观察器后缀清单内；这只核对已有调用方法覆盖，不代表未来新 API 自动覆盖。剩余 Clear 包含英雄组合技准备、明确的新鲜紧急撤退、当前施法中止、原生攻击时机判断及注释；不能因存在 Clear 就认作旧任务误清。观察器不阻止有意的新鲜接手，也不把未提交候选当作动作。

### 10.3 原审计 28 项的关闭边界

| 原项 | 当前结论 |
| --- | --- |
| E01–E11 | 共同身份与取消权限已落地，11 类真实取消消费者有正常取消／新订单保护对照；历史比赛是否实际发生及收益仍待实战。十个旧取消入口仍只算一类根因。 |
| E12 | Lane shot/contact、focus／legacy TeamRoam、Tormentor 及守位的相关脚本取消路径补齐；同模式原生引擎接管仍不可由 Lua 身份穷尽观察。 |
| E13–E15 | 两个零基循环修复；休眠坏函数删除；Roam 互斥派发修复。仅 E13/E15 属活动代码修复，不能把 E14 当作当前对局收益。 |
| E16 | 切鞋／魂戒的合法 Clear＋Queue 保留；无证据统一禁止。 |
| E17–E18 | 非空队列及动画是否无进展仍需运行态证据；未新增强行超时清队列的看门狗，以免打断正常施法。 |
| E19 | 其他入口仅按攻击目标句柄防重发的生命周期风险仍未完整证明或迁移；不能宣称所有攻击停顿已解决。 |
| E20 | 战斗接近缓存已补身份；Lane stance 等其他缓存与原生动作进展关系仍需逐项实证。 |
| E21 | 尾刀提前发布提交元数据已修；Lane 的 onQualified 仍是规划状态回调，尚非整个提交事务的异常回滚合同。 |
| E22 | 控制预报在真实释放前的有界占位仍保留；未用猜测的原生施法回执替换预测，需区分取消、前摇与实际效果后再收归其完整职责。 |
| E23 | 观察边界在现有过滤器下，提前拒绝不产生身份；未扩为所有技能／道具拒绝原因日志。 |
| E24 | 跨单位 HasQueuedAction 语义不改；自身镜像五英雄没有已证失败样本。 |
| E25–E26 | 寻路／原地点／短距引擎容差仍待区分测试；不改固定距离门、不换 MoveDirectly 绕过。 |
| E27 | 新增全体已有 Lua 动作方法的提交身份，无新增全局高频日志；旧执行追踪的采样和原生动作盲区仍在。 |
| E28 | 道具选中却因错误目标类型未调用的风险仍无合法现有调用反例；未将上层选中等同于效果。 |

以上仍有未关闭风险，**不是 28 项全部已修，更不是历史边路落后已经解决**。下次运行态验证应先追一个 actor、一个订单的身份→后续提交/Clear→实际位移/释放→源波收益；若无新 Lua 提交却停住，再区分原生接管、控制、导航和正常完成。

### 10.4 隔离验证与保留他人改动

- 从审计 HEAD 导出干净候选，只覆盖本轮 36 个行为／TS／回归文件；他人未提交的术士与参数测试使用 HEAD 内容。当前两文件原工作树哈希保持不变，未混入本轮行为候选或提交。
- Lua 5.1.5 `npm run check:offline`：418 个文件语法、103 组 Lua 回归和 2 组 JS 日志测试通过。新动作合同回归 **93 项断言**；既有 Lane handoff **72 项**通过；`git diff --check` 通过。未运行构建、未开游戏、未产生新比赛或经济验收结果。
- 回归使用真实生产适配器与取消消费者，API 替身不模拟导航、动画或历史回调全序。TS 与生成 Lua 同步手工修改，未通过构建重新生成。
- 本地可复算证据：`temp_build/execution-audit-20261202/fix-candidate.json`（基线、覆盖文件与哈希）、`clean-final-offline.log`／`clean-final-exit.txt`、`post-fix-clear-review.json`。这些是忽略的工作证据；提交的长期正确行为回归位于 `tests/test_action_execution_contract.lua`。

后续状态：此后完成[第三轮复审](BOT_OFFLINE_EXECUTION_REVIEW_20261202.md)和[九轮循环修复及最终复审](BOT_OFFLINE_EXECUTION_LOOP_20261202.md)，当前行为 `eca09dc`。本篇计数及未关闭项保留为当时快照；最新离线结果与仍需引擎证据的边界以循环报告为准，尚无实战收益验收。
