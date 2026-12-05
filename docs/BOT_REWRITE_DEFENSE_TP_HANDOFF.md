# 已提交防守 TP：任务交接与唯一执行职责草案

## R264后继：提交前后必须使用同一现实需求

R256、R261及R264/9121094974反复出现cover提交即no-longer-needed释放；R264 WK6:42.63实际发TP、同钟任务结束，6:45.77落中后立即返回下路。原DefenseSubmission只验证primary存在和到场期限，GetDefenseTeleportDuty另要求同建筑实际/近场primary及可见英雄需求，候选可以先发一个自己所有者当帧不接受的TP。历史日志没有全部子门，不能断言每次具体失效的是距离还是英雄数。

冻结继续加竞价、宽限和按英雄例外，收拢“新鲜现实需求→最终物品提交→接单确认→原期限到场职责”的最小边界。三个普通防守来源的候选和最终发令共享同一原有需求与首动作期限资格；选择元数据携带原proposal，不由命名字符串重新猜。没有合格主清线者/可见威胁、原期限不足或候选到发令间已失效则不发TP、不写提交回执。回泉/正常返线及关闭试验的路径保留。

实际已提交后，若需求在传送modifier出现前消失，只在既有1秒接单窗口内保存cancel-on-land；看见channel继续保护原读条，到场已无需求就结束。未接单仍按原窗口终止；死亡、危险、高优先撤退、真实取消和原绝对期限优先，不延长任务、不强守空塔、不另发Move。先生产物品消费者旧红新绿，再核共享owner、正常近场/实际入场clearer、空塔、需求突变、无channel、取消、危险及关闭路径。实战验收仍看少一次无效跨路与实际兵源/安全收益。

行为`387f44b6105a17c64a3b249aa77f50c1f41f89c8`已推送并冻结。`J.GetDefenseTeleportDemand`收归原需求查询；`J.CanSubmitDefenseTeleport`同时检查候选和最终物品提交，不让物品选择过程丢失原proposal。最后落点/施法类型与原提案一致，新鲜预算保留原首动作耗时下界；失效不发令、不写实际TP回执。需求消失但物品已提交的情况按原1秒确认、原deadline和cancel-on-land走完，不重新申请时限。新增原因回执区分无人入场、无英雄威胁、无现实需求、预算不足等；历史R264没有这些子门，保持未知。

隔离旧生产源码在实际选中物品消费者上失败：候选到发令间需求已消失仍发TP；新代码39专项、149 Lua入口/472语法/2JS通过，1004份提交文件与受检树字节一致，八份他人WIP哈希不变，无构建。复审补齐最终目标身份及原首动作预算边界后全套重验通过。沿用原近场/已提交入场资格，未放宽读雾、安全或对手例外。首场R265已跑到10:01.93，普通防守TP提交、最终拒绝及候选拒绝均无回执，六次实际TP都是恢复回泉；无合格观察不能验收，也不能归因经济变化。至少两场三合格机会及边路普通源收益仍待验证。回退整条提交/需求/确认边界到e779b8f，不能只回退最终门或只留下元数据一半。

## R234后继：普通防守TP到场估时（ad216af已实现，未实战）

25次提交逐任务复核发现WK19:00.47与23:28.83的原任务余量仅5.11／4.88秒；两次均在同塔清线者已先提交后接着TP。前者19:05.63已到场却任务先按期限释放，后者23:33.83仍在原地且已过期，23:34.67样本才出现位移。原分配用4秒，目的地／初次动作用4.5秒，post-fight又可直接信任旧assignment ETA，未统一考虑同落点的连续TP读条。

只收归普通防守TP的时间估计：一份共享读条预算同时用于分配、早期有效动作、目的地检查及最终提交下界；近期友方实际卷轴提交和公开incoming按玩家去重，同落点继承连续TP的机械延迟，不读取敌方隐藏状态。提案不登记“已TP”；只有真实UseConsideredItem接收后发布近期卷轴记录，记录不是任务／租期／到场证明。固定原任务deadline，不加租约补救迟到；旧assignment的乐观ETA不能越过新鲜提交下界。关闭既有TestDefenseTPHandoff保持旧选择与读取。

先对真实物品提交链反证“缓存4秒却实际新鲜预算6.5秒仍提交”，再测相反边界、未提交／其它地点／过期／自身／敌方／重复观测、三个来源和原角色生命周期；最后复审同一时间模型所有消费者。完整读条及价值仍需恢复后实测；不得把25次全算无效，也不改变R234实际身份或延长所有任务。

