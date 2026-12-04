# 空线的去向与赏金拾取重写

## R231后当前对线政策：常规赏金由合格辅助承担

用户明确要求常规赏金交辅助，核心保留就近等例外。R231的WK9:07.77起控符确实在9:09.47给五人各52金，不能写成白跑；问题是对线核心返线途中仍作为常规采集人参与路程成本竞争。共享分配旧反例：同一确认符，核心701码、合格辅助1500码，核心仅加两秒成本，仍能获选；核心身边没有兵不代表没有返线职责。

`a4da4b5115d2a997789f63d6b8f0991b6b119b35`在原`CanAssignBountyTrip`收归对线期职责准入，不加第二分配器/执行器。常规远行只有原有合格辅助可获选；辅助仍要通过CanLeaveLane、波次归属、安全路线、状态与任务保护。核心只保留**确认可用且375码内**的既有就近范围，或原有625码以内、可明确赢过单个可见敌人且低伤无控的快速争符资格。375/625均沿用既有范围，不另设新战术距离。对线期所有人真实尾刀保护先于例外；接近后新增尾刀或角色改变，Think重新分配后不能发旧Move。

没有合格辅助也不自动让远处核心顶上；可能放弃一枚符，必须和核心普通兵源/经验及全队收益共同实测。R231当时辅助是否可出动尚未完整证明，不能把新政策说成必然让辅助拿到同一枚260金。原开局分工、河道水/强化符与阶段外分配不迁移。

真实生产回归三种核心角色旧红新绿，覆盖辅助不能离线、仅选中辅助发令、核心就近、投票后新尾刀、预刷不派核心侦察、对线期/阶段外的原安全快速争符，以及Think新角色重审。新测试曾在未重新竞价后直接调用Think，预刷例也误用阶段外时间并碰到中路强化符窗口；修正夹具后重新在干净旧代码确认核心701码反例，不将夹具失败算Bot错误。

最终隔离121组Lua／442语法／2JS通过，八份他人工作排除，无构建；冻结`eight-r30-bounty-role`的476份源码/测试/工具与最终受检树逐字节一致。限定复审无新职责绕过；实际拾取、漏兵、辅助离线与安全代价仍待实战。用户当前不开局，R232尚未开始，稳定15分批次0。

## 辅助塔后与经验：先保留正常反例

用户建议核心离线时辅助在敌技能/普攻不可有效触及处留经验，不应一律退塔后。现有shared support资格允许independent-safe，不因缺核心直接强退；但塔分支无其它工作后仍会选择塔后300，尚缺经验职责的统一收益核查。[R231补证](BOT_MATCH_REGRESSION_9117516269.md)9:00.67–9:10.67小Y原地却总经验2363→2399，其中9:06.67一笔28XP事件位置与自身完全一致；这种停位不能算零贡献，也不能为消灭静止画面强迫前出。

下一项只对真正超出经验接触、存在自身安全可行站位/路径且不影响必要动作的窗口立项，复用shared actor评估；已能安全拿经验、没有合格消耗/尾刀机会时允许站住。敌人走近、技能实际可达及蓝量、路径控制、非英雄伤害、退路和核心是否能及时掩护仍分别核。不固定按塔锚，也不因只看到一个敌人就强行上前。经验站位行为尚未实施，不能把赏金修复当作这一职责已完成。

## 先把 41 个漏兵的“人在哪里”查明

范围为 R101–105，3:00–10:00 的 41 个「兵死前的采样中，两名本路搭档都不在附近」可定位漏兵，见 [五局复盘](BOT_FIVE_MATCH_AUDIT_R101_R105.md)。每个兵对应两名队友，合计 82 个位置样本，而不是 82 次离线。用回放的最近采样位置，距泉水约 1150 内算「泉水区」；此前 55 秒内活着进过泉水区但当前在外算「近期离开泉水区」，并不能单凭位置判断回泉目的或当前行动。其余位置不归因，直接查日志和伤害链。

| 局 | 双人不在的可定位漏兵 | 泉水区位置样本 | 近期离开泉水区 | 其他位置 |
|---|---:|---:|---:|---:|
| 101 | 4 | 1 | 1 | 6 |
| 102 | 11 | 1 | 0 | 21 |
| 103 | 3 | 1 | 1 | 4 |
| 104 | 7 | 4 | 3 | 7 |
| 105 | 16 | 5 | 19 | 8 |
| 合计 | 41 | 12 | 24 | 46 |

### 已定位、不能混着修的三个入口

