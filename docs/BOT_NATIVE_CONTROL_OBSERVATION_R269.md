# R269：先核真实守塔占用和TP控制判定

2026-12-05，沿用NATIVE-RESOURCE-CONTINUITY、RETREAT-TP职责。策略仍为R268的bf75c1f；本轮仅加只读观察，不改竞价、风险预算、目标、任务期限或发令。按[BOT_REWRITE_POLICY](BOT_REWRITE_POLICY.md)，先补齐首断点证据再确定连续收兵的最小完整重写范围。

## 为什么需要这次观测

[R268](BOT_MATCH_REGRESSION_9121470841.md)两路普通源至少亏1226/579。DK4:48–4:56在Defend、资源规划other-mode，重入committed-duty；日志未区分外塔指派、clear/cover、高地/基地和未选中的post-fight提案。两次WK回泉TP7:31.67/9:32.50分别被敌DK7:34.60/9:34.63眩晕打断后死亡。当前CanStartTeleportHere已有可见控制、蓝量、到场/施法时间和近期失联检查，不能仅凭画面认定它没被调用或单凭Mana断言已找到根因。

继续核对完整补刀链还发现：TeamRoam的IsSideLaneMicroTarget按边路/对线期/位置过滤普通兵，**没有随NativeSideLaneTaskHandoff开关切回**。仅关闭交接不能当成恢复中路/对手完整链的A/B。该文件仍是他人受保护WIP，本轮不编辑、不提交、不加载；没有制作或声称执行了这种不完整对照。

R268第一TP前敌DK蓝量约62.9，稍后68.9，实际施法费用、当帧可见性和引擎返回值仍缺，不能据测试夹具70蓝反推实战原因；第二次已见更高蓝量。未来蓝量恢复是静态模型待审假设，本轮不为它先改行为。

## 观察边界

* `visible_threat`只在调用方已有breakdown且明确observeSpells时保留**原来实际查询过**的能力槽及IsNull/IsTrained/IsHidden/IsPassive/蓝量门、目标行为、距离/接近/施法时间、控制分类。保留短路顺序：未查询的字段缺失，不补0；空槽明确present=false；硬控覆盖整个时域单列。
* 不增加敌方状态查询，不访问敌私有冷却。未见英雄先排除，不能为日志读取其蓝量/技能/位置。普通调用的计算与输出保持原接口，breakdown仅加字段。
* `CanStartTeleportHere`在原0–600秒、TraceEngineDispatch及TraceNativeSideActions下，将本次已有控制/伤害/弹道/持续伤害/健康预算、失联事实和上述能力结果写入teleport-origin-evaluation。允许和拒绝都能观察；格式/输出异常隔离，不增加任务、重试、延时或许可。无当前接触的原快速允许仍保留。
* `HasCommittedDefense`保留原计算/短路，只额外返回原因并保存当前时刻的只读事实；原生计划复用本身的0.7秒节流记录defenseOwner/defenseHeld。不能在被节流的预览中另发日志。实际重入记录补owner/ownerLane，区分已选防守与GetPostFightDuty返回的原提案；后者仍只查询一次、原拒因不变。

## 反证与下一场

生产TP、visible_threat、原生owner和真实返线消费者联合回归，验证记录原控制门、蓝量/射程/分类、短路未查询字段、空槽/硬控/不可见、关闭及格式异常；比较开关前后敌API调用顺序一致、原结果一致、零新发令和无任务创建。原生占用覆盖TP、外塔、高地、clear/cover、基地、过期/错路；post-fight提案与已选防守分开。旧生产应因缺少评估控制/技能门记录失败，不将旧红误称策略缺陷。

第一次完整检查发现新的独立owner日志会违反“预览已节流则不再格式化/Emit”的旧回归；已移除该独立事件，改为原计划日志消费同帧只读事实。最终候选重新完整隔离验证；无构建。诊断不计经济修复或实战通过。

R269固定7010/相同工坊清单、困难镜像、负钟4倍、10分钟手动截停，策略基线bf75c1f，记录实际含观察代码SHA。将真实守塔占用→资源候选→选中→位移/攻击/普通源串起；TP则核提案/开始评估→实际channel→打断或落地。没有对应机会写待验证，不改风险来制造正例。照常至少10边路带钟窗口、全部停位/计分死亡/TP和5/10分经济、经验、正反补、源钱及双向伤害。稳定15分仍0。

实际含观察代码`e0563c4ca0cf64efac02855ce6174aa55cc91b1c`已推送并精确冻结，策略仍bf75c1f。75项联合回归、隔离153 Lua入口/476语法/2JS通过，1016份提交文件与受检树字节一致；八份WIP哈希未变且排除，无构建。记录temp_build/r269-native-control-observation-r2-check.json/-frozen.json；预备temp_build/r269-control-observation-preflight。尚未开局。