状态：候选5d782a2已实施、干净离线通过并推送；R177待实战，尚未验收。故障编号 `DEF-TP-HANDOFF`，关联防守任务所有权；不把尾刀预测、回泉恢复或所有 TP 合并成同一故障。依据 [止补丁与局部重写规范](BOT_REWRITE_POLICY.md)，冻结继续调高防守/调低对线分数，重写实际防守 TP 提交后到任务结束这一段仲裁与执行边界。

## R176 已证事实与缺证

比赛 `9113445262`，实际代码 `c6c7279a5bdaa525a691150a2efd0be3ea3285ac`。证据为 `temp_build/console.9113445262.r176.log`，以及完整导出 `C:\Users\41028\AppData\Local\Temp\oha-round36-preflight\review-r176-9113445262` 的 `units.tsv`、`actions.tsv`。游戏时间原点 186.36668、开兵 tick 5230；镜像技能/物品日志中的阵营 0 不能凭英雄名分到己方。详见[本局报告](BOT_MATCH_REGRESSION_9113445262.md)。

| 窗口 | 已证链路 | 首个已确定的结构缺口 | 尚不能声称 |
| --- | --- | --- | --- |
| 龙骑 7:59.50 跨上→下 | 479.466 底塔计划 `primary=2/小Y, backup=4/龙骑, pending`，剩余 deadline 7.2366；479.50 提交 `post-fight-cover`。480.033 backup 消失、480.900 恢复、483.366 又无 backup。482.667 导出已在 4620,-6378；483.07 控制台已经是移动 action，483.57 到 4462,-6375。随后经中部返上，525.667 到 -5425,1551。 | 提交记录没有成为独立的、可执行的到场任务；动态 plan 的角色变化没有显式交接/终止回执。 | 不能只凭 `2:-1` 判定是 needsBackup 消失、候选不合格还是分配被另一前线占用；没有当次新鲜 Lane/Defend 竞价及分支回执，不能声称某一帧就是 .84 战胜 .80。 |
| 小Y 8:35.63 跨下→上 | 515.533 上塔计划 `primary=2/小Y, pending`，剩余 deadline 4.9300；515.63 提交同类 TP。517/517.600 仍为 primary。518.70 控制台位置已在 -6345,1616；519.667 导出确认落地。521.87 已回 Lane，522.57 已开始走，523.667 到 -6002,1274。 | 同一个没有持久执行契约的问题；到场后依赖当前 plan/模式重新竞争，没有从已提交任务继承职责。 | 后续没有 cover 日志不是“整个 plan 已不存在”的直接证据：现有 cover 日志只在 stamp 改变时输出，空计划也没有结束事件。 |

两人相关阶段 `GetLastAttackTime` 原始值不变（龙骑 583.7667、小Y 576.7000）；478–533 秒 `actions.tsv` 没有阵营明确为天辉、本人为这两英雄的伤害/击杀回执。这证明没有实际普攻释放或伤害兑现，不足以单独证明每个 TP 都不合理。掩护、救援、逼退可能不造成伤害，须有可见队友/威胁与实际执行证据另证。

## 当前入口与责任断裂

1. `jmz_func.lua:GetPostFightCoverage` 每 0.25 秒缓存并重建需求/候选，`BuildDefenseLanePlan` 选择 primary 和可选 backup；`GetPostFightDuty` 仅查询当期 plan。`building.ohaCoverOwner` 是当前选人偏好，不是 TP 已提交到实际行动的契约。
2. `ability_item_usage_generic.lua` 的 `post-fight`、`planned`、`routine` 三个防守 TP 来源都经过物品候选与安全验证；`UseConsideredItem` 实际发令后才调用 `followUp`。当前 `RememberDefense` 仅保存 `{lane, landing, time}` 到 `ohaLaneDefenseTP`，主要用于重复 TP 限制、反向 TP 与落地禁烟，没有绑定角色、建筑、绝对期限或后续执行。
3. `aba_defend.lua:GetDefendDesireHelper` 从当前 plan 生成一秒有效的 `ohaMidCover`，clear .83、cover .80；`DefendThink` 执行这个临时 guard，或走已有 outer assignment。两者都不是已提交 TP 的持久继承。
4. `mode_laning_generic.lua:GetDesire` 可独立提出返线（核心 .84、辅助 .68）、短退/接触等竞价。`ThinkLane` 还有返线/重新接兵等实际 Move 入口，没有查询已提交的防守 TP。当前引擎 mode/desire 日志不等于当次所有 fresh proposals，不能仅用静态分数解释 R176 每一帧。
5. Farm/Push/Rune 已有 `GetPostFightDuty` / `CanTakePostFightTrip` 接口；若新任务只拦 Lane 而这些接口仍只看瞬时 plan，任务仍可能被普通资源任务抢走。需复用同一任务资格，不能另建第二套分数或移动入口。
6. 现有 `outer_defense_tp_trace` 的 submitted/channel/landing 诊断仅覆盖 600–1500 秒，R176 两次在该窗口外；即使启用，也只是诊断，不是任务执行方。