1. **异路轮转抽空原线，和回家不是一回事。** R102 7:52.83，血量正常的骷髅王和小 Y 都因 `post-fight-cover` 从下路 TP 上一塔。上一塔在分工日志中确有清线和掩护需求，小 Y 落地后打到三只敌兵（补旗手），骷髅王则补一只远程兵，不是“两个都白跑”。但下路从 8:09.83 到 8:48.80 有八个可定位漏兵落在这次离线及返程，两名对位敌人当时回放采样均满血。现有 `ShouldKeepLaningWave` 让紧急目标绕过源兵线检查，且只是逐人判断，没有在选择后重新计算源线是否仍有一人能接。录像证明必须比较两边代价，不证明这次上路一定不值得救。验收时保留紧急守塔可覆盖源线的反例，也测常规防守由一人去、另一人留下或明确交接的情况。
2. **R105: two fountain resets, different causes.** The first TP was ordered around 5:53 at roughly 61% (Wraith King) / 51% (Shadow Shaman). At 7:06.6 both were healthy again (891/980 and 824/830). In roughly eight seconds Wraith King took 594 recorded damage (582 from Dragon Knight and Warlock, 12 from creeps), including 116 Breath, frequent attacks, and spell follow-up. He ate Tango and used Wand at 7:12.67/7:12.90, but was down to 270/980 by 7:14.6 and 182/980 before 7:26. At that point Shadow Shaman was still 643/830 and was subsequently chased to 94/830 by 7:38.6. The 7:27.27 enemy Ether Shock hit Radiant's **top** duo, not these two. On top, Radiant pressured the enemy Shadow Shaman to 144/860, but enemy Wraith King took only 126 damage in the same 7:26–7:39 window and remained at 693/1130. Track whether pushing a support off wave converts to protected farm/denies, not just chase damage.
3. **站在己方塔侧也可能离交汇点太远。** R102 4:32.27、5:03.23 两只上路远程兵漏掉时，龙骑和术士都活着，血量约 79%–100%，距兵约 1426–1540，没有回泉证据。这是预测交汇点和接线站位的独立分支，不记为紧急保命或补刀手速问题。R101 早期三个下路样本一人 57%–62%、另一人 35%–55%，敌人约 83%–100%，两人都没进泉水区，也不能全用“回家太多”解释。

## 边路需要重写的职责，不再加回家血线

将同一路两人（和实际能接手的队友）纳入一个「下一波谁能安全接到」决定，而不是各自决定 TP 后才发现没人。每个时点用可见/近期观测推断兵线交汇、实际接线 ETA、近处威胁及已承诺动作；计划写清谁接、什么时候接、另一人的轮转收益、原线损失，以及谁可以临时接手。正常只承诺一名续线人；源线无人但目的很紧急时保留出动并记录理由，双方都危险时不强留。状态恶化应追溯到交战前，比较安全后撤、拆开站位、协助脱身与续接，不把回泉统计直接当错误。先重放 R102 双 TP 与 R105 不对称受伤这两类场景，再决定最小可迁移入口；未把猜测直接落成全局行为。

## 赏金：收掉连续发令的旧分支

R101 与 R105 两次近点 12 连发来自同一入口。旧状态把“引擎没有显示正在拾取”解释为可再次发令，所以即使仍站同一地点也会以约 0.75 秒间隔重复。替换成一段执行流程：发一次 → 已见引擎动作则等待 → 没见动作只允许再试一次 → 四秒没证据就释放任务，该英雄暂时不占这一个点。符消失只是状态变化，不假称我方拾取；战争迷雾得到“未知”不能重开次数。开局和其他类型符不动。验收要看实际金币/拾取与解除占用的时间，尤其检查以前约十秒后才兑现的两次是否会被过早放弃；不把请求变少当成拿符变多。第 106 局继续暂停。

## R105 fountain restock follow-up

- R102's observed emergency tower rotation is not classified as a defect or a target for suppression. The cost in missed bottom creeps is descriptive only.
- R105 5:57.63: Radiant Shadow Shaman received a shared Tango. At 5:58 the purchase decision logged "already-supplied"; inventory snapshots show the temporary charge move into the backpack, then disappear around 6:38 without use. Both bottom couriers had no health regen cargo in the critical window. When damage arrived, logs show no safe tower, unavailable/busy courier, or unsafe route; we did not relax those delivery rules. At 7:38.57 the second gift arrived in the backpack and was not used before the next reset.
- Now a temporary shared charge does not block a durable purchase while already at fountain. If necessary, move just that shared charge to a free backpack slot first; keep scroll and build budgets, existing durable stock, and the no-wait behavior. When it is quiet on the lane, prepare already-carried health regen in a usable slot without treating that move as an engine-confirmed heal. Preserve combat inventory and do not use an unsafe courier route to compensate.
- Offline acceptance: exact last-main-slot and already-backpacked gift cases, no-slot and existing-durable-stock controls, and quiet-vs-exposed activation. Live acceptance: observed purchase receipt and normal Tango in main at departure, then real item cast/heal before the next damage window. Report side-lane wave time, repeat fountain trips, and courier losses separately. R106 remains paused.
