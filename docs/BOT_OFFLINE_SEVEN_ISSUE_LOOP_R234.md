# 七项未定位现象的逐项离线循环

按用户要求：每项依次静态审查→修复可复现代码缺口→离线验证→再次静态审查，当前项无新增可复现遗漏后再转下一项。七项首轮循环冻结为0ebaf4a，随后实际检验结果见下一段。未经证实的原生内部原因仍保留未知，不把当前职责的静态检查外推为全部历史现象已解决。客户端恢复使用Steam、有边框约四分之一屏幕窗口、开兵前确认4倍速。

**后续实测结论：** R235/0ebaf4a已实战，10分净资产−3,594、正补88:155，边路改善目标未达成，不能继续称七项整体已解决。[R235报告](BOT_MATCH_REGRESSION_9118520213.md)列完整指标、13窗口、全停位候选和五个DEATH。普通原生移动交接随后修至13ab28c，已在[R236](BOT_MATCH_REGRESSION_9118726654.md)加载；两路源钱仍亏，新分支未发令，不能验收。再审真实picker返回值找到false冒充单位的异常，最新22b1a8c旧红新绿、452专项及完整隔离检查通过，尚未实战；另有同次拒绝原因诊断与结束控制修复。辅助离线、普通Lane消耗及部分原生前进依据仍未完全定位。按用户要求修复复审后自行从Steam重启有边框四分之一窗口；稳定样本0。

| 顺序 | 现象 | 当前状态 |
| --- | --- | --- |
| 1 | 原生接触兵后先退再接近 | 本项三轮静态复审及隔离回归完成；9971523已推送冻结。原生内部依据及实战效果仍待验证。 |
| 2 | 有攻击前摇仍未收兵 | 两轮静态复审及隔离回归完成；03cdd64统一必要shot保护，已推送冻结。历史原生迟起手仍未知。 |
| 3 | 部分辅助塔后停位／消耗转化不足 | 三轮复审及精确隔离回归完成；7240bc4已推送冻结辅助资源交接，可选消耗机会仍缺完整历史预算。 |
| 4 | 核心回泉前的换血／退场选择 | 两轮复审及隔离回归完成；e595e1e已推送冻结。两次历史回泉的完整逐帧原因仍未证。 |
| 5 | 健康核心转野／返线脱节 | 两轮复审及隔离回归完成；924fea0已推送冻结。非恢复阶段转野的完整取舍仍缺历史候选。 |
| 6 | 部分守塔TP后缺后续工作 | 三轮复审及隔离回归完成；ad216af已推送冻结共享读条预算。其余TP价值和部分原生干扰待实测。 |
| 7 | 中期追击／撤退／集中死亡 | 三轮复审及隔离回归完成；0ebaf4a已推送冻结原生Attack到既有散开执行器的交接。火枪冲塔、DK长途前进的完整历史输入仍不足，未标全部死亡已解释。 |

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

## 第3项：辅助停位与消耗

先重联真实窗口：WL2:51–3:07全为Defend/mode11，2:52.20已有last-hit-position的enter/independent-safe；4:48–4:55为Lane，部分近兵not-lethal／ranged-staging-eligibility；6:47–6:58有实际setup小移和full-action-horizon／uncovered-control否决，不把每次查询或安全站位当可收尾刀。SS9:24的raw／塔集合遗漏已由8406857修复，未实战。WL1:06、9:36等持续伤害正常反例保留。

首个新代码断点：普通Defend交回范围明确只接原生边路核心，辅助即使主Lane有合格资源短步仍没有该仲裁边界。生产普通bid反例先失败于`ordinary defense must yield its actual bid to a necessary accepted support lane shot`。按[同一普通守塔职责契约](BOT_REWRITE_NATIVE_SIDE_DEFENSE_HANDOFF.md)补齐公共范围与辅助只读资源方案，辅助不启用原生核心路径、不抬竞价。

第二次静态复审：仅检查辅助候选然后让权会被旧主Lane塔表/分支再次过滤，因此改为Defend及主Lane共同消费同一Plan，原Lane唯一执行。原型连续回调会重发Move的失败反例已补，改为原短步重验并保留原点/期限；新鲜原地尾刀优先，不先Clear。可选消耗不作为交接凭据；继续沿原分支和完整安全模型，未据累计伤害认定可无限前压。

