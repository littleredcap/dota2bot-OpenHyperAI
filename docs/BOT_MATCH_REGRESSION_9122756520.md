# 第282局 9122756520｜Attack nil回退接口未过，资源消费增加不能验收

10分钟队差-1801／XP-1117；三路经济+488/-729/-1560、正补+12/-12/-2、反补-2/-14/+5，赏金0:5；上下普通源差区间[-334, 1122]/[-1031, 370]。计分阵亡（全录像）己:敌2:1，建筑死亡0。诊断局，原生Attack回退门槛失败且结束超时，不作规范复测或胜负样本。上述死亡计数为全录像2:1；0–10分钟为己1敌0。两路普通源均未知，稳定15分0。

实际行为`d0771d958221e60d33a3ae12c4bb9744fdb4d732`，客户端7010／Source11310915。有边框四分之一客户端、真人未分配/教练空。10:19:06 Workshop None后02:19:22.805UTC暂置，.37.340读回325/76；−89.83起点保留。首次控制台回车被user-input检测拒绝，刷新后−46.700确认新4/true/END/完整SHA/四V11/F11。原单次计时调用在300现实秒远程超时、内核随后重置；状态最后573.667。手动恢复连接并F11后10:28:01 USER/SourceTV。最后日志钟618.133只是记录上界内采样，实际录像末tick27460→12:25.93，不伪造10分结束；客户端保留。 日志最后观察618.133；人工按键时游戏钟未独立读回，12/06 10:28:01 USER与SourceTV完成，实际末tick27460、终点12:25.93。客户端保留。

## 版本、配置与归档

| 项 | 实际记录 |
| --- | --- |
| 冻结／离线 | r282-resource-handoff-v11-commit-frozen；157 Lua入口/487语法/2JS；1042文件与受检树字节一致；未构建 |
| 排除 | 八份受保护WIP哈希未变、不加载；行为与文档分开提交 |
| Bot清单／配置 | 1f1ca17564b55c874cc0cabeb9fdb502f02066f47ce224b35b99a33c6b093664；temp_build/r282-resource-handoff-v11-preflight/general.lua |
| 对手原始／活动清单 | 51fbbab24ea28dad045b9458d958b824699198d281caea8a7e4a452fb71595a0；df3dba0eacb3ca82c419cb67aea6cb9030180a8324a7ae4254dc9a913e146426 |
| 录像 | temp_build/abort-r282-9122756520.dem；21334577字节；0ead5fddcb252dd6eb79611deaab75e2b5d2fcf4118c6f04e17fcb165537fe72 |
| 控制台 | temp_build/console.9122756520.r282.log；43dd35de6ed6d1722ce779f4d30647afd0c935f07f95462cfb1c463438a165e3 |
| 固定配置 | 本地主机、双困难、十Bot；天辉本地1对夜魇固定1627071163；Fret/Buff关；真人未分配、教练空，独立观战；有边框四分之一窗口、不改系统分辨率、不微操 |
| 实际身份 | 0:骷髅王/下；1:火枪/中；2:术士/上；3:小Y/下；4:龙骑/上；5:火枪/中；6:龙骑/下；7:骷髅王/上；8:小Y/上；9:术士/下；35–105秒各70活体分路票 |
| 文件恢复 | {'operation': 'Restore', 'botTarget': 'D:\\workspace\\OpenHyperAI\\bots', 'clientOverride': False, 'opponentSelector': 'CB500FC53F39EEF815154BE8DFFB5944278EFFDCF1E1AAA2B33CB84BF76A7EA0', 'clientBuild': ['ClientVersion=7010', 'SourceRevision=11310915'], 'observedUtc': '2026-12-06T02:29:26.1196964Z'} |

## 五／十分钟与双向消耗

| 截点 | 资产己:敌（差） | XP己:敌（差） | 正补 | 反补 | 赏金 |
| --- | --- | --- | --- | --- | --- |
| 5:00.60 | 8142:7981（+161） | 7075:7023（+52） | 72:60 | 22:20 | 0:4 |
| 10:00.60 | 12673:14474（-1801） | 14128:15245（-1117） | 137:139 | 40:51 | 0:5 |

| 分钟／路 | 经济差 | 正补己:敌（差） | 反补己:敌（差） | 消耗己:敌（差） |
| --- | --- | --- | --- | --- |
| 5/上 | +456 | 28:24（+4） | 8:5（+3） | 3294:908（+2386） |
| 5/中 | -8 | 20:19（+1） | 4:8（-4） | 1047:474（+573） |
| 5/下 | -287 | 24:17（+7） | 10:7（+3） | 472:1492（-1020） |
| 10/上 | +488 | 65:53（+12） | 12:14（-2） | 8008:1593（+6415） |
| 10/中 | -729 | 31:43（-12） | 10:24（-14） | 3181:1566（+1615） |
| 10/下 | -1560 | 41:43（-2） | 18:13（+5） | 1961:7611（-5650） |

