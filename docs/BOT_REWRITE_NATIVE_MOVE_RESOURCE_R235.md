# NATIVE-SIDE-HANDOFF：原生后退移动与必要资源工作的交接

## R239导航二次复核的凭据遗漏

[9119229892](BOT_MATCH_REGRESSION_9119229892.md)/e48aced新增分源审计显示：8:35.70 WK实际选择stage且evidence=true，8:35.80实际Think在Roam/IDLE又通过相同stage，但没有该订单；3:38.10 DK等同类。首次规划已传nativeMoveEvidence，之后导航方法检查的fresh=plan(bot)却漏传。真实GetLaneResourcePrecisionMethod连降级原方法也返回证据表，因此该二次规划会运行；mode已是Roam时缺proof被拒，或变成普通last-hit而在purpose一致性检查被挡。直接shot绕过移动导航分支，故本局两次native-away shot发令与stage无令不矛盾，其中一次攻城车收金、另一次近战漏收，收益各自验。

`2a713844041dc9564c885f35169d9f59f2dfbd68`只补回同一次已新鲜资格的action.nativeMoveEvidence，仍对目标、actor/clock/lane/order/action、队列、风险与原字面点再规划，唯一原执行器发令，不加阈值/执行入口/租期。两路实际handoff+Resource+Roam+订单回归旧红新绿，新指令、隐藏、危险、队列和到600仍拒绝。574专项、隔离127入口/449语法/2JS通过，947文件精确冻结、八份WIP不变，无构建。逐个再查plan调用，Desire/初次Think已正确，导航fresh为本次定位的唯一漏传；没有将独立查询变成旧许可。已推送未实战，按同一职责继续验收，不能因离线完成关闭经济目标。

## 为什么收归边界

R234/e60ec59的2:18.93接触交回后后退、2:19.80反补，9971523只补自有Move仍有效时的关键刀转移。R235/0ebaf4a的0:35.67交回后原生向后走，0:36.30已识别迫近尾刀却被IDLE守门挡住，0:36.73敌方反补。二者不能靠再加距离/伤害阈值解释：原生Lane既负责尾刀也负责走位，交回不是只交出攻击数学。旧OwnsLaneWork把任何MOVE均视为原生有用工作，而资源planner也只接受IDLE，完整漏掉“正在离开可收窗口”的后继。

本轮按[重复故障政策](BOT_REWRITE_POLICY.md)收归这段仲裁/交接，不继续逐英雄或逐分钟补判断，不重写整个补刀或原生Attack。首个明确源码失败点是移动资格守门；历史每个窗口的完整安全预算仍未复原，不据此保证每刀都能抢到。

## 单一契约

1. 原NativeSideLaneTaskHandoff、原生边路核心和0–10分钟范围不变。必须是实际原生Lane MOVE，自己的外推显示正在远离同一可见资源；原预测已经给出立即尾刀/必要反补或迫近且可及时到达的短步。正常朝资源移动、无急迫工作、其它实际目标、攻击/前摇、施法、队列、TP、危险及已有任务保留。
2. `native_side_resource.CanOfferNativeMoveSuccessor`仅说明可提出候选，不能替代完整资格。继续用原picker、QualifyLaneCreepApproach/GetLaningResourceStep；不知道/不安全/赶不到均无后继，不能用旧候选缓存许可。
3. OwnsLaneWork与Resource.Plan检查同一合格后继。原生正常移动和攻击保留；移动失败时只允许必要shot或短step，不允许顺带接optional setup/塔/远行。
4. 提案携带只读的原生观察：actor、原mode/action、同一target/lane、当前Lua提交身份和观测时刻。真实Roam投票局部保存并传入最终规划，重新投票不会无故丢掉；其它职责先赢、OnEnd、换路/目标、更新指令、时钟回退或失格均不能使用旧观察。无新Bot全局租约、无新计时器或竞价值。
5. 选中Roam是原唯一发令入口。重新规划需与该观察对应，重新检查当前风险/动作；原生因模式移交停成IDLE也可继续，但没有对应提案的其它Roam移动不能被借用。新指令不可被旧候选Clear。
6. 接收后的必要短步以`native-away-last-hit`标目的，仍受原目标、点、订单与期限约束；到接触时再从新鲜原picker/完整资格接到同一尾刀，不再要求突然冒出一个新敌方竞争者，也不先Clear。已有正常自有stage/rejoin及普通原生不变。shot仍保护到原释放边界，不声称API提交等于命中或收金。

