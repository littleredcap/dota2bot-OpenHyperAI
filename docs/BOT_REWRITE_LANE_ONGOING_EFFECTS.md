# 对线自体持续效果：安全证书的统一输入

## 首个失败点与职责

R185（9113840625/d297374）小Y339.7链接、340.2暗言术后，340.7共享current仍strictSafe；340.86664实际交退、341.2进入Retreat，341.43又以current50/strictSafe回Lane，343.8再次退出，356.667死亡。同期creep候选明确ongoing-damage-unknown。R182已见持续52伤未入current预算；本职责不再增加血量阈值、固定退行冷却或单英雄旁路。详细回放和可知边界见[本局报告](BOT_MATCH_REGRESSION_9113840625.md)。

接管的是**当前已识别自体效果对安全证书的覆盖输入**，不是所有技能的未来DPS模型，也不重写全客户端Attack/Retreat。现有shared support current/path、AfterYield重返、creep preview/最终Issue/continuation以及strictSafe消费者共同使用一个新鲜证据入口；唯一Move执行、已有伤害预算及原生评分不另建。

## 输入与反证先固定

- 开关`TestSideLaneOngoingEffects`默认关闭，专项另开。关闭成对恢复d297374原判断，包括旧creep guard，不只关闭日志。回退只动配置，不重置共享工作区。保护他人术士与参数测试两份改动。
- 只读actor自己公开HasModifier与modifier index/name/duration，识别原creep guard已有的链接、石头人灼烧、霰弹slow、骨灰伤害、龙骑腐蚀持续效果和暗言术；无匹配只能称“已识别列表无活动效果”，不能宣称全伤害模型完整。presence不编造未来DPS。
- 暗言术可治疗，近期挨别的英雄普攻不证明Word来源是敌方。若自己的modifier公开source ability/caster API可用，仅取来源阵营分类；不读caster位置、血蓝、CD或隐藏单位状态。API是否存在/成功/缺失/异常单列，运行前不假称本build已实测。未知所有权不当敌伤，友方治疗不作为负伤害抵扣其它风险。
- 同名多instance分别观察；source缺失、duration缺失/异常不能当效果过期。active presence仍以实际自体公开状态为准，不按回放真值或固定过期秒数补数据。同clock新增/消失效果必须fresh读取，查询不建任务或续期。
- 共用schema至少含actor/observedAt、evaluated、kind（none/friendly-only/hostile-unquantified/ownership-unknown/observation-unknown）、各效果已求字段和unknown理由。近期受伤只作独立事实，不把它偷换成Word ownership。

## 资格、交接和唯一执行

1. 必要channel/施法/TP保护与原actor新鲜资格先保持。**已求出的真实windup、24%伤害、双接触带控制15%危险优先**；effect unknown是独立字段，不把sample.known写false而提前抹掉knownUnsafe/ABS。creep的原8%等门保留。
2. 无已证危险而覆盖不足：current使用constrained/allow普通工作、strictSafe=false、knownUnsafe=false；不仅凭Word或未知自动发0.88短撤、Lane0或ABS。原native Retreat评分继续，不能授免退证书。明确已知危险仍按原资格退出。当前不严格安全不等于所有原地补反必定错误。
3. 可选新前进/接兵须拒绝未覆盖自体风险；AfterYield的hit/step不能用allow=true绕过该覆盖门回灌。正常已确认友方Word和已识别列表none仍走原资格。已开始必要动作不被新guard切掉。真实逃离/peel走原fresh走廊，不能因自体DOT随人移动就把所有逃点否决。
4. 已发exit到原点只是arrived事实；覆盖未知时记录released-uncertified，不记known-safe完成，也不续原deadline。原native接管回执只证明已交指令，不标安全完成。KeepSelected/Retreat免退仍只接受strictSafe。查询不创造新exit，不增加并行发令者。
5. 原生Attack及其它未迁移独立职责不因本改动就宣称统一；若实际覆盖仍导致再入或没有退出，按真实首断点继续，不扩大承诺或用命令数当效果。

## 测试、放权与实战验收