第三次复审覆盖指派、TP、人类信号、基地高地、恢复／补给、拉野、原返线优先级、核心归属、必要前摇、不可见读取和共同主Lane前置；真实picker及完整2D资格／实际投票／Issue／移动消费者59项通过。初次完整检查发现旧“拒绝返线后继续其它工作”片段混入了新调用，现把新消费放在原返线处理之后，221项旧消费者通过；没有放宽生产安全判断。完整隔离检查仍在进行。

窗口证据`temp_build/r234-e60ec59-preflight/support-loop-windows.json`，SHA256 `80181d235554832ddf69affd095b5cd6d12d5a635c0967a03459e94fb8720b4b`；原console哈希与本局e60ec59身份写在同一补证。辅助可选消耗的具体机会仍缺逐次完整预算，暂不声称其总量／转化已改善。

最终行为`7240bc4782cc10d2ec15457e91a9a6ae445af108`已推送。59专项、124个Lua入口、446语法文件、两组JS及diff通过，无构建；生成Lua与TS源同步。首次冻结发现两份新文件仅换行符不同，未声称冻结成功；按Git归档格式在r12c重新完整验证，936个提交文件逐字节一致，八份WIP未变。证据`temp_build/offline-support-defense-resource-r12c-check.json`／`-frozen.json`。同一职责本轮未再形成静态反例，才转第4项。该历史窗是否另有未记录指派、即时完整风险和实际收益仍不得由生产反例反推；真实客户端继续暂停。

## 第4项：核心换血与回泉前退出

重看`core-away-trips.json`：WK5:03.60有yield，5:04因模式切换结束；5:05–5:09进入原生Attack，5:18–5:21曾退开，5:24又接近；5:30.67仍794HP，5:33.67降527HP，5:36.67已泉区230HP。9分回泉前也有退开、再接线、继续承受暗言／喷火的过程，不能写成全段没有撤退或已回泉还被打就应硬留。具体每帧公开控制、蓝量和选择原因仍不完整。

静态沿原撤退职责查到独立明确漏判：IsLethalChaseStep仅在双方都跑且敌不朝向我方的IsChasingTarget成立时评估前方，还要求至少两个敌人。原reinforcement/current-position规则另有先手受压、人数、血量和支援条件，不能替代“已有支援但向站着还手的敌人走入致死位置”或“一个有致死能力的敌人”的前方评估。拟保留原步长、三秒可见伤害／回复阈值和原Retreat优先级，只补实际朝目标移动的入口及单敌覆盖；无新移动执行器、无英雄／对手特判，不改伤害模型。先用实际IsMoving／IsChasingTarget、可见蓝量模型和原Retreat消费反证，未反推这就是两次回泉的唯一原因。

生产反例先旧红于`a forward attack step into lethal visible counterattacks must not require the target to flee`。新版同时覆盖站定还手与单敌致死；缺蓝、已在近身还击范围、没有前进、背离目标、隐藏目标及正在读条均保留反例，真实Retreat旧入口收到原高优先级。只扩展实际朝可见敌方英雄移动的漏评入口，不改步长／伤害预算／收益阈值，不新增逃跑计时器或执行器。

第二轮复审追到IsMoving的自有外推位移、原IsChasingTarget、可见目标守门、前方敌列表／VisibleThreat、Retreat消费及原高血受压分支；无额外敌冷却读取，也不把已过期／隐藏信息当安全许可。本职责未再发现可复现静态遗漏。124 Lua入口／446语法／2JS和diff隔离通过，行为`e595e1edaa665bf2b5c70179bb70601dceb9a4ed`已推送；`temp_build/offline-lethal-advance-r13-check.json`／`-frozen.json`确认936文件一致、八份WIP保留，无构建。历史原生实际目标／朝向／模型完整输入不足，未标两次回泉都已解释；收益和主动性代价仍待实战，才转第5项。

## 第5项：健康核心转野与返线脱节

重核既有行程：7:36.73先因远端不可见等否决取消返线，随后Farm五次攻击收27野怪金，不能倒因为Farm抢走有效旧任务。此生产段生成缺口798b831已修、未实战；7:51可见危险和7:56障碍继续拒绝。7:06等其它转野的完整可见候选／机会成本仍缺，不能仅凭全图兵线断言应转回。

