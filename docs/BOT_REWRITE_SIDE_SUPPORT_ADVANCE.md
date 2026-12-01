# 边路辅助入场：冻结补丁与共享资格契约

故障编号：`SUPPORT-ADVANCE`。依据 [局部重写规范](BOT_REWRITE_POLICY.md)，R176、R178 两场可比局重复破坏“辅助前出时自身安全且掩护可兑现”的承诺，冻结此职责的阈值补丁，进入最小职责重写。R180补齐原始输入后候选已实施，代码`97a02797478caa82d77dc076115a5ea2d9f841a4`已推送；独立审核及干净Lua5.1全套通过，实战尚未验收。泉水返线修复是独立职责，不能算本故障已修。

最新R183候选`6cdfc754f5e8601207411fd0129f1a6cf0a137e5`纠正R182新增长途导航停位，已通过干净Lua5.1全套/398语法文件及diff、已推送，首局待进行；R181/R182均未通过共同经济承诺，稳定15分钟批次未开始。上述97a0279为首轮历史版本，不是当前待测代码。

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


## R180固定后的接管契约（实现前）

R180原始输入与两个危险/两个有效反例已存`temp_build/r180-support-advance-inputs.md`。接管开关`TestSideSupportAdvance`默认关闭；关闭即成对回到旧规划/发令/免退路径，线上专项配置另行开启。迁移仅为非核心边路既有对线期；600秒只是诊断/原施压窗口，不使已暴露安全资格瞬间失效。阶段结束仍检查实际已发退出的原固定期限，过期明确交接而不续租。核心尾刀、中路、必要channel/施法与已实际释放攻击不改。

共享纯资格接受当前actor位置与同一个原候选point，先判当前继续暴露，再判中途/终点；无新point仍能选择退出。生产层只用当前可见英雄、可见非英雄、公开最近目击和实际搭档位置样本；未知/过期不能当无风险。搭档仍mode1但实际向己塔退位、不在actor/原point前、失能、读条或无法在当前距离作用时，不算可兑现掩护。独立无控制且低风险的消耗不依赖掩护。可见控制直接瞄准actor/现有紧急风险不能靠搭档抹去。

时间与风险预算沿用原职责：Contact当前窗1.6秒；前进/路径窗最多2.5秒、到点+0.8秒；安全交易伤害上限24%（LaneTradeAgainst），双人接触且存在可达控制的危险门15%（CanAdvanceSideLaneStep）；退出沿用CanYieldTo的20%/35%与200/280/360/540步长、短撤最多3秒/到点+0.6秒。实际位移观测用现有ControlCue/Contact的0.38秒与45位移作取样/退位证据，超过当前1.6秒窗不继承旧趋势；不是把模式当轨迹。掩护的可作用时窗沿LaneContactPeel的0.85秒，计现有攻击恢复/转身/前摇或已知投射速度，缺投射来源不当瞬时。所有阈值写明既有来源，不为R180英雄另加例外。

原Lane先审当前位置，合格退出排在可选补反、消耗、拉野/勾兵和等待之前；必要已开始channel/施法先完成。退出复用原Lane的安全peel/yield执行器；无合格点明确交还既有Retreat，禁止把nil/lane当安全或发一个未经核实的逃跑点。三个返线/施压入口、RangedTrade step、AfterYield step、Contact、GetDesire和Retreat免退/shortYield/Keep共用此资格；旧入口只产候选，不再单独授权。只有实际发令后保存origin/原point/source/core/issuedAt/deadline，查询不造任务、不续期限；同一退出在重查与继续期间不得被重新入场回灌。

离线验收包含：R176/R178 core点安全不等于actor安全；R180 340.50与483.40同为敌点距575/580但core实际前置性不同；core仍mode1实际退位；满血已暴露且无新候选；必要channel结束后退出胜过可选反补；独立安全消耗、正常安全反补、核心LH、已释放攻击、紧急peel；可见召唤物/缺样本/过期/重复查询与固定deadline。历史未记录预算以unknown保留，不能把同构完整fixture伪称真实历史oracle。只测试通过仍为待实战验收，不认定故障已修。