先在真实旧生产消费者复现：Bonds+低估伤仍strictSafe；Word友方与敌普攻同场不能误当敌Word；同时有windup/高伤不能被unknown抹成普通handoff。正式回归不依赖Git历史，覆盖source API缺失/抛错、多instance、duration缺失、同clock效果增删、友方治疗不抵风险、必要动作、AfterYield hit/step、最终Issue/continuation、未知到点不安全完成/不续期、真实逃路与开关关闭的原行为。只改对应提取夹具真实依赖，不用全放行stub。

行为与回归、文档分别提交；干净Lua5.1全套check:offline、语法及diff通过，不构建，推送后冻结精确SHA与清单。下一局仍10分钟；号角前准确读回4倍速，root手动结束，归档全部死亡/停位和至少10带钟窗口后才下一局。

分母按独立活动自体效果过程与正常反例合并，不按逐帧打印凑成功。要看到同一输入→current不再伪strictSafe→可选再入被拦/原native评分未被压低→真实退出或安全工作及后续资源，才能谈实效；未知字段本身不算改善。友方Word/无效果应有正常消耗补刀且无多余退位。若API在实战不可用，诚实记unknown及经济代价，不借离线假实现验收。

至少两场严格可比局、合计三次合格机会、2/3有实效且无同结构/明显安全或经济回归才关闭此职责；两路普通兵源收入、核心状态与15分钟稳定门槛独立。R185精确倍速读回缺失，不作该严格可比样本。对照R184、近期较好R180及同版正常片段，跨SHA不累计稳定样本。

## R186候选实现与检查

行为`f0e87f82e753250d8baa0d8db49354878d4226ba`已推送，纯自体adapter423检查、共享模型205、真实消费者48、消耗观测51通过；完整干净Lua5.1全套406文件语法、diff通过，428个bots/tests/game/scripts文件与冻结树归一化一致，不构建。首轮clean旧channel夹具仅从actionBlocked提取漏掉新alive/clock前置，已只修起点保原断言后完整重跑，不把语法通过冒充全套。

实际模块`FunLib/lane_effect_coverage.lua`只有公开自体Observe，无风险值/指令/缓存许可。共享sample保原known与已求危险优先；current覆盖不足constrained，candidate拒；显式启用schema时路径漏字段也不得借legacy。AfterYield对无support资格的核心仍共用同一证据，并在原有效票清理/必要动作后才观察。退出到点/过期的unknown不被phase-end旧分支困住，记录uncertified释放，knownDanger仍原handoff。creep新分支替换旧Word+近期受伤推归属，关闭恢复原guard。原独立Attack等职责未因此迁移。

附带观测仅主Lane Think两个真实CanSpend caller、前5分钟，原pending/原picker/价值反补首门，未求nil；51检查验证原getter顺序/次数及单bool一致、有限桶/变化即时/稳定节流、零目标属性读取。它不是GetLaningHarassTarget全筛选日志，不用allow=true推断后续必有安全英雄攻击。

默认新开关false，专项true，窄回退成对关闭TestSideLaneOngoingEffects，行为基线d297374/原配置02031158…。冻结313 Bot清单2AB4A4FE…、新配置92DBC154…；完整清单与开局前门见专项预登记。首局尚未开赛，运行API真值/独立机会/有效退出与兵线收益仍待实战，不按离线测试关闭职责。

## R186实测：来源能力缺失，正常友方反例未通过

[9113865972](BOT_MATCH_REGRESSION_9113865972.md)实际f0e87f8，10分−4353/XP−1055、双路源钱均确定亏、全段0死；4x值未可靠读回，不能作严格速度可比验收。Bonds期间共享owner采样不再strictSafe，SS220退行/221到点uncertified已有实效；unknown AfterYield带有效票的首拒过程仍未闭合，不凭缺日志验收。