本轮明确代码缺口：Farm允许恢复后的核心进入，但native planner拒绝Farm模式，即使此时完全空闲且原恢复返线近段资格合格。生产旧红断言`an idle Farm core with a qualified recovery return must offer the original Roam successor`。按[同一恢复返线职责](BOT_REWRITE_NATIVE_SIDE_RETURN_7_42.md)补齐Farm／Lane／选中Roam的同一rejoin优先级，仅泉区达到原恢复标准或原返线承诺未过期、早期原生边路核心使用；不收归非恢复状态的全部Farm。

第二轮复审和反证：双路双阵营使用真实返线规划、实际Farm投票及最终Think片段、原Roam唯一发令，候选只读、模式切换后仍持有、原点／订单／期限不续、路线失格恢复原Farm；攻击／移动中的打野、队列／施法／TP／必要前摇、压力／防守指派、关开关、阶段到期、未恢复及无路线均不接管。已有恢复承诺在原可选rearm期间仍与选中Roam一致；普通Defend的原资源交接不被此rejoin替换。当前职责未再发现可复现静态遗漏，才转第6项。

行为`924fea02e5d8fea566d8cfbc23f8c60de8655725`已推送冻结；隔离124 Lua入口／446语法／2JS与diff通过，936文件逐字节一致、八份WIP保留，无构建。证据`temp_build/offline-recovery-farm-handoff-r14-check.json`／`-frozen.json`。未实战，未称7:06或每段离线均由此造成，全部返线收益与安全仍待验。

## 第6项：守塔TP到场后没有工作

完整console与actions／units重联25个独立任务，不把缺少arrived日志或零DAMAGE直接等同无位移／无掩护。WL9:32.77提交→9:35.93落地后需求已无，随后6秒有450伤害；SS18:03.67→18:06.77有960伤害、DK19:00.10→19:03.20有1422伤害，均保留正常输出反例。6秒窗有arrival trace时以此为起点，没有时明确标submission-no-arrival-trace，不能冒充落地后数据。补证`temp_build/r234-e60ec59-preflight/defense-tp-loop-review.json` SHA256 `7128d4bff8a4cc464711ed456371f5dbfb04c786127858a828002f8890a9b1dd`。

确定的两次迟到：WK19:00.47（0:1）与DK19:00.10同下T1，提交时只剩5.11秒，19:05.63已到却刚过原期限；WK23:28.83（0:3）与DK23:28.73同中T2，只剩4.88秒，23:33.83仍原地且到期，下一样本才位移。原分配按4秒、目的地／提交按4.5秒，且post-fight可以直接信任缓存ETA，未覆盖连续TP延时。生产物品链先旧红：`a defense TP must reject an expired first-action budget even when the cached plan understates stacked channel time`。

第一轮收归共享读条预算及最终新鲜下界。普通分配、早期有效动作、目的地及最终提交共用；后者取原估时与实际新鲜下界的较大值，不能借旧分配2／4秒承诺发卷轴。真实Use接收后才发布位置副本和时刻，提案／失败不登记；近期友方卷轴与公开incoming按玩家去重，区分当前自身channel／先前自身卷轴、其它技能、敌人、异地、过期及未来时钟。保留原任务deadline及正常及时任务，关开关不新增读取。

第二次复审发现选安全TP锚点仍用固定4秒，新的两个安全锚点反例先失败，再接同一预算，避免先选拥挤慢点而遗漏另一及时点。第三次复审检查波兵技能冷却：原GetWaveClearScore已经包含自身剩余冷却、施法与首跳，不重复添加。各来源后续fallback均有原postFightDuty门，拒绝不能通过routine重建9秒期限。没有修改原Defend竞价或延长租约，也未声称原生Attack全部被唯一控制。