实施仲裁边界：当且仅当**当轮新鲜、已知的actor当前危险**成立，Lane现有peel/短yield及原生存fallback首段均无合格解时，将同一决定交给已有native Retreat，以既有ABSOLUTE生存优先级选owner；保留更高紧急bid、TP与channel/施法。这个改动明确属于职责重写的owner交接，改变仲裁优先级，不是仅取消免退。unknown、旧票过期或无候选本身不触发该优先级。安全fallback只走原锚点方向、原540以内且同路径/控制/非英雄复核的首段。返回handoff请求不等于已执行，必须以实际Retreat mode/Move及后续效果验收；native路径的实战安全仍待验。


唯一执行器仲裁：当轮fresh known-current-unsafe且存在合格Lane出口时，仅原Lane使用既有ABSOLUTE生存等级，避免普通Attack=.95抢走旧.88的短撤；无合格Lane解时仅native Retreat使用同一等级。普通短撤仍.88，safe/unknown不因此提高欲望，更高紧急模式保留。号角后仍可能生效的opening返线/集合也必须让位于当前已证危险，号角前抢符不改。实际Move后才写原point回执；过期且actor已知安全时完成旧退出，恢复正常工作；保护必要cast/channel/TP。phase结束只重查并继续原已发point到原deadline，不能换点mint新lease。


实现补充：及时作用采用现有LaneContactPeel的0.85秒上限，普攻用GetAttackProDelayTime含恢复/前摇/弹道；投射物读取已有projectile_speed/blast_speed/speed，未知速度不当瞬时命中。伙伴真实正在施放可及时作用的能力可保留，不能因IsUsingAbility一律否决。当前非英雄伤害仅计已锁定/已发弹及明确可见接近的召唤物，不把正在打己方小兵的整波兵当TP落点风险；候选消耗前进另计可引仇恨预算。同clock按actor/可见敌/非英雄状态指纹共享风险，HP/可见性变化失效；可见威胁一次输出逐敌breakdown，避免逐敌重算。phase结束后的过期/到点但仍危险仅交接native，不创建下一段Lane租约；安全才完成，unknown不伪成功。

## 冻结候选与首局验收

实际代码如上，默认开关关闭，专项配置启用；关闭成对切回旧路径，完整回退基线为69056f3/配置A131B65D…，不重置工作区。干净候选排除他人术士/参数测试，394文件Lua5.1语法与check:offline全套、diff通过；生产真实入口56检查、纯模型39检查，生产print过滤与既有回归通过。首轮全套发现旧wave-conversion提取夹具缺新真实Move helper，已修夹具并重跑完整全套，不用总放行stub绕过。

实际返回的Lane/native Retreat竞价包含精确clock、旧值/原因/knownUnsafe；真实Move后退出回执包含原起点/目标/issuedAt/固定deadline，实际模式移动接手、安全完成与过期分开。变化竞价立即记录、稳定样本限频；不同实际退出的唯一终止事件不得被采样丢弃。候选（包括被否决者）输出原point及已计算路径预算，不重复规划或额外读取敌状态；历史575/580几何仍不冒充完整风险oracle。

首局R181预定10分钟、开兵前4倍速、取样后立即人工断开。机会按独立接触过程合并，不能按日志行数凑分母；既看已选退出，也复核允许前进/拒绝正常消耗的反例，确认source→实际bid→被选模式→原发令→位移/控制与后续兵线动作。尤其核对无安全点的native路径、满血辅助当前位置暴露、channel后可选反补、核心仍Lane却真实退位，以及原point前置核心的正常消耗。未知/缺机会不算成功。两场可比局至少三合格机会、至少2/3有实际安全效果、无同类结构/安全回归，才考虑关闭职责；上下路普通源收入、核心/团队状态及稳定15分钟门槛仍独立判断。


## R181首轮失败：先纠正共享资格再复测

比赛9113676093实际97a0279，十Bot/预horn4倍速，10分资产−2959/经验−737，双路普通源钱均确定落后；[完整复盘](BOT_MATCH_REGRESSION_9113676093.md)含20窗口、全部死亡与停位。新owner实际执行，不再是“没装载”；三独立闭环65–75/169–183/399–405秒，批准前进→潜在control无cover且估伤0→生存级退出→到点又前进。己两辅助全局英雄AA命中0。暂停候选复用，不把反复退行叫安全收益或按回执凑独立机会。

