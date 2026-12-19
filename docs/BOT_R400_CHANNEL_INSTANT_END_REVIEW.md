# R400首次捆瞬断：先查实际写入口，不加等待锁

当前行为de5460faad08b7395a411312e3d0d7851d1b97af、诊断e366fe9d、7045。第400局9155175028的47窗口已完成；同版三正常局三次数值过线，五局未满。当前无活局，客户端保留；本次审查零新对局、零行为修改、无构建。

## 证据链

- 38.000小Y仍原生Attack，action4、未using/channel/casting，435蓝。
- 38.433 E-Attack intent在prepare前记录，目标敌DK；经原SetQueuePtToINT清队列后唯一ActionQueue_UseAbilityOnEntity。
- 38.467回执action6、queued1，Rune no-task，没有取符任务。
- 38.8真实ABILITY、伤害4、治疗4、目标modifier施加与移除在同一tick；没看到敌方控制/沉默/死亡事件。
- 38.8下一观察callbackGap.333，channel/using/casting皆false。39.267蓝310、lastAttack190.133，说明已花125蓝并再次普攻。
- 80.267–82.667、229.467–231.867同一技能和提交入口各持续2.4秒。

首次失败发生在“开始通道→持续通道”，不是候选没有返回，也不是技能未发。现有TraceLaneSpellIntent只有prepare前快照；没有逐个Lua动作调用和本机通道状态的因果序列，不能断定覆盖者。

## 当前有权发令的入口

|入口|已有保护/职责|静态核对和缺口|
|---|---|---|
|hero_shadow_shaman.SkillsComplement|CanNotUseAbility检查已开始技能/通道/队列；E仍只有一处提交。|不能由下帧false反推前一帧没有通道；没有原prepare后各动作回执。|
|J.SetQueuePtToINT|先原Action_ClearActions(true)，再魂戒/鞋准备与原技能排队。|清队列发生在施法前；没有证据证明本局再次prepare覆盖刚开始的通道。不能凭函数含clear就归因。|
|TeamRoam.GetDesire/Think|SS处于ability phase或channel时绝对竞价；Think经CanNotUseAction阻止移动/攻击，紧急状态另经同一安全评估。|GetDesire与真实开始之间有时序，必须记录原调用；不补第二个动作执行器。OnStart只接收撤退，OnEnd清本模块target，不调用clear。|
|Rune.Think|队列/using/casting/channel提前返回，38.467明确no-task。|没有本局取符提交证据；不能因GetDesire被调用就说它移走。|
|ItemUsageComplement|已有using/casting/channel/queued保护。|没有本局同期物品施放事件；仍需实际原动作调用回执排除非施法Immediate。|
|Native Attack/Lane|原生控制器不在Lua源码中。|后续普攻仅证明终止后的状态，不能证明是原生先取消。|

现有保护的存在既不能证明永不冲突，也不能把瞬断自动归为API缺陷。R33147.733曾有同形态，构建/代码不同；没有针对这个终止归属的实际修复链，不把它伪造为当前版修复后复发。

## 最小区分测试

先从当前76文件枚举全部原Lua Action调用，区分会改变英雄动作、Immediate和只管信使/购买/分身的入口。仅在诊断冻结本中，为原施法提交到通道开始后的短窗记录实际Action调用点、原参数类型、当前动作/通道状态、原队列；保持原次数、原参数求值顺序和返回/错误传播。关闭日志时不得新增单位/API查询。不得代理或双发动作、不得添加等待锁、禁普攻或改变竞价。

离线先用真实Lua函数检查未开启完全等价、开启只增加观测，不改原输入/调用顺序/动作。覆盖false/nil/多返回、已有队列、转身前摇、可见敌控、正常2.4秒通道及一刻解除。来源列表必须完整；漏掉入口时不得用“无日志”排除Lua覆盖。若无法保证观测等价，停止该观测实现，保留现状继续定位。

随后仍须先复核滚动三局、提交推送，再考虑必要的正常同版客户端观测。记录首个分母、真实提交→效果→取消及代价；若确认多个执行者冲突，按BOT_REWRITE_POLICY收归这一最小执行边界，不能再堆阈值。当前只是区分计划，未实现诊断、未修复、未关闭。

[完整本局](BOT_MATCH_REGRESSION_9155175028.md)、[三局双方配对](evidence/xingyi-r398-r400-paired-shackles.json)。