行为`ad216af2d768bc5a295d7870b8ccc27d01368968`已推送冻结；最终r15c隔离124 Lua入口／446语法／2JS及diff通过，936文件一致、八份WIP保留，无构建。证据`temp_build/offline-defense-tp-timing-r15c-check.json`／`-frozen.json`。本轮未再发现同一时间职责的可复现静态遗漏，才转第7项。公开游戏[物品KV](https://raw.githubusercontent.com/SteamDatabase/GameTracking-Dota2/master/game/dota/pak01_dir/scripts/npc/items.txt)的基础3秒与本局约3／5秒记录一致；抓取文件SHA256 `c23f8a202f519d0b21b70367de3fff9f1c42756b5cf8e5fb0c0efb8356b4f409`，不冒充当前本地所有C++分支的完整校准。[Valve问题库的早期延时复现](https://github.com/ValveSoftware/Dota2-Gameplay/issues/7493)仅为背景，不据此认定旧bug仍在。恢复后必须实测观察覆盖／跨Bot记录／重复读条与有效防守，不用离线绿标全部25次有收益。

用户已进一步授权七项修复复审完成后恢复客户端：通过Steam、有边框约四分之一屏幕窗口、开兵前确认4倍速。授权不提前跳过第7项，本轮目前没有启动客户端或新局。

## 第7项：中期前进、撤退和集中死亡

先重联四个死亡窗，而非把整段均归为不撤退：火枪14:13.50／14:17.60实际为Farm，14:21.83已Retreat；16:34.17火枪和16:34.80小Y实际为原生Attack，16:33.67–16:36.67两人相距约131码，随后遭链接、范围伤害等；龙骑17:34–17:42实际为DefendMid，持续向北远离中二塔，17:50.77已Retreat。当前mode/desire不是同帧所有模式的新鲜bid，不能据此认定某个候选必会获选。补证`temp_build/r234-e60ec59-preflight/midfight-loop-review.json` SHA256 `44bb62e0bc1579c8dfafe0ff7bef2d212c95a3a770ef01abf255ee11d07d665a`，包含四窗、两人逐秒间距和775条模式采样；全图位置不冒充当时敌人公开可见。

第一轮静态反证：普通英雄原生Attack没有Lua Think；已有团战散开只由Lua攻击／TeamRoam调用，原生观察器只接“实际前冲、超射程、风险新增”的追击，接触中的原生火枪无法提出同一站位工作。旧生产源码先失败于`a native ranged attacker in contact must offer the existing safe spread without requiring a forward chase`。另一个真实几何反例证实旧散开要求两个其它队友，只有一名就绪锚点并可覆盖输出时仍会等待第三人。不能反推这就是历史每帧均有合格散开机会，实际前摇／队列／施法及公开输入仍须实测。

沿[原生短距站位交接](BOT_NATIVE_CHASE_SCREEN_6999.md)扩大同一职责：原生Attack只提出共享形成点，经原Roam竞价和唯一执行器提交一次；不从技能回调发移动，不接管整个原生Attack。既有散开规划允许一个实际就绪锚点，仍要求覆盖、可见范围控制威胁、输出射程及安全短侧／后步。原追击规则、0.98竞价、1.55秒最长期限和更高安全职责不变。新候选还须不增加同窗可见预测伤害／控制，并在真正交接前重新验风险、目标和站位机会；没有路线、施法、必要前摇、队列、守塔承诺、隐身等按原边界保留，不针对对手或读取敌方私有冷却。

第二轮复审找到旧Lua散开仅按0.60秒计时器声称还在执行，期间新指令或原生覆盖后仍可能吞掉当前工作。现只在实际提交成功后保存同一action_owner身份，保留原节流；新指令、目标改变或发动宽限后动作已非Move，不能继续冒认旧移动，也不Clear新的任务。原生侧已有实际身份、到达、失权、路线变化和无进展释放沿用。

第三轮检查实际Roam投票／最终执行、已有防守TP优先级及正常R148追击反例。旧红新绿后，隔离124个Lua入口、446个Lua语法文件、2组JS及diff通过，无构建；行为`0ebaf4aa1dba61875c0c140f9b0c1b81fb72ae56`已推送，936个提交文件与候选逐字节一致，八份WIP未动。证据`temp_build/offline-native-formation-r16-check.json`／`-frozen.json`。本职责本轮未再形成可复现静态遗漏，七项离线循环结束。

保留未知：原撤退已算当前锁定自己的塔／蛇棒伤害，不能仅以事后529塔伤再补一套无条件禁推塔规则；14:25前Farm的具体首个目标／塔仇恨、17:53前DefendMid的具体发令点与北走依据，以及16:33每帧能否打断，缺完整历史输入，未据上述回归标已解释。恢复实战要分别观察候选→实际Roam获选→指令→位移→输出／存活代价；未触发或十分钟未到中期不算第7项验收。下一场先作10分钟对线诊断，结束保留客户端、先归档再决定后续；稳定15分钟批次仍为0。