首断点是potential control被提升为当前knownUnsafe，当前1.6秒与候选travel+0.8短窗不一致；候选预算全部被当前0.7秒桶吞，不能填成实值证明。下一修复仍限此共享职责，区分可达能力风险与可信即时威胁，统一到点后暴露资格并隔离当前/候选/实际发令观测；不调伤害预算或增加英雄例外。R181三闭环、真实锤158伤、预算超限、SS电击有效输出及既有正常核心掩护均作反证。尚未修复/实战验收，稳定15批次未启动。

## R182候选：不强退与严格准入分开

候选行为`c480577df5ef06b87935c0acc1aa46a5f28d432d`，同一职责的资格/消费者纠正，不新建执行器。当前只有潜在可达控制且无掩护、伤害未过既有门时，返回`constrained/allow=true/strictSafe=false/knownUnsafe=false`：允许普通职责继续竞争，不给ABS退出，也不证明当前位置完全安全。候选point仍逐点审，未覆盖控制仍拒绝该可选前进。明确windup、24%伤害门、双接触+控制15%门不放松；缺失或未知仍handoff但不新增ABS。既有Contact真实敌意、核心尾刀、必要施法与TP保护保留。

`allow`不能作安全免退证书：Retreat shortYield/return-point提前返回在constrained下跳过、保留原评分；KeepSelected不因许可普通工作而压掉生存职责；退出票到期constrained明确释放而不标known-safe。号角后的opening在bid与Think均审原point及同tower，号角前抢符不改。

每个候选采样至少覆盖现有current的1.6秒，并计原arrival+0.8。有敌接触的可选短步若需求超过既有2.5秒上限，明确拒绝而非截短认证；安全长返线仍保留原point及原滚动路线检查，日志标`rolling-route`，不假称整段路的动作安全证书。未新增技能刚释放后的固定cover宽限；核心已释放保护的持续性仍待真实证据，不在本轮已修范围。

观测仅保存已算结果：current单桶、candidate有限source分桶；原point、滚动窗/完整性、core已求值子门、敌physical/estimate及实际调用window。已返回0与根本未调用(nil)分开，尚未证明敌魔法估伤API的0就是安全。三返回值及查询次数不因breakdown改变。真实Move后只可关联同clock、source、origin、point的已有资格memo，不匹配诚实记missing，不重算风险或取得动作所有权。

回归红例先在旧生产资格失败；真实旧消费者另复现5处压低评分/绕过candidate，正式测试无Git历史依赖、可在独立archive运行。新增顺序18、消费者23，原生产56/纯模型39及真实日志过滤回归通过；干净Lua5.1全套、396文件语法与diff通过；冻结418个bots/tests/game/scripts文件与检查树一致，均不含他人两份修改，不跑构建。几何与合成风险输入不冒充完整历史API预算。R182仍仅10分钟诊断，未开赛不计验证；正常消耗/真实风险反例、双路普通源金与核心/团队代价共同验收。


## R182实战：部分工作恢复，长途导航边界未闭合

比赛9113720812实际c480577，10分资产−2442/经验−761，双路源钱均确定亏。[复盘](BOT_MATCH_REGRESSION_9113720812.md)含18窗口、全部2死/28停位。潜在CC不再自动ABS且WL5/SS2次AA、拒candidate后补反均实效；尚未达到经济承诺，truecue本局无合格样本，不验收。新路径日志全部有值，已区分API未调用/0/正值；持续效果52伤未入当前预算是独立缺口，不把0误读零风险。

确定新回归为SS3.6–43.6远后方停位：opening长goal4k，四分点在4–15秒路程处而只看2.5秒，后3点聚合known=false、budgetComplete全true。不是时间cap拒；具体视野/地形/塔/最近目击未拆，未知不硬改safe。原长返线测试的全点known正例漏掉了此真实降级路径。暂停候选复用；下一纠正应同一planner明确保留原goal并产已核actual dispatch短段、唯一原Lane只Move该段、post-order回执双记录，GetDesire不造任务。短contact仍完整审原point，不能按长距离旁路控制；首段不合格要明确可执行交接或无路原因，不能无限等远端known。必须保留近端障碍/侧向导航、goal变化、真实危险、必要cast、pre-horn和核心旧命令反例。该纠正尚未实现，不把契约当已修。

## R183候选：原导航目标与实际接近段

