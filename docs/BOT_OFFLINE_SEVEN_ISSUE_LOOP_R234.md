# 七项未定位现象的逐项离线循环

按用户最新要求：每项依次静态审查→尝试修复可复现代码缺口→离线验证→再次静态审查，当前项无新增可复现遗漏后再转下一项。未经证实的原生内部原因仍保留未知，不能用一次回归通过冒充现象已解决。真实客户端保持暂停；最后实战R234/e60ec59，新行为d6f33c5及此前暂停期改动均未实战。

| 顺序 | 现象 | 当前状态 |
| --- | --- | --- |
| 1 | 原生接触兵后先退再接近 | 本项三轮静态复审及隔离回归完成；9971523已推送冻结。原生内部依据及实战效果仍待验证。 |
| 2 | 有攻击前摇仍未收兵 | 两轮静态复审及隔离回归完成；03cdd64统一必要shot保护，已推送冻结。历史原生迟起手仍未知。 |
| 3 | 部分辅助塔后停位／消耗转化不足 | 未开始本轮专项。 |
| 4 | 核心回泉前的换血／退场选择 | 未开始本轮专项。 |
| 5 | 健康核心转野／返线脱节 | 未开始本轮专项。 |
| 6 | 部分守塔TP后缺后续工作 | 未开始本轮专项。 |
| 7 | 中期追击／撤退／集中死亡 | 未开始本轮专项。 |

## 第1项：R234 WK2:18.93–2:19.80

已有补导证据见[原生回退空档](BOT_OFFLINE_NATIVE_HANDOFF_GAP_R234.md)。实际交回后向后约52码再靠近、敌DK反补；区间没有新包装Lua动作，原生回退依据未知。不能把SetTarget等协调元数据直接当成一条移动命令；其具体调用是否发生也需要证据。

第一轮审查覆盖当局e60ec59冻结源、当前d6f33c5源，原生资源任务、Lane/Roam生命周期、动作身份、目标设置及必要攻击保护。发现待反证的交接遗漏：当前资源Move已到接触、应交给收兵工作时，已有新鲜安全可收且有争抢的关键刀，旧planner仍先释放／Clear，再等原生或下一次IDLE重获shot。a9220b9只允许IDLE新shot，未收归这个自己仍持有Move的完成边界。

先建立真实消费者反例，不能凭此断言2:18.93历史完整安全图必合格。拟将正常完成的自有stage/rejoin直接交给同一原IssueLaningAttack，保留实际身份／模式、原移动到期、原生前摇、队列／施法／TP及安全退出；资格仍用原picker和完整原地模型，不能放开任意原生Move。新shot沿原Issue期限，不延长旧Move、无重复Clear或第二执行器。通过后再审所有相同完成出口和拒绝／失败路径，尚未称已修。

第二轮：生产消费者反例在旧版失败，断言为`qualified contact must transfer the owned move directly to one shot before native handback`。同一Roam执行器现可把正常完成的自有stage/rejoin直接转成新鲜合格shot，不先清移动。只接受同一任务、原actor／模式／Move方法／提交身份、未到原期限；任意原生移动仍不接管。到点、接触、返线已有工作、原目标消失而另一目标合格均走相同边界。实际订单被拒不建立shot，仅取消仍持有的旧Move，较新订单不清除。

第二次静态复审发现原型在“已到点”出口遗漏既有pressure否决，先用`an arrived resource point must not bypass the existing pressure veto`复现失败，再统一要求pressure明确为false且没有撤退职责。此为本轮原型反例，不伪装成新增历史实战问题。

第三轮复审覆盖所有stage/rejoin完成出口、期限／抢占、原生必要前摇、队列／施法／TP、普通Defend工作交接、Issue拒绝与新身份、同一任务不重发。完整2D生产picker及资格在真实Roam模式验证同一自有Move可交接，并拒绝危险／未知／效果／低血／其它动作和失效身份；原正常接兵与原生工作继续通过。301项专项；隔离123个Lua入口、444个语法文件、两组JS及diff检查通过，无构建。此职责本轮未再形成可复现静态遗漏，才转第2项。

行为`997152302fd2b7353b1fdfd5dd50f92eab96a461`已推送。`temp_build/offline-owned-resource-shot-r10-check.json`记录旧红、新版完整绿和八份WIP哈希；同前缀`-frozen.json`确认933个提交文件与干净候选逐字节一致，受保护WIP不变。没有启动R235，全部本轮行为未实战。

协调目标也已查：本局Lane/Roam生命周期不直接证明有新移动；WK不调用通用ConsiderTarget；Farm OnEnd虽会清协调目标，却无证据在2:18.93–2:19.80触发。API[SetTarget说明](https://docs.moddota.com/lua_bots/)明确它设置协调目标，本身不产生动作；它是否影响随后原生选策仍未知。实际C++先退原因、该历史帧完整风险是否合格、修复后收益均未证，不能据离线通过标现象已消失。

## 第2项：有前摇仍未收兵

先按[原生抬手实体对照](BOT_OFFLINE_NATIVE_SWINGS_R234.md)复核：27条采样仅关联14个唯一死亡，9个本人收、3个队友收、2个敌人收，不能称27次失败。WK0:37和2:19原窗口未见新包装API，不能靠保护补丁解释其晚于敌人。DK6:58.73攻城兵被己兵收走，Rune7:00才开始，也不能归成符文打断。

第一轮静态审查发现当前关键刀任务与通用HasPendingLaningLastHit保护有不一致：引擎短暂不暴露AttackTarget、已过原0.12秒grace但仍在同一Issue期限、订单与释放标记未变时，原生任务OwnsShot为true，通用保护却false。Rune已单独防住，但其它原CanSpendLaneTradeTime／技能消费者仍可能重新评估可选工作。先用真实Issue→选中任务→目标暂缺的反例验证，再收归同一只读所有权；不改全局动画公式或放宽普通无任务订单。尚未称该不一致是R234历史两次失败的原因。

反例先在未修改生产代码时失败，断言`generic lane protection must retain the accepted unreleased native task after the no-target grace`。修复后HasPending只在原native shot任务匹配该订单与目标时复用OwnsShot，普通无任务攻击继续原grace。实际CanSpendLaneTradeTime联测确认必要shot会在重新选兵／允许可选技能之前短路，不改抢占或发令入口。

第二轮复审追到Lane、Farm、Rune、核心技能、补刀预测／辅助归属及接兵资格等消费者；OwnsShot不反调HasPending，无递归或新的订单权限。释放、到期、新身份、其它目标、隐藏目标、换路不滞留；旧任务元数据不妨碍新普通订单，缺回执不制造保护。335专项、隔离123 Lua入口／444语法／2JS及diff全部通过。行为`03cdd643f28e341135c92f190cabee682b7fc188`已推送，`temp_build/offline-pending-native-shot-r11-check.json`／`-frozen.json`确认旧红新绿及934文件精确冻结、八份WIP不变。当前职责未再发现静态遗漏，才转第3项；原生预测／动画契约缺完整历史输入，未盲改全局时序或把未收兵总现象标已解决。
