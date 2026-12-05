# R267候选：原地尾刀与前进掩护条件分离

2026-12-05。仍属NATIVE-SIDE-RESOURCE／NATIVE-RESOURCE-QUALIFICATION，沿用[局部重写规范](BOT_REWRITE_POLICY.md)，不将同一资源职责按英雄或小兵另算问题。本次收拢的是`QualifyLaneCreepApproach`内“掩护是否必要”的准入职责，不增加接兵或发令入口。

## 首断与证据边界

R265/9121176119/387f44b，9:47.53 WK在普通Defend、IDLE且无队列，已有`last-hit-window`，实际资源planner写`lastHit=shot`，最终`shot=melee-no-screen`；9:48附近近战最终由非英雄收。此前R234关键刀接管与R237完整资格已实际部署，近兵未转攻击仍在R265/R266复现。R266的16次关键刀真实释放说明不能将所有漏兵归为API未执行；其近兵候选也不是这一条门的全部复现。

旧适配器在计算当前位置已可攻击之前，对近战的lane-last-hit、lane-setup、lane-native-reentry一律要求750内存在己方兵。它把“有己兵掩护才前进”的条件用于零位移尾刀，甚至抢在完整伤害/控制模型之前否决。已确认旧生产在新回归的“a stationary fully qualified last hit must not require an allied creep screen”断言失败。测试中的完整安全与预测输入是显式夹具，不冒称恢复了9:47.53的全部历史安全图；修正后该实战帧仍可能被其它合法风险门拒绝。

## 最小完整职责契约

* 仅在原`lane-last-hit`、边路近战核心、目标可见有效且当前字面攻击点距自身≤原in-range容差1、目标已在原物理攻击接触范围时，将它判为原地必要刀。
* 这种原地刀不要求附近己方兵。离开当前位置的step、普通setup、原生重入、远距离追兵及辅助规则保持原约束；不借此允许追击或释放仍必要的守塔/恢复职责。
* 原保护动作、血量下限、持续效果、可见/可通/高度/塔、近期未见敌人、两点完整1.6–2.5秒预算，以及原24%／双接触控制15%伤害门均继续执行。没有新阈值、计时器、风险模型或对手/英雄名称例外。
* 仍由原资源planner产shot，原Lane/Roam仲裁及选中执行器复核，沿`IssueLaningAttack`原身份和释放期限。正常原生前摇、已提交必要刀、队列、施法、TP与更高职责不能被覆盖；不恢复旧TeamRoam的第二条边路补刀路。
* 原成对接兵开关关闭时仍不取得新资格。未知输入继续拒绝，回放真值不进入Bot。

## 反证与实战验收

新回归`tests/test_native_side_contact_without_screen.lua`通过实际普通picker、资源planner、完整二维适配器/模型和原攻击Issue，验证无掩护原地刀的只读提案、唯一提交身份与后续必要刀保护；覆盖前进/setup/重入、危险、双人控制、未知风险/弹道/效果、近期未见、不可通、目标隐藏、非致死、先死、攻击恢复、前摇、队列、施法、TP、开关与双路双阵营。配合既有完整选中Roam/接触接管回归，不以新fixture假报实战收益。

下一场保持7010和原固定镜像/负钟4倍/10分钟截停。统计“无己兵且已在物理接触→原预测有必要刀→完整模型允许→实际选中/提交→释放→唯一普通源收入”及各拒因。保留真正危险、需前进和正常等待反例。比较R265/R266各路普通源、核心/辅助归属、经验/净资产、死亡/恢复离线；新门未触发或无同实体结算不算通过。至少两场三合格机会及原15分钟稳定门槛继续适用。

同时更正R265/R266比较遗漏：天地星TeamRoam明确调用CarryFindTarget/SupportFindTarget并直接Attack，己方中路也保留TeamRoam普通兵补刀入口。我方边路排除此旧入口，使用独立资源任务。不能仅凭Lane无Think称双方都是纯原生尾刀；完整机制对照见R234已有结论和更新后的R265/R266比较。

行为`38d1a9d88fd57713317147fb38dcc2fcc0ee9e48`已单独提交推送并精确冻结，尚未实战。58项生产专项、隔离151 Lua入口/474语法/2JS通过，1009份提交文件与受检树逐字节一致，八份他人WIP未变且不加载，无构建。记录`temp_build/r267-contact-screen-r2-check.json`、`-frozen.json`，预备`temp_build/r267-contact-screen-preflight`。原有750范围兵列表查询结果另保留stationaryShotWithoutScreen，既有shot审计写candidate-no-screen，未增加风险/感知查询或第二个执行器。