| 段 | 上己:敌 | 中己:敌 | 下己:敌 | 跨组己:敌 |
| --- | --- | --- | --- | --- |
| 0-5 | 3294:908 | 1047:474 | 472:1492 | 0:0 |
| 5-10 | 4714:685 | 2134:1092 | 1489:6119 | 0:41 |

赏金以五人分金包/账本守恒确认；拾取人、河道/经验符未确认。正补含野怪/召唤物。未到15/20/25，不计完整局胜负。

## 普通兵源、兵种、核心辅助及离线

| 段 | 上普通源差区间 | 下普通源差区间 |
| --- | --- | --- |
| 0–5 | [293, 776] | [37, 333] |
| 5–10 | [-627, 346] | [-1068, 37] |
| 0–10 | [-334, 1122] | [-1031, 370] |

源兵轨迹锁路线，不以收金位置代替来源；歧义保留区间，重叠上界不相加。上[-334,1122]、下[-1031,370]均未知，不取中值。10分钟数据完整，额外时段不混入收益；全录像动作/死亡另审。

| 段／源 | 确认己:敌 | 己领取 | 敌领取 |
| --- | --- | --- | --- |
| 0/top | 1116:746 | DragonKnight663、Warlock453 | ShadowShaman543、SkeletonKing203 |
| 0/bottom | 799:685 | ShadowShaman305、SkeletonKing494 | DragonKnight567、Warlock118 |
| 1/top | 1142:1214 | DragonKnight817、Warlock325 | ShadowShaman706、SkeletonKing508 |
| 1/bottom | 685:1102 | ShadowShaman202、SkeletonKing483 | DragonKnight538、Warlock564 |

| 段／源／方 | 近战 | 远程 | 旗手 | 车 | 未分种 |
| --- | --- | --- | --- | --- | --- |
| 0/top/2 | 545 | 180 | 391 | 0 | 0 |
| 0/top/3 | 254 | 288 | 124 | 0 | 80 |
| 0/bottom/2 | 703 | 96 | 0 | 0 | 0 |
| 0/bottom/3 | 510 | 46 | 129 | 0 | 0 |
| 1/top/2 | 547 | 97 | 303 | 63 | 132 |
| 1/top/3 | 478 | 263 | 387 | 0 | 86 |
| 1/bottom/2 | 331 | 144 | 210 | 0 | 0 |
| 1/bottom/3 | 401 | 246 | 396 | 59 | 0 |

| 同英雄 | 正补5→10己/敌 | 资产5→10己/敌 | XP5→10己/敌 | 远兵0–5/5–10己/敌 |
| --- | --- | --- | --- | --- |
| 龙骑 | [18, 47]/[15, 27] | [1845, 3371]/[1805, 3027] | [1235, 2498]/[1173, 2738] | [28, 101]/[16, 35] |
| 小Y | [8, 15]/[20, 37] | [1283, 1875]/[1631, 2909] | [1171, 2440]/[1363, 2656] | [32, 174]/[21, 76] |
| 骷髅王 | [16, 26]/[4, 16] | [1557, 2249]/[1317, 2387] | [1171, 2207]/[1152, 2725] | [28, 164]/[38, 18] |
| 火枪 | [20, 31]/[19, 43] | [1898, 2765]/[1906, 3494] | [2263, 4299]/[2230, 4541] | [41, 18]/[40, 51] |
| 术士 | [10, 18]/[2, 16] | [1559, 2413]/[1322, 2657] | [1235, 2684]/[1105, 2585] | [27, 61]/[19, 31] |

远兵为活体距本路活敌兵>1600采样，不是挂机/安全漏兵秒数。

## 候选实际覆盖