## 逐轮反证

- 第1轮：完整2D picker/资格旧红于`a qualified imminent shot must not disappear merely because native Lane is walking away`，对应R235日志已经识别urgent却无后继的入口。
- 第2轮：原型仅让候选出现，实际切Roam后丢失原生依据，真实消费者反例再次失败。补齐模式选择到最终发令的同一观察；新指令、换路、隐藏目标、风险、队列/读条、阶段/开关拒绝均不下动作。
- 第3轮：复核重复投票、原生交接停步、完整2D模式切换，以及必要接近到无敌竞争的实际合法shot；保护原朝向资源、其它目标/任务、前摇和安全路径。当前399专项通过，完整隔离最终检查另记；没有构建。

最终行为`13ab28c87bfc98421c168469ed7c2ce6a980ec74`已推送，399专项及隔离124 Lua入口／446语法／2JS和diff通过，936文件精确冻结，八份WIP不变，无构建。`temp_build/r235-native-away-r17b-check.json`／`-frozen.json`保存最终候选。

13ab28c已在[R236](BOT_MATCH_REGRESSION_9118726654.md)加载：两路源钱仍亏，新native-away发令0，合格机会分母缺拒绝细节，不能验收。b4b005b增加同次已求值的拒绝原因与原有距离，不额外重跑预测或读取隐藏目标，真实读取序列/发令一致性与实际Emit均有回归。

## R236后再次审查：空目标值契约

日志16–24秒出现10条无堆栈`error in error handling`，不能仅据相邻日志断定归属。静态检查发现新CanOffer入口遗漏：GetLaningDenyTarget在健康友兵下真实返回nil,false,false，选目标and/or表达式可得false；该入口直接调用live→真实J.IsValid，进而向boolean调用IsNull。真实picker和J.IsValid已离线复现旧红；同文件shot入口原先有not target保护，没有此异常。

故障`NATIVE-MOVE-EMPTY-TARGET`／缺失候选必须正常无出价，不能抛异常／R236对应输入与本地生产复现，13ab28c与诊断版b4b005b／无资源→错误资格检查→Lua异常；并非有效机会发令失败／首个局部输入修复，不添加第二策略路径。`22b1a8c7c961c08a683f9f4db070927232093ed4`只在单位检查前拒绝空目标，真实nil/false、预留、非迫近接近/反补均覆盖。再次逐个审查live调用：shot有空值短路，current.target来自已接收资源任务，其余普通返回用既有目标/point资格；本职责未再形成新可复现反例。

452专项、隔离124入口/446语法/2JS及diff通过，无构建；940文件精确冻结，八份他人WIP不变。最新修复未实战，不保证R236全部运行错误均由此造成，也未改善本局经济。下一局先核此错误是否消失，再按同次拒绝记录分清正常朝资源移动、实际未移动、其它攻击目标/前摇/队列、安全拒绝及真正退离的合格机会；对齐候选、Roam获选、命令、轨迹、释放和真实收金。经济/补刀不改善就不能验收，不用多条同波采样冒充多个修复。

## R237实测后的运动资格复审

22b1a8c已在R237加载，整段零运行错误，但native-away仍零发令，不能验收。日志309条motion-not-confirmed采样，多处真实身体在移动；原通用IsMoving额外要求0.6秒位移>标称速度×0.45，安全紧迫出手没有这个速度前提。真实picker/完整2D资格旧红复现慢速退离误拒，a4d5519已推送：只保留已有严格退离方向和完整风险/资源资格；静止/向资源走/未知/前摇等反例不变。454+30专项、隔离125入口/447语法/2JS及精确冻结通过；新文件换行包装差异已单独核对并在准确Git字节补跑专项/语法，无构建，八份WIP未动。尚未实战。

再审发现6:53.33通过方向后仍被旧GetLaningResourceStep资格拒绝，普通setup/shot与紧迫接近不是同一完整模型；[后续资格职责](BOT_REWRITE_NATIVE_RESOURCE_QUALIFICATION_R237.md)继续离线收归，不能以方向修复结束整个资源职责。R237两路兵源未领先，稳定样本0。

后续资格职责已迁移至63a1fb1并独立推送、精确冻结，80新专项/完整隔离检查及复审通过，尚未实战；不再把两段安全资格混用，也未改原特殊塔兵职责。R237实战版本仍22b1a8c，当前经济改善未验收。