## 最小完整职责与固定契约

迁移范围：**普通防守 TP 已实际提交后的所有权、到场行动、结束和交回**。三个防守来源复用同一任务；原生回泉、正常回线 TP、追击、英雄技能 TP、紧急高地响应暂不扩大迁移。提交前继续使用现有安全/路线/来源波兵判断；另补“落地后可做什么”的可证资格，不能用租约掩盖不值得发起的 TP。

候选只产出 proposal，不获得执行权。proposal 至少包含：`lane, building, role(clear/cover), landing, stage/anchor, source, evaluatedAt, firstActionDeadline, firstActionEvidence`。deadline 转为绝对游戏时间；不是每次重算都从 now 重新加时。clear 的 evidence 是可见波兵/攻击者及第一有效动作的可达时间；cover 是被保护队友、已见威胁、可到达的掩护位置/动作及为何需要第二人。只有“预计脚能到”不足以证明会产生防守作用。

**只有实际发令的 followUp 创建 task**：稳定 id、上述初始职责、提交时 origin/landing、submittedAt、绝对 expiresAt、phase。物品 Consider、GetDesire、影子评分不创建；未选中的 proposal 不留下占用。创建不能宣称 TP 已成功读条或到场。发令接口若不能直接确认接单，后续 channel/落地回执负责证实；未确认进入终止分支。

同一 bot 同时至多一个已提交防守任务。同一任务只允许 `DefendThink` 发防守 Move/Attack；技能/物品的既有安全和紧急职责保留，且不能被移动打断。任务初始 lane/building/role 是继承依据；当前 plan 可提供新的可见目标和撤销理由，不能因一次重排、owner 换人或漏采样静默删除任务。

## 状态推进、有效性与结束

| 状态 | 进入证据 | 保留/执行 | 离开条件 |
| --- | --- | --- | --- |
| submitted | 实际调用 TP 后的 followUp | 只保护刚发出的动作；不另发 Move，不计到场。 | 看见 teleport modifier→channel；若先观察到足够位移且接近 landing，可直接确认 landed；发令未接单、超期、死亡或安全抢占→终止。 |
| channel | 实际可见 teleport modifier | 保留动作和原始职责；普通返线不得取消。动态需求消失记录 cancel-on-land，不发返线动作去切断读条。 | modifier 结束后，用实际位移与落点接近共同确认 landed；原地结束→cancelled，不冒充成功落地。紧急保命可抢占并清理任务。 |
| landed / actionable | 实际落点证据，当前建筑仍有效 | 在原防线重新观察，只执行可达、安全、能在绝对期限内产生作用的清线/掩护；正常施法/攻击前摇保持。 | 首个动作已真实释放/施法执行，记录 first-effect；需求已完成/消失且无需继续掩护→complete；不安全、不可达、建筑毁、期限耗尽→明确终止。 |
| first-effect | 攻击释放/施法实际执行，或有证据的有效 cover | 效果不等于任务永不结束；仅在原窗口仍有压力时维持既有职责。 | 波兵清完、队友安全脱离、真实接班已到位、超期或安全抢占→结束。 |
| terminal | complete / cancelled / unsafe / invalid / expired / handed-off | 释放任务和其专属临时状态；不再保留竞价或阻挡正常任务。 | 后续重新进入须有新的实际 TP 提交，不能由旧 proposal 复活。 |

不强守空塔。没有波兵、没有仍需掩护的队友/威胁，应立即结束；若仍有真实清线或救援动作，则不能因 plan 暂时没选中本人而步行回原路。无法安全继续时允许撤退，不拿“完成一次攻击”压过保命。没有新观察不延长期限；数据缺失记录 unknown，不能当敌人不存在，也不能无限占用。