实际行为d0771d958221e60d33a3ae12c4bb9744fdb4d732，7010/11310915；0下WK/1中火枪/2上术士/3下小Y/4上DK。精确157Lua入口/487语法/2JS及Python，222控制器/98执行/32纯规划/24语义/48交接检查通过，未构建。八份保护WIP未变、不加载。
原生接口门槛失败：0–600秒unified-native-attack-bid共3406采样，含2460次value=nil，其中中火枪681次全部nil；五名Bot全部没有实际mode2。全事件也为0；对照R281实际Attack事件采样术士207/DK117/小Y84/中火枪20/WK3。不是3406个独立机会，也不单凭缺失推断每次都该进攻，但规定的正例门槛完全未满足，不能依赖nil返回原生。
V11把通用GetDesire注册到了包括中路的普通英雄；返回nil不等于缺省回调。测试只证明Lua返回值，未证明引擎的原生回退。上游项目文档的肯定表述应撤下。当前没有可重算未选中原生模式desire的已验证接口，不临时加竞价常数来掩盖该边界。
资源生产/消费确实触发：150–600秒side-shot-order37、核心26；26请求后2秒内有该英雄LastAttack推进，22个唯一后续目标由同英雄收取并联同源分金，3身份未知、1非英雄。时间上的释放不是同目标独占因果，也不能排除取消原生交战给补刀带来的混杂收益。
已记录250个接近start身份、4个等待期start身份，观察到的deadline变化0。它们是节流采样中的已接收身份，不是250次独立机会或成功。续接确有出现，等待限时不续；仍需在恢复原生交战后验证收益和代价，不能用字段不变代替资源到手。resource-handoff-review.json保留分组。
10分钟核心DK47/WK26=73，辅助术士18/小Y15=33；R281为核心41/辅助55。中火枪31对43，资产−729。上路总正补65:53、经济+488；下41:43、经济−1560。下路刀数接近仍有状态、价值兵、赏金和死亡成本，不能只查补刀精度，也不能把辅助刀数减少视为必然改善。
上消耗8008:1593、中3181:1566、下1961:7611。下路仍被持续消耗，WK7:24.10计分死；赏金0:5仍未解决。上源区间跨0，没有确认上下普通线钱同时领先。
计时工具在RPC单次300秒上限后未返回有效结束；状态最后9:33.667，恢复后才F11。已单独提交27a79e2/d854761：单段默认45秒、不得超过55秒，段结束可恢复同一log/target/beganAt/总墙钟上限，不能重新起表；保留最小化、输入拒绝、未知按键结果等原七类恢复回归。未来赛中只继续同一个checkpoint控制器，不在长调用里等到RPC超时。
导出后的XP复制因D盘0空闲中断。原录像/主state.tsv完整；哈希核对后R278–R281重复XP表改为同卷硬链接，R282未完成副本改为主表硬链接，读取路径和字节保留，回收约2.4GB。该故障发生在导出后，不能拿它解释赛中行为或早先RPC超时。
全29停位、全3计分死亡、14TP均复核；10分钟以后停位字段minimumEnemyWave=None是本复核活兵索引只覆盖0–600，不能写成实际没有兵。后段伤害/治疗仍来自完整actions.tsv。
全录像TP复核补录：旧工具误以602.5秒过滤，并遗漏录像终点仍在读条的记录。按实际录像终点重核后，本局14条（截断0），新增6条均在10分之后；不改变10分收入/死亡/验收结论。

## 带钟上下路决策窗口

| 钟／路／实体 | 可见断点与定位 |
| --- | --- |
| 0:40.73/上/5849707 | melee／collected；上近战DK正常收取；保留实际生产、发令、源分金的正常反例，不能把全部原生Lane接续称失败。 |
| 0:41.93/上/1214228 | ranged／enemy-deny；上首远程被反补，DK744距628、术士739距1025，尚未有效到位；首断在前置接近/当前风险资格，非到手末击精度。 |
| 2:01.33/上/12961751 | ranged／enemy-deny；上远程被反补，DK595距442、术士790距891；核前3秒候选/实际移动，不能由总消耗优势推断已经形成经济压制。 |
| 3:14.53/上/3278001 | ranged／enemy-deny；上远程被反补，DK满900距784、约28.5秒无主身普攻，术士满830距1044；本局已无原生Attack，是交战/原生接线混杂下的资源位置断点。 |
| 6:19.00/上/16648124 | ranged／enemy-deny；上远程被反补，DK满1010距224、3.8秒前释放，术士满890距505、0.7秒前释放；有出手不保证同兵到手，需对应目标血线/预测而非统一叫挂机。 |
| 8:46.93/上/4244985 | ranged／enemy-deny；上远程被反补，DK1229距10476正在恢复离线，术士满930距1176；核心离线覆盖和辅助位置是首个可见成本，不改末击伤害阈值。 |
| 1:13.73/下/6834286 | melee／collected；下近战WK正常收取，保留核心实际资源消费反例；当前攻击接口有混杂，不能以此关闭整体职责。 |
| 1:20.53/下/6374438 | ranged／uncollected-nonhero；下远程非英雄收取，WK586距762，小Y满690距624；两人未在可收位置，先核接近与可见控制预算。 |
| 2:51.80/下/952311 | flagbearer／uncollected-nonhero；下旗手非英雄收取，WK736距115、4.5秒无释放，小Y720距295、16.5秒无释放。近兵无输出窗口确在，限定目标/风险资格尚须细分，不据范围就宣称安全。 |
| 4:05.87/下/4638665 | flagbearer／uncollected-nonhero；下旗手非英雄收取，WK765距163、约20秒无释放，小Y满770距438、17.6秒无释放；优先核本波具体资源选择/等待和拒绝原因。 |
| 5:46.00/下/7423498 | siege／uncollected-nonhero；下大车非英雄收取，WK满980距9689回泉后离线，小Y651距292、4.6秒前释放；高价值兵覆盖成本，不归核心尾刀精度。 |
| 7:16.07/下/15991831 | melee／uncollected-nonhero；下近战非英雄收取，WK132距1918撤退、小Y满830距3173返线中；随后WK7:24.10死亡，核更早连续来伤/撤退时点及两人覆盖交接。 |
| 8:47.20/下/14502180 | flagbearer／uncollected-nonhero；下旗手非英雄收取，WK523距12476、小Y471距12653，两人泉区恢复；补给、承伤和同步离场是本路经济成本。 |
| 9:34.07/下/14731421 | flagbearer／uncollected-nonhero；下旗手非英雄收取，WK859距196、小Y满890距623；主身释放时钟约168.8/70秒未变。不能称问题全修；需在恢复原生Attack后查这段连续行动和资源选择。 |