66条活动Word instance打印的GetModifierSourceAbility methodType=nil/evaluated=false，未调用GetCaster/GetTeam；53最终ownership-unknown、13与其它hostile叠加。五段观测到的DK Word经回放确认友方（91.833–101.833、114.567–124.567、201.667–211.667、338.2–348.2、567.3–577.3），均有新接近ongoing-unknown拒绝；119.567仍原地收36，是不应忽略的反例。第六段414.833–424.833无effect调用，不补none/通过。缺下一步反事实预算，不能把全部损失算Word，但正常友方source成功路径实战未成立，不能关闭职责。

暂停依靠该未提供的API继续放权或以proxy宣称能力。下一版本先固定可得公开输入/未知代价和成对止损方案；不读回放真值、不把unknown当friendly或编DPS，也不只删除guard放开未建模敌伤。新职责未通过两局三机会/收益门，回退开关与d297374基线仍按合同。30窗/33停位和配送/首段进展独立责任已归档，不能用这次安全证书一致性代替整体对线改进。

## 下一纠正合同：资源准入局部回退不冒充安全证书

R186证明来源API缺失，继续以“必须识别来源才能任何新接近”放权会抑制原友方治疗行为。保留已生效的Bonds/current一致性；只将**资源接近与有有效票的返线重返**的准入，在精确受控条件下回退到d297374原Word受伤守门。原strictSafe证书与准入是两个含义，不以准入将未知来源改成friendly/none。

- 单一Observe仍fresh、无cache。只有自体观察完整、仅Word活动、其它已识别presence明确false、所有Word index/duration完整、自身团队可读、每个source getter均明确`missing-method/type=nil`时，才新增一次公开自体`WasRecentlyDamagedByAnyHero(2)`读取。近期受伤是准入事实，不是Word所有权；必须成功返回boolean false才准许legacy资源准入。true/缺失/异常均拒。
- 方法存在但返回nil、lookup/call错误、缺caster/team、duration/index异常、任何其它hostile都不得借这条回退。kind/evaluated/unknown理由保持原值，另存有actor、observedAt、basis、evaluated和recentBool的legacy admission事实；不升级strictSafe，不抵扣任何伤害。
- pure模型current仍constrained/strictSafe=false；只有明确资源/返线用途及全部path同新鲜准入事实才可恢复原准入，candidate仍strictSafe=false/effectsKnown=false。主动side-pressure/ranged-trade/duo英雄接触不消费回退。creep preview、最后Issue、原Move continuation与AfterYield资源hit/step同一入口消费；关闭原effect开关仍成对旧路。
- 原known/路径/可见资源、2.5秒、screen/刀权、24%/15%/8%及直接cue危险保持。native免退、KeepSelected、到点/过期安全完成继续只认strictSafe；准入不造出口、任务或租期。同clock新hurt/Bonds使最终Issue/续走失效，查询不续原票。
- 该回退**恢复旧盲区**：来源方法不存在且首个敌Word伤害跳点前、或recentHeroDamage返回false时，未量化敌Word下也可能准入资源接近。它不是完整敌Word杀伤防护；实际跳伤是否进入该recent API需下局同clock对照记录，不能把proxy当实测。阶段门仍看实效与代价，不因unknown减少宣称已修。

反证须包括：仅missing源/无近期伤准入但不严格安全；友Word+另一AA近期伤仍未知并拒；confirmed敌Word/Bonds/其它异常不回退；多instance任一非missing错误不借另一个missing；sameclock新伤、path漏准入、直接危险/必要动作、core及support重返、原native评分与off行为。沿原2秒，不新造宽限时间或对手例外。恢复的真实Move/补刀、误放敌Word风险及友方治疗经济代价都要按独立过程复核，未通过不关闭职责。

R187候选0988797312c48a502867ae5455b30bd5f8a8994e实现上述局部准入，adapter574/纯模型302/真实消费者67检查通过；冻结R186实际入口有明确旧红，不依赖正式测试内Git历史。当前、candidate和最终发令/续走已在真实生产消费者验证，不把准入提升成strictSafe；独立审查和最终干净409文件Lua5.1全套/diff通过、431文件冻结一致，不构建。客户端recentBool、跳伤与实际资源收益仍待实战，旧Word盲区仍按上文保留。
