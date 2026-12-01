# 边路辅助入场：冻结补丁与共享资格契约

故障编号：`SUPPORT-ADVANCE`。依据 [局部重写规范](BOT_REWRITE_POLICY.md)，R176、R178 两场可比局重复破坏“辅助前出时自身安全且掩护可兑现”的承诺，冻结此职责的阈值补丁，进入最小职责重写。尚未实施、未验收。泉水返线修复是独立职责，不能算本故障已修。

## 已证首断点与缺证

- R176／9113445262／`c6c7279`：305.23 `screen-return`；307.67 术士领先返线龙骑约907，术士距敌双人约745/1027，龙骑约1652/1932；309.60首锤，313.90死亡。
- R178／9113525437／`5d782a2`：364.30 `screen-return` →364.67 `side-wave-reentry` →366.73 `side-pressure-step`。龙骑实际向己塔退位，模式仍1；367.67术士距敌双人约575/700，龙骑约1205/1275；371.63首锤，377.63死亡。

首个可证代码断点：`GetSideLaneReturnScreen` 将以核心为主体评估的 `GetSideLaneReturnPoint(partner)` 直接授予辅助；辅助自己的路径、接触窗口、退路与掩护未统一复核。随后返线、施压入口又各自批准前进。核心有候选点、同屏、满血或估计即将到场，均不能单独证明辅助的安全。

两次骨兵伤害合计200/255，仅证明后续损失；现有导出缺召唤物轨迹及当帧可见性。首门没有原始目标点、感知集合和交易子分支回执，不能倒填骨兵可见、具体被漏算的单位或某一伤害预测值。

## 最小完整契约与边界

以 **support actor** 的起点、状态、动作时间为主体，共享一次资格判断：到点期间存在可实际兑现的搭档掩护，或能独立完成安全换血；同时审路径、终点、离开所需时间及可见英雄控制/伤害、非英雄威胁。搭档的真实向己塔位移、离场、失能须参与判断，不能只看 `IsRetreating`。

覆盖辅助的 `screen-return`、自身 `side-wave-reentry`（含共用返线执行分支）、`pressure-step` 及其中 `GetRangedLaneTrade(step=true)`；GetDesire 与 Retreat 的返线消费者使用同一资格。核心返线点仅供候选；只有原 Lane 入口执行 Move，不新增平行发令者。

## 下一步输入与反例

仅记录既有计算结果：来源、support起点/目标点/路径、搭档实测位移与可行动状态、感知单位及新鲜度、可见威胁、资格拒绝原因、实际指令与首个有效动作。按上述两窗回放，补反例：核心安全但辅助路径危险；搭档仍模式1却退位；可见召唤物导致危险；缺样本不得当零风险。保留原有真实安全消耗、核心补刀、独立安全换血、紧急peel与撤退。不得先发明新阈值或读取迷雾外状态；证据补齐后再确定接管与回退方案。


## R179的区分观测

代码候选`533b691926a0ebd07f65743529a1935e32a934de`保持本职责策略冻结，仅在已决定的lane-return、screen-return、side-pressure-step原Move之前共用有界回执。传入原point与现有敌表，不重复规划/算伤害/发现敌人；来源每秒最多一次，180–600秒非核心边路。记录原目标与actor/core坐标、core存活/HP/模式/欲望/动作及读条状态、core到目标距离，以及先确认可见后才读取的敌位置/蓝量/目标距离。未知为'-'，未见敌不读状态。搭档用同线分配（含已死亡）并显式alive，不能把缺搭档当零风险。

旧版缺共享回执测试失败，新版实际发令块验证probe→原single Move、同point/敌表引用及trace关闭/窗口外/核心零额外状态读取。干净Lua5.1全套、391文件语法和diff通过，未构建；322个Bot/配置/指定测试与冻结候选逐一核对。行为包含独立泉水修复16132db，此日志只区分原目标与可兑现掩护输入，不证明入场已安全、移动已执行或本故障已修。

R179实际有辅助移动（如191.70 pressure-step），但正常support回执0；生产`aba_global_overrides.lua`非Debug print过滤未放行新前缀是可复现的确定断点，不是没有合格机会、flags未开启或已证API类型错误。原测试裸print遗漏生产过滤。纯观测修复`69056f35cab0a4ebb2b907e869c17b2d020f8aca`改用已有`[OHA engine] ... support-advance`，真实过滤回归先失败后通过，不扩全局白名单；可调用对象及资格missing/failed/unknown均限频留据，未知仍不读actor/enemy。干净391文件全套、diff通过。下局需实际见该回执，不能只凭离线通过再次宣称装载闭合。

接管范围补充：`GetSideLaneRejoinAfterYield`的step及`GetRangedLaneTrade(step=true)`也必须共享actor资格，旧`CanAdvanceSideLaneStep`对辅助直接放行不能留下回灌。判断应先检查当前位置能否继续接触，再审新候选；核心模式仍Laning但真实退位也是失掩护输入。仅拒绝新Move会把已前出满血辅助留在接控位置，因此需产出经过原安全路径检查的peel/yield，或明确交接既有生存职责。`GetSideLaneContactResponse`/`GetSideLaneYieldPoint`不能靠伪造confirmedPair敌意绕过健康辅助资格；ReturnPoint免退、shortYield、KeepSelectedSideYield及可选攻击等待同步消费同一状态。只有原Lane执行器发令，实际发令后才记原起点/目标/搭档/issuedAt/deadline回执，GetDesire不创建或续期。未接管前仍冻结行为阈值补丁。