14窗口按职责归并，不冒称独立bug；全图录像只用于复核，不给Bot额外安全许可。

## 全部停位候选、死亡、TP和关键刀

| 类型／钟 | 英雄／血量／距活兵 | 完整actions输出及复核 |
| --- | --- | --- |
| strict/0:03.60–0:19.60 | 龙骑 760/760→760/760；4921–8684 | {}；DK首波前远兵等线，无近资源分母。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 18} |
| strict/0:06.60–0:20.60 | 术士 750/750→750/750；5086–8309 | {}；术士首波前远兵等线。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 17} |
| strict/0:15.60–0:25.60 | 骷髅王 800/800→800/800；2162–5115 | {}；WK首波前远兵等线。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 11} |
| strict/5:24.60–5:35.60 | 骷髅王 257/980→840/980；9775–9958 | {}；WK泉区257→840真实恢复，非无事挂机。 仲裁采样{'kind=recovery reason=fountain-regeneration': 13} |
| strict/8:15.60–8:26.60 | 火枪 767/880→818/880；610–1571 | {'伤害': 283}；中火枪确认伤害283，正常输出反例；不能据停位叫无行动。 仲裁采样{} |
| strict/8:42.60–8:52.60 | 小 Y 268/890→801/890；8360–9080 | {'治疗': 432}；小Y泉区治疗432，真实恢复。 仲裁采样{'kind=recovery reason=fountain-regeneration': 12} |
| strict/8:43.60–8:53.60 | 骷髅王 363/980→897/980；8278–8924 | {}；WK泉区363→897，真实恢复。 仲裁采样{'kind=recovery reason=fountain-regeneration': 12} |
| strict/11:41.60–11:52.60 | 小 Y 930/930→930/930；未知–未知 | {'治疗': 19}；超出600秒：小Y治疗19；本次活兵距离索引缺失，不能称无兵。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 6, 'kind=nativeLane reason=ranged-staging-eligibility': 6} |
| drift/0:01.60–0:13.60 | 骷髅王 800/800→800/800；5763–9505 | {}；WK开场远兵等线。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 14} |
| drift/0:13.60–0:23.60 | 小 Y 690/690→690/690；3254–6163 | {}；小Y首波前远兵等待。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 12} |
| drift/0:30.60–0:41.60 | 骷髅王 800/800→562/800；43–214 | {'伤害': 88}；WK近兵43有伤害88/承伤323，有输出但被点代价大，不叫完全无行动。 仲裁采样{'kind=receive reason=continue-qualified-resource-contact': 2, 'kind=nativeLane reason=native-lane-continuation': 9, 'kind=receive reason=wave-contact-position': 1, 'kind=lastHit reason=qualified-resource-window': 1} |
| drift/0:46.60–0:57.60 | 龙骑 760/760→760/760；1073–3810 | {}；DK满血距活兵最小1073无输出，距离不能证明安全可补，需接近资格。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 8, 'kind=nativeLane reason=target-too-far': 4, 'kind=nativeLane reason=far-melee-no-screen': 1} |
| drift/1:07.60–1:17.60 | 小 Y 690/690→690/690；295–968 | {'伤害': 355}；小Y确认伤害355，实际输出反例。 仲裁采样{'kind=receive reason=continue-qualified-resource-contact': 2, 'kind=receive reason=wave-contact-position': 2, 'kind=protect reason=cast-queue-or-disabled': 1, 'kind=nativeLane reason=native-lane-continuation': 5, 'kind=nativeLane reason=ranged-staging-eligibility': 1} |
| drift/1:07.60–1:18.60 | 术士 750/750→750/750；444–607 | {'伤害': 201}；术士确认伤害201，实际输出反例。 仲裁采样{'kind=nativeLane reason=full-action-horizon': 3, 'kind=nativeLane reason=native-lane-continuation': 10} |
| drift/1:07.60–1:19.60 | 龙骑 760/760→705/760；68–191 | {}；DK近兵68无输出、承伤120；当前窗口需具体目标/拒绝明细，不能认已改善。 仲裁采样{'kind=nativeLane reason=no-resource-progress': 3, 'kind=nativeLane reason=actor-unavailable': 1, 'kind=nativeLane reason=full-action-horizon': 1, 'kind=nativeLane reason=native-lane-continuation': 8, 'kind=lastHit reason=qualified-last-hit': 1} |
| drift/1:23.60–1:33.60 | 骷髅王 630/840→668/840；273–840 | {}；WK近兵273无确认输出，无来伤不自动证明有合格目标。 仲裁采样{'kind=receive reason=wave-contact-position': 9, 'kind=nativeLane reason=native-lane-continuation': 2} |
| drift/1:26.60–1:37.60 | 龙骑 789/820→732/820；41–562 | {}；DK近兵41无确认输出、承伤127，是具体资源交接候选。 仲裁采样{'kind=nativeLane reason=paired-control-budget': 1, 'kind=nativeLane reason=no-resource-progress': 3, 'kind=nativeLane reason=full-action-horizon': 6, 'kind=nativeLane reason=damage-budget': 1, 'kind=survival reason=aggro-return-route-unavailable': 1, 'kind=protect reason=unreleased-resource': 1} |
| drift/2:35.60–2:48.60 | 小 Y 679/730→709/730；157–729 | {}；小Y近兵157无输出、承伤14；保留辅助资源/消耗机会候选，不认全部安全可补。 仲裁采样{'kind=nativeLane reason=ranged-staging-eligibility': 9, 'kind=nativeLane reason=support-uncovered-control': 1, 'kind=survival reason=no-qualified-support-exit': 1, 'kind=nativeLane reason=native-lane-continuation': 1, 'kind=nativeLane reason=support-unobserved-or-blocked-route': 3} |
| drift/3:10.60–3:27.60 | 骷髅王 900/900→920/920；1373–3768 | {'治疗': 27}；WK900→920、治疗27且距兵1373，恢复与位置成本，非对敌输出。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 17, 'kind=nativeLane reason=target-too-far': 2} |
| drift/3:17.60–3:27.60 | 小 Y 770/770→770/770；1489–1797 | {'伤害': 31}；小Y确认伤害31，有实际输出，不能称全程没有行动。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 11, 'kind=nativeLane reason=ranged-staging-eligibility': 1} |
| drift/4:49.60–4:59.60 | 骷髅王 670/920→717/920；145–239 | {'治疗': 138}；WK近兵145只有治疗138，没有确认伤害；治疗不当对敌消耗或收兵。 仲裁采样{'kind=nativeLane reason=full-action-horizon': 8, 'kind=nativeLane reason=observed-movement-blocked': 2, 'kind=protect reason=cast-queue-or-disabled': 1} |
| drift/9:31.60–9:42.60 | 小 Y 890/890→890/890；383–698 | {'伤害': 693}；小Y有确认伤害693，正常输出反例。 仲裁采样{'kind=survival reason=qualified-short-exit': 10, 'kind=nativeLane reason=ranged-staging-eligibility': 2} |
| drift/9:32.60–9:42.60 | 龙骑 1270/1270→1270/1270；260–450 | {}；DK满1270近兵260无确认输出，核目标选择和本波价值兵，不由满状态判合格。 仲裁采样{'kind=nativeLane reason=paired-control-budget': 2, 'kind=nativeLane reason=no-resource-progress': 7, 'kind=nativeLane reason=actor-unavailable': 2, 'kind=nativeLane reason=melee-no-screen': 1} |
| drift/10:12.60–10:24.60 | 龙骑 1106/1270→1160/1270；未知–未知 | {'治疗': 184}；超出600秒：DK治疗184/承伤66，活兵索引缺失，不能把None写成无兵。 仲裁采样{'kind=nativeLane reason=no-resource-progress': 3, 'kind=nativeLane reason=native-lane-continuation': 4, 'kind=nativeLane reason=actor-unavailable': 2, 'kind=receive reason=continue-qualified-resource-contact': 1, 'kind=receive reason=wave-contact-position': 3} |
| drift/10:28.60–10:40.60 | 术士 930/930→990/990；未知–未知 | {'治疗': 46}；超出600秒：术士治疗46，索引缺失，同上。 仲裁采样{'kind=nativeLane reason=support-uncovered-control': 5, 'kind=nativeLane reason=support-unobserved-or-blocked-route': 7, 'kind=nativeLane reason=support-actor-damage-budget': 1, 'kind=nativeLane reason=native-lane-continuation': 1, 'kind=lastHit reason=qualified-last-hit': 1} |
| drift/11:22.60–11:33.60 | 骷髅王 1040/1040→1028/1040；未知–未知 | {}；超出600秒：WK无确认输出、承伤15，具体兵和安全上下文待补，不能放入10分收益。 仲裁采样{'kind=receive reason=continue-qualified-resource-contact': 2, 'kind=nativeLane reason=no-resource-progress': 9, 'kind=receive reason=wave-contact-position': 1, 'kind=protect reason=unreleased-resource': 1} |
| drift/11:29.60–11:50.60 | 术士 990/990→990/990；未知–未知 | {}；超出600秒：术士长停位无输出，索引缺失，保留未解释候选。 仲裁采样{'kind=nativeLane reason=ranged-staging-eligibility': 6, 'kind=nativeLane reason=move-already-arrived': 8, 'kind=receive reason=qualified-experience-contact': 8} |
| drift/11:39.60–12:04.60 | 骷髅王 1040/1040→1040/1040；未知–未知 | {'治疗': 17}；超出600秒：WK有治疗17，非对敌输出；资源上下文未导入本索引。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 7, 'kind=nativeLane reason=target-too-far': 2, 'kind=nativeLane reason=tower-segment-crossing': 4, 'kind=nativeLane reason=far-melee-no-screen': 8, 'kind=receive reason=continue-qualified-resource-contact': 1, 'kind=nativeLane reason=no-resource-progress': 5, 'kind=nativeLane reason=no-target': 2} |
| drift/11:56.60–12:20.60 | 术士 990/990→990/990；未知–未知 | {}；超出600秒：术士长停位无输出，需相应后段波次上下文，不回填为10分问题。 仲裁采样{'kind=receive reason=qualified-experience-contact': 17, 'kind=nativeLane reason=move-already-arrived': 5, 'kind=nativeLane reason=no-target': 1, 'kind=nativeLane reason=ranged-staging-eligibility': 4} |