cover 不要求必须造成伤害：可见队友在危险窗口内获得实际控制/治疗/格挡保护，或在明确掩护站位下安全脱离，可作为效果证据；仅站着、移动或敌人自行走开不能自动标成功。无法证明效果记“执行过、效果未证”，与已判定无价值 TP 分开。

## 仲裁与执行接入

- 一个共享任务有效性查询同时服务 Lane.GetDesire、Lane.Think、Defend.GetDesire/Think，以及现有 `GetPostFightDuty` / `CanTakePostFightTrip` 对普通 Farm/Push/Rune 的约束。任务终止也用同一个谓词；避免一个入口保留、另一个入口释放。
- 活跃任务期间 Lane 在竞价时让出，Think 在第一个可能发令分支前再次让出，以覆盖模式切换滞后一轮的情况。Defend 按 task 的 lane/building/role 生成执行意图；其余防线不得为同 task 创建执行路。不再靠加高 .83/.80 解决 .84 或其它竞价。
- 任务活跃时，旧动态 post-fight guard/outer assignment 对这一职责只能供观察或被新执行路径取代，不能再独立发令。没有新任务时照旧走旧防守/对线，便于成对回退；不能先暂停旧路却没有新 owner。
- 合法抢占：死亡、实际紧急撤退/保命、不可避免的控制、明确更高优先级基地危机。新任务不能取消正在完成的必要施法/攻击。抢占要写结束 reason，而非仅将某分数置零。
- 终止/交接后当轮允许正常 Lane/Farm 等重新决策；清理只影响该 task 的状态。没有任务、未发 TP、单纯走到塔附近的英雄不受新租约约束，也不因已站在别路就强制转路。

最小代码接入位置：一个纯状态/资格模块及 J 适配器；三处防守 TP proposal/统一 followUp；Lane 竞价及 Think 入口；Defend 竞价及唯一执行入口；已有普通任务约束接口。`aba_defend.lua` 为生成代码，实施时同步 `typescript/bots/FunLib/aba_defend.ts`，遵守仓库源文件规范。无需重写英雄技能、整张地图调度、全部 TP 或尾刀公式。

## 观测与反证测试

状态变化或首个动作才打印一条：task id/source、原始 lane/building/role、phase、absolute deadline、当前任务资格和 reason、实际行动来源、目标、提交/读条/落地/first-effect/终止时间。额外保留静默重排前后的 plan owner 和候选拒绝 reason；不逐帧打印。trace 关闭不增加观察读取或订单。10 分钟专项也需回执，不能继续受旧 600 秒开始门限制。

必须先失败后通过的输入回放：

1. R176 龙骑：原角色 cover；提交、飞行中 plan backup 短暂消失、落地后再重排。任务必须继承；若仍有真实掩护动作由唯一 Defend 执行，若已无需要则明确 complete。不得只因 home=top 发返线 Move。
2. R176 小Y：primary 提交后短时间内到场；Lane 竞价或滞后一轮 Think 仍被调用。任务有效时不得发回下/中 Move；需求清完则当轮交回。
3. 只评估但未选中 TP；物品发令后无 channel/无跳跃；读条取消；原地 modifier 结束；不能创建永久 owner 或伪造 landed。
4. 提交后需求被真实清完；到场空塔；守护队友已经安全离开；合法继任者已实际到位。全部可结束，不能为兑现指标硬等或硬点人。
5. 目标死亡/塔毁、当前 landing 不安全、紧急撤退、数据过期、不可达及绝对期限到期；保证安全抢占、无续租、无双发。
6. 必要施法/当前攻击正在完成；不得由新任务移动切断。cover 没造成伤害但救援已执行的反例不能被统计为“无伤害所以错误”。
7. 无任务正常返线；回泉 TP、正常回线 TP、开局抢符、已有安全清线/掩护、Farm/Push/Rune 恢复，以及开关关闭后的旧路径。

保留的正常反例：现有 `test_7_42_mid_tower_response.lua` 已覆盖安全近处 clearer、不能清线但可及时掩护的 backup、实际到场后才交接、空波不召远程 TP、不可挽救建筑/不安全集结点不招人、安静前线释放与双前线不抢同一人。它们是离线契约，不是本方案已通过实战。R176 357.03 术士正常回线 TP 后，368.433 已对波兵和敌英雄产生链接伤害，属于未迁移的正常回线例；不能因两次防守空转禁用全部 TP。