本节是对上节失败的候选实现，不将上一局归档中的“尚未实现”倒填为已实战成功。白名单仅`opening-step/lane-return/return-bid/retreat-return/screen-return`；仅原非核心边路接管范围生效，默认开关关闭、专项开启。短接触/补反/施压即使很远也不得改成滚动路线旁路。核心、feature-off、local override、号角前抢符、既有恢复及必要动作的原顺序保留。

同一纯planner保留`intentGoal`，按既有2.5秒上限、0.8秒到点暴露预算及实际移速产有界`dispatchPoint`；本轮查询只审这个实际段的四个样本，真实Move也只发它。原目标不足一段时逐字保持。单精度Vector的两坐标ULP余量仅防原数值边界舍入反复拒绝，不是新战术距离；native实发点仍复核时间窗。几何滚动段不证明绕障路径真实ETA或全程安全。近段未知/不可通/危险则明确decline及已求值子门，未知不当safe/ABS；原控制流继续并不证明后备owner实际接手，需实战回执确认。

唯一原Lane `IssueQualifiedSupportMove`在每次真实发令前重新走同一共享资格，不借用同clock旧许可；HP、可见性或新施法变化不能被pose/goal缓存绕过。原返线Until50、Trace与CancelCamp在最后资格通过的onQualified阶段才执行，拒绝不产生这些副作用。实际Move后才建receipt，point为真实短段、intentGoal另存不可变副本；source/clock/origin/两点匹配才关联已算证据，查询不建/续租，段到点不当原goal已完成。当前危险退出与必要channel保护不被几何失败覆盖。

新接管的posthorn opening保护原`HasPendingLaningLastHit`及有真实target、未释放LastAttackTime、现有前摇/范围证据的laneShot/contactShot；释放或换目标后可移动，不按整攻击CD禁走。该护栏不改变核心、关闭开关、local、pre-horn的旧命令。

核心接兵仅加纯观测：`GetLaningCreepPosition`逐个原返回分支记录原已算range/distance/hold/rear/travel/LastSeen计数/真正nil原因，未求值保持unknown。模式中串联selected opaqueID→positionSeq→实际issued/declined；已有approachStep不得偷用旧seq。firing分支本已传`{hitCreep}`，不可误称它被全列表closest替换；一般setup才用全列表。Lua opaqueID不是录像实体handle，seq是调用号；目标/原因变化即时、稳态0.7秒采样，打印行不当机会。160/750、原风险模型、判断及查询次序不改，不另算风险、不读fog外状态。

旧whole-route真实Can+Issue红例已重放为近端known/远端unknown仍无Move；新实际短段/双点receipt及61边界、真实消费者23、位置观测144和既有回归定向通过，独立审查无阻断。完整干净结果与冻结SHA以专项预登记为准；阶段验收仍要求实战。核心430秒收入空窗、持续效果漏估、核心已释放保护持续性均未冒称本轮修好。

## R183实战：路线接通，接兵资格仍是独立断点

[比赛9113770423](BOT_MATCH_REGRESSION_9113770423.md)实际加载6cdfc75，预horn4倍速、十Bot；10:00.67净资产−2963/经验−1471，己4次计分死、敌0。上路普通兵源差[−2561,−841]确定落后，下路[−1508,+358]未知。人工结束延迟至末runtime633.03，尾部与10分钟统计分开，不声称准时或达标。

小Y旧后场40秒无Move回归本局消失：开局发的是已核近段，16.67到己T1附近；492.57泉区返线也连续实发短段，543.57电击兵及敌英雄、普通39金与545.43反补接续。仅一局、unknown-prefix后备owner仍未证，不满足两场验收。advance回执仍采样，未观察terminal不等于泄漏。

到线后34.67–48.67及156.67–172.67的小Y无AA/普通金/英雄伤害，原GetLaningCreepPosition实际先被hold-lastseen-veto拒绝；龙骑36.53333 seq108和190.83334 seq1377同门返回nil。LastSeen原函数含当前可见者，具体seenID本局未录，后续预算未求值，不能把它们补成安全零伤。正常同seq hold-point→issued、固定站位实际收202普通金、术士停位实际治疗142等反例保留。新接兵专项见[最小职责合同](BOT_REWRITE_LANE_CREEP_APPROACH.md)，不再调路由长度，也不全局修改LastSeen语义。