停位原包outputs为确认输出，damage为承受伤害；承伤不计输出。完整actions.tsv为输出存在性来源；全部{'strict': 8, 'drift': 21}共29候选已核，持续伤害/施法/恢复保留正常反例。

| 计分死亡 | 实际来伤与复核 |
| --- | --- |
| 7:24.10/骷髅王/方2 | 前20秒623；[{'actor': 'npc_dota_hero_warlock', 'spell': 'dota_unknown', 'damage': 312}, {'actor': 'npc_dota_hero_warlock', 'spell': 'warlock_shadow_word', 'damage': 240}, {'actor': 'npc_dota_hero_warlock', 'spell': 'warlock_imp_explode', 'damage': 58}, {'actor': 'npc_dota_hero_warlock', 'spell': 'skeleton_king_vampiric_spirit', 'damage': 11}, {'actor': 'npc_dota_hero_warlock', 'spell': 'warlock_fatal_bonds', 'damage': 2}]。WK7:04.60已有378/980、5688,−4382，7:09.60退至4565,−5148剩313；7:14.60剩140，7:19.60仅2，持续Word/普攻仍在，7:24.10计分死。前20秒623含术士普攻312/Word240/小鬼58等；撤退确有位移，问题是更早暴露和连续伤害预算，不是完全没走。 |
| 10:19.40/骷髅王/方2 | 前20秒717；[{'actor': 'npc_dota_hero_warlock', 'spell': 'warlock_shadow_word', 'damage': 222}, {'actor': 'npc_dota_hero_dragon_knight', 'spell': 'dragon_knight_breathe_fire', 'damage': 173}, {'actor': 'npc_dota_hero_dragon_knight', 'spell': 'dota_unknown', 'damage': 143}, {'actor': 'npc_dota_hero_warlock', 'spell': 'dota_unknown', 'damage': 105}, {'actor': 'npc_dota_hero_dragon_knight', 'spell': 'dragon_knight_dragon_tail', 'damage': 44}, {'actor': 'npc_dota_hero_dragon_knight', 'spell': 'dragon_knight_wyrms_wrath', 'damage': 16}, {'actor': 'npc_dota_hero_warlock', 'spell': 'skeleton_king_vampiric_spirit', 'damage': 14}]。超出600秒：WK9:59.60约534/1040仍在5336,−5965，10:04.60向5749,−5685接触剩472，10:09.60退时283，10:14.60仅5，10:19.40计分死。前20秒717含Word222/喷火173/DK普攻143等；不计入10分死亡，仍完整复核。 |
| 10:52.37/骷髅王/方3 | 前20秒540；[{'actor': 'npc_dota_warlock_golem', 'spell': 'dota_unknown', 'damage': 205}, {'actor': 'npc_dota_warlock_golem', 'spell': 'warlock_golem_flaming_fists', 'damage': 122}, {'actor': 'npc_dota_warlock_golem', 'spell': 'warlock_golem_permanent_immolation', 'damage': 90}, {'actor': 'npc_dota_creep_goodguys_melee', 'spell': 'skeleton_king_vampiric_spirit', 'damage': 69}, {'actor': 'npc_dota_hero_warlock', 'spell': 'warlock_imp_explode', 'damage': 44}, {'actor': 'npc_dota_creep_goodguys_melee', 'spell': 'dota_unknown', 'damage': 10}]。超出600秒：敌WK10:32.60仅333/1190，后向己方塔方向退，10:47.60仅18，10:52.37死于我方术士石头人持续伤害/普攻及兵伤。前20秒540；不是我方主身原生Attack恢复的证据，也不计入10分击杀收益。 |

