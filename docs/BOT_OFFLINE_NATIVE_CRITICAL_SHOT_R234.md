# R234：双方补刀链对照与关键刀接管

当前真实对局仍暂停。最后实际版本是R234／9117783259的e60ec59，build7007；本轮没有启动或操作客户端、没有R235。新行为 **a9220b9d02a0f094065a197be64d0322d43a531b** 已推送，未实战。沿用NATIVE-SIDE-HANDOFF，不把同一职责按英雄或小兵重复记成新问题。

## 已确认的差异与仍缺的因果

重新核验本机1627071163脚本的76个文件，全部与R234归档对手manifest一致。不是用另一个版本的开源实现代替本局对手。

| 链路 | 已核实的源码事实 |
| --- | --- |
| 对手通用Lane | 只有GetDesire，没有Think。仅看此文件会误以为最终正反补全由原生处理。 |
| 对手TeamRoam | GetDesire调用CarryFindTarget／SupportFindTarget；选中Think在238行直接Action_AttackUnit(targetUnit,true)。WK、DK、火枪均在IsSpecialCarry名单。 |
| 对手核心普通兵 | CarryFindTarget的普通尾刀分支返回1.0，反补分支返回0.97；其模式、血量、距离和归属约束仍在。不能将这些竞价数字直接移植到我方。 |
| 我方实际e60ec59 | TeamRoam用IsSideLaneMicroTarget／ordinaryLane排除边路兵；原生边路核心Lane又没有Lua Think。最终攻击主要由原生承担。 |

因此“双方通用Lane都没有Think”与“双方完整补刀链相同”是两件事。修正此前仅看通用Lane文件的比较结论；中路和双方核心不能笼统视为同一套纯原生补刀。

[原录像补导](BOT_OFFLINE_NATIVE_HANDOFF_GAP_R234.md)另已证明WK2:18.93接触交回后先退再靠近，2:19.80被DK反补，期间没有新包装Lua动作。仍不知道原生为何回退，也没有对手Lua执行日志，**不能证明这一刀实际由对手哪个回调发出、不能认定当时安全图一定允许硬补**。源码差异是完整机制证据，录像是行为证据，二者不冒充历史分支命中。

## 本轮最小职责修订

按[关键刀契约](BOT_REWRITE_NATIVE_SIDE_CRITICAL_SHOT.md)修订“所有最终攻击完全原生”的旧实现约束：常规原生，只有已合格的闲置关键刀取得显式任务。

1. 使用原NativeSideLaneTaskHandoff和侧路接兵开关，只在0–10分钟、已启用交接的边路核心、实际IDLE时考虑。正常原生Move／Attack／前摇、争符、恢复、TP、队列、施法和已指派防守保持优先。默认general中的侧路接兵开关仍为false；恢复验证需核实际外部覆盖，不能仅凭提交SHA声称启用。
2. 原NativeWork观察追加同一次picker结果，前六个返回值兼容；立即可收的正补优先，自己预留的补刀窗口不让给反补。反补须原picker判紧迫。没有新预测器、兵价或血量阈值。
3. 至少一个可见、非幻象且未被既有动作限制否决的敌人，按原攻击ETA能在自己下一攻击周期内争同一兵；它描述争刀能力，不预测敌人一定攻击。未知ETA不取得例外。完整lane-last-hit资格必须在当前位置新鲜返回in-range，保留真实接触、归属、弹道／效果、路径和英雄风险。
4. 只读planner提出shot，使用原stage的0.82；Lane仅在实际planner有可执行shot时让出。选中Roam重新规划，再用原IssueLaningAttack取得一次真实提交回执。这里仅证明动作API正常返回，不证明引擎已起手或已命中。没有回执不建任务，未恢复旧TeamRoam旁路，不修改其受保护WIP。
5. task只保存原攻击身份、释放标记和Issue原期限。第一帧尚无攻击动画也按同一有限窗口保护；保持期间不重发、不续期。Lane不会把自己的Lua shot误当原生前摇以0.90抢回。真实释放即交回；较新订单／目标、期限、紧急生存和必要原生前摇分别处理，不清除较新动作。
6. 普通Defend与该planner共享同一native-work结果，连冷却期内的新关键刀也必须可见；已接收shot保持真实后继，已指派防守仍优先。未新增守塔或攻击执行器。

## 反证、复核与冻结

新增可独立运行的test_native_side_critical_shot.lua，旧c41bcf9生产代码先在“已有合格争刀窗口却没有可执行shot”失败。新代码202项检查覆盖真实普通正补／反补picker、完整二维资格模型，以及实际Lane投票、Roam派发、共享动作回执和普通Defend消费者。测试风险预算是显式fixture，不声称重建了R234历史安全图。

拒绝边界包含：无对手／不可见／幻象／被限制／来不及争刀／未知ETA；不足伤害、提前死亡、攻击恢复、危险／未知风险／效果、低血；原生动作、前摇、队列、施法、TP、争符、恢复、指派防守、两开关、非核心／中路／越过十分钟；投票后安全改变、回执失败、较新订单和原生换目标。正常即时工作、非紧迫反补和无争抢情形继续由原生承担。

循环复核补齐两处新边界：资源模型不负责动作队列，因此shot准入还须原必要动作检查；冷却期返回候选时必须同时返回nativeWork，避免普通Defend看不到已合格后继。两项已纳入本次202检查。限定交接／执行链最终复审没有新增可复现的离线缺陷，不代表全项目异常或原生内部决策已查清。

隔离候选offline-native-critical-shot-r8b通过 **123个Lua入口、444个Lua5.1语法文件、两组JS及diff检查**，无构建。冻结929份归档文件与a9220b9逐字节一致，八份他人WIP哈希保持且未提交内容排除。第一次冻结比对仅新测试的换行格式不同；未将该候选标冻结，按Git归档格式重新隔离并完整复核后才冻结r8b。

记录为temp_build/offline-native-critical-shot-r8b-check.json／-frozen.json，冻结目录temp_build/candidates/offline-native-critical-shot-r8b-frozen。回滚整个行为提交恢复622c1de行为；关闭原侧路接兵开关也会停止新shot准入，已有必要前摇按原规则保护，不并行运行旧补刀链。

## 证据身份与下一门槛

对手三个文件SHA256：

| 文件 | SHA256 |
| --- | --- |
| mode_laning_generic.lua | 1d225ccd4bf6feafe304a5e34ae983486e6f179813d91b035576005c431622ed |
| mode_team_roam_generic.lua | ccfe797a66a52667747191ec1fca02d40f2a34e9a19b8f314c64994c5ec7bbf1 |
| FunLib/jmz_func.lua | 389af1d165866f8dfd34a08ecb09d605eec9051f7fbe1f6bcd16bf8a38755f79 |

源比较档案temp_build/r234-e60ec59-preflight/native-critical-shot-source-comparison.json，SHA256 **60a9974e6cb1b2388117fced55704a0ed702d666db64702b67c2471e074bae19**；包含76文件核验、对手与本局冻结我方源码路径／哈希及不能证明的分支。未更改对手脚本。

恢复实战后逐实体记录合格机会→选中→唯一发令→实际释放→收金及代价；无实际起手必须追新的首断点，不用提交回执代替兑现。至少两场三次机会2/3实效且无结构冲突，再独立判双边普通兵源、核心经济／经验／死亡与全队代价。此轮仍未实战，故障和第一阶段均不关闭；旧局不改身份、不新增有效局或胜负。