## 放权、验收与回退

先同输入影子验证 proposal/任务状态及唯一执行者；影子不发令。然后只接管普通已提交防守 TP，旧执行路成对关闭；回退开关必须同时恢复旧路、移除新任务阻挡。实现提交与对局文档分开。使用 Lua 5.1 的相关失败回归、全套 `check:offline`、语法和 `git diff --check`，不用跑构建。

机会分母是有实际提交且有真实可执行职责的防守 TP；分别记录候选→提交→channel→landing→有用动作/合法结束与代价。计划已空、危险终止、无合格机会不冒充成功；缺少伤害也不自动算失败。记录实际离线时间、来源波兵损失、TP/耗蓝成本、到场后的第一有效动作或结束理由、是否仍重复跨地图返线。R176 两段固定为回放负例，不拿后续代码解释其运行结果。

按重写规范至少两场可比局、合计三次合格机会，至少 2/3 正确执行并产生实效，且无同结构冲突或明显安全回归，才可关闭此故障；样本不足继续待验证。对线专项的双边路收入、净资产/经验/死亡标准照常独立验收，不能把该任务契约通过当经济目标完成。

## 当前候选的落地范围与限制

`FunLib/defense_tp_handoff.lua`只管理固定期限的submitted/inflight/arrived/released生命周期；`J.CommitDefenseTeleport`只在真实item followUp创建，`J.GetDefenseTeleportDuty`统一查询原建筑现实需求。动态planner将有效已提交clear/cover保留在原角色，其余候选只补空角色，不能再招第三人或把同一个人派到另一前线。arrived只证明位移，onStation仍须实际可见clearAt在射程，移动不计首效。

三个普通防守TP来源均在Consider先核期限和第一动作预计到达，再允许提交。post-fight保留原evaluatedAt+deadline；planned匹配nextWave使用原expires，否则planned/routine以既有9秒接防窗与塔剩余寿命减1的较小值固定，绝不续期。原planned-cover没有保存被保护清线者，因此试验开启时明确拒绝no-protected-clearer，而不伪造primary或提交后立即丢任务；post-fight有原primary仍支持正常cover。保护者资格接受near场清线者或同建筑已实际提交且正在读条的clear任务；仅有动态计划承诺不算已入站。普通回泉/回线/紧急高地TP不迁移。

Lane两入口、既有Farm/Push/GetPostFightDuty/CanTakePostFightTrip、Rune统一objective门及普通Roam/TeamRoam共用同一资格。Defend沿原RunOuterTowerHold发令，TS/Lua同步；没有第二个Move入口。旧taskId guard在共享资格结束当轮清掉；必要施法、传送及基地危机保留。开关TestDefenseTPHandoff默认false，专项配置true，关闭同时解除新占用与恢复旧路径。

**未迁移例外必须实测**：镜像五英雄使用原生Attack，未找到已验证的设置模式/欲望API，不能把这项职责称作所有原生行为都已唯一接管。现有远程核心native chase screen只是特定双敌危险前冲的刹车；经既有安全门验证仍有效的刹车租约会明确抢占释放本任务，避免被普通Roam让出门压住，仍不覆盖近战/辅助/单敌所有追击。真实chrono/shrapnel逃离和基地/Retreat保护也保留。下一局必须跟踪task有效时是否被原生Attack带远、首个有效清线/掩护及任务释放，不把到场或代码回归写成实效。

观测只在任务状态/reason/模式或动作变化时记录原lane/building/role、绝对期限、距塔/可见波兵和当前目标；攻击释放单列回执，实际伤害、清波、掩护及漏波代价由完整录像另核。泉水停位另外只补同帧Think入口/动作门/disarm/TP冷却诊断，未确认API真值前不改行为。

候选`5d782a2bdaff616b0af94e4a6c790f5325babff8`：真实提交适配器先在旧版缺任务失败；新生命周期、执行者、真实J/Lane/角色预留和同步入站反例通过。排除他人两份修改的干净树Lua5.1全套check:offline、389文件语法及diff检查通过，未构建。冻结320个Bot/配置/指定测试文件与该通过树逐一归一化核对；专项配置哈希A131B65D…启用该成对开关。实战样本仍为零，不计已修闭环。