| TP读条钟 | 英雄／方 | 结果与复核 |
| --- | --- | --- |
| 5:19.17–5:22.17 | 骷髅王／2 | {'t': 318.6, 'x': 4600, 'y': -6054, 'hp': 137} → {'t': 323.6, 'x': -7065, 'y': -6581, 'hp': 204}；WK137血回泉，204血实际落地，后有真实恢复。 |
| 6:37.00–6:40.00 | 火枪／3 | {'t': 396.6, 'x': 383, 'y': 206, 'hp': 254} → {'t': 400.6, 'x': 6752, 'y': 6240, 'hp': 212}；敌火枪254→212回泉成功。 |
| 7:10.47–7:13.47 | 小Y／2 | {'t': 429.6, 'x': -6366, 'y': -6266, 'hp': 747} → {'t': 434.6, 'x': 4266, 'y': -6375, 'hp': 830}；小Y747血起读回泉，830落地；若为状态重置须核蓝量及来伤，不单凭HP判无必要。 |
| 7:16.27–7:19.27 | 小Y／3 | {'t': 435.6, 'x': -5350, 'y': 5462, 'hp': 431} → {'t': 440.6, 'x': 6752, 'y': 6240, 'hp': 492}；敌小Y431→492回泉，成功。 |
| 7:41.97–7:44.97 | 骷髅王／2 | {'t': 461.6, 'x': -6978, 'y': -6141, 'hp': 980} → {'t': 465.6, 'x': 4745, 'y': -6184, 'hp': 980}；WK死后重生满980返下，实际落地。 |
| 8:27.33–8:30.33 | 龙骑／2 | {'t': 506.6, 'x': -6019, 'y': 5473, 'hp': 1111} → {'t': 511.6, 'x': 4378, 'y': -6058, 'hp': 1108}；DK1111→1108回泉，血量高不证明状态已足；需核蓝量/物品动机，不先认挂机。 |
| 8:39.03–8:42.03 | 小Y／2 | {'t': 518.6, 'x': 3599, 'y': -6096, 'hp': 217} → {'t': 522.6, 'x': -6619, 'y': -6336, 'hp': 268}；小Y217→268回泉后实际治疗。 |
| 9:23.10–9:25.53 | 骷髅王／3 | {'t': 562.6, 'x': -6137, 'y': 3242, 'hp': 465} → {'t': 566.6, 'x': -6035, 'y': 3341, 'hp': 337}；敌WK563.10起读、565.53状态段结束，观察位移/血量465→337；读条不足3秒，不能仅凭modifier消失称成功或被打断，保留结果待更细事件。 |
| 10:44.97–10:47.97 | 龙骑／3 | {'t': 644.6, 'x': 5598, 'y': -5070, 'hp': 795} → {'t': 648.6, 'x': -4748, 'y': 5594, 'hp': 956}；超出10分：敌DK10:44.97从下路TP上路，795→956血，有真实位移。 |
| 10:50.00–10:53.00 | 火枪／2 | {'t': 649.6, 'x': -214, 'y': -169, 'hp': 920} → {'t': 653.6, 'x': 4661, 'y': -6313, 'hp': 960}；超出10分：己火枪10:50.00从中路TP下路，920→960血，有真实位移，收益不计入10分截点。 |
| 10:50.17–10:52.37 | 骷髅王／3 | {'t': 649.6, 'x': -4626, 'y': 5534, 'hp': 46} → {'t': 653.6, 'x': -4442, 'y': 5546, 'hp': 0}；超出10分：敌WK10:50.17低血TP，10:52.37死亡且只小幅位移，未成功落地；与该次计分死亡合并复核。 |
| 10:51.03–10:56.03 | 术士／3 | {'t': 650.6, 'x': 5671, 'y': -5273, 'hp': 980} → {'t': 656.6, 'x': -4520, 'y': 5443, 'hp': 970}；超出10分：敌术士10:51.03向上路TP，5秒读条后真实落地；不能一律按3秒估到场。 |
| 10:56.53–10:59.53 | 小Y／3 | {'t': 655.6, 'x': -4236, 'y': 5333, 'hp': 25} → {'t': 660.6, 'x': 6752, 'y': 6240, 'hp': 213}；超出10分：敌小Y10:56.53低血回泉，25→213血，有真实位移。 |
| 12:13.60–12:16.60 | 骷髅王／3 | {'t': 733.6, 'x': -706, 'y': 2333, 'hp': 1330} → {'t': 737.6, 'x': 6508, 'y': -2607, 'hp': 1330}；超出10分：敌WK12:13.60从上半区TP下路，满1330落地，真实跨线。 |

| 关键刀提交 | 英雄 | 后2秒实际LastAttack推进 |
| --- | --- | --- |

旧native任务筛选0次提交（当前不使用该任务入口，不能推断全体攻击），0次有真实释放；释放不自动证明同实体收金。
预留17采样归并15目标：{'unknown': 4, 'core-collected': 9, 'nonhero-collected': 2}。仅选中辅助picker的观测，不冒充全部机会或安全许可。

## 补给实际到手及建筑

| 入包正增量钟 | 英雄／方 | 补给 |
| --- | --- | --- |
| 0:59.60 | 术士／3 | item_clarity +1 |
| 1:05.60 | 小Y／3 | item_clarity +1 |
| 2:19.60 | 火枪／3 | item_flask +1 |
| 2:36.60 | 火枪／2 | item_flask +1 |
| 4:10.60 | 骷髅王／2 | item_tango_single +1 |
| 5:02.60 | 骷髅王／3 | item_tango_single +1 |
| 5:23.60 | 骷髅王／2 | item_tango +3 |
| 7:18.60 | 小Y／3 | item_flask +1 |
| 8:37.60 | 术士／3 | item_flask +1 |
| 8:43.60 | 小Y／2 | item_tango_single +1 |
| 8:43.60 | 骷髅王／2 | item_tango +2 |

实际手上正增量为到手下界，不全当信使送达或已消耗；开局库存、魔棒充能不重复算。永久装备、明确HEAL、塔伤及其它金币原账见supporting-metrics.json/gold-summary.json。英雄塔伤{'5-10/2/npc_dota_hero_warlock': 42, '5-10/3/npc_dota_hero_skeleton_king': 16}，建筑死亡[]。

## 对照、首断和下一轮

R281→R282的10分队差+380→−1801、XP+1733→−1117；上−139→+488、中+839→−729、下−320→−1560。原生Attack回退失败，经济变化有策略混杂，不能按两局关闭RESOURCE-NATIVE-HANDOFF。稳定15分仍0。
ENGINE-ATTACK-NIL-FALLBACK / 缺省原生回调不等于Lua回调返回nil / 3406回调采样、五人mode2全缺，门槛正例0 / 停用该接管；7ea7265恢复原生Attack回调缺省，删除nil接管逻辑，保留独立接近/有限等待；新增回归检查回调必须不存在。尚未实战。
RESOURCE-NATIVE-HANDOFF / 连续接近、有限等待、实际末击 / 核心26请求→26后有释放→22唯一目标同英雄收取+源分金 / 组件有实际消费，但原生交战缺失是混杂，保留待验证。下一局V12先确认实际原生Attack恢复，再比较接近/等待/源收入，不宣称已统一全部原生仲裁。
Native Attack真正竞价控制仍未解决。不得继续依赖nil原生回退、动态切回调或硬抬竞价常数。若要接管，先设计完整且可验证的GetDesire/Think成对职责和阶段外正常交战后继；不再声称只接一个回调即可保留原生行为。
下WK4:05.87在旗手旁、5:46大车离场、7:24死亡、8:47双人泉区和9:34旗手旁无释放为具体对照点；恢复原生交战后重新核现有风险预算/资源目标/高价值兵选择。不能把所有近兵无输出都等同安全漏刀。
14带钟窗口（含上下正常收取反例）、全29停位、3死和14TP（含超时尾段6次）归档，原始本局冻结候选保持不变；行为回退与操作工具、复盘文档分别提交。下一局前保证空间、使用分段截停器。

证据：D:/workspace/OpenHyperAI/temp_build/r282-resource-handoff-v11-preflight、temp_build/review-r282-9122756520-analysis。使用现有编译录像工具、无构建。第一阶段未通过，稳定15分0。
