# 第275局 9122359346｜同V5未复现上路收入改善；核心仍存在Lua/原生双资源执行入口

10分钟队差-3464／XP-390；三路经济-1371/+37/-2130、正补-14/-2/-14、反补-15/-6/-8，赏金0:5；上下普通源至少亏258/363。计分阵亡己:敌4:1，建筑死亡0。正式10分钟样本；两路普通源都确定亏，未通过，不进入15分钟。R274邻近诊断的单局改善没有稳定复现。

实际行为`ddeb005ce3fad326d659d44453b9b3f381a1899e`，客户端7010／Source11310915。复用客户端；工坊05:16:38 None后21:16:51.692UTC暂置、.948精确读回323/76。−79.867/offset92955保存命令前快照；−54.8确认新4/true/END、完整SHA和四V5/F11。暖启动仅取前局日志5696619字节后的本次新增标签。数据截止600、结束控制target602，602.5触发、同一控制器241.725现实秒；无输入/刷新错误。独立观战，赛中无截图/微操。 602.5触发，12/06 05:23:19 USER与SourceTV完成，实际末tick23196、终点10:03.87。客户端保留。

## 版本、配置与归档

| 项 | 实际记录 |
| --- | --- |
| 冻结／离线 | r274-atomic-expert-v5-r2-commit-frozen；155 Lua入口/483语法/2JS；1029文件与受检树字节一致；未构建 |
| 排除 | 八份受保护WIP哈希未变、不加载；行为与文档分开提交 |
| Bot清单／配置 | d48eb4e3d51d09dc37d56caa23a9ccfe8df614c808c2ffc7980674125c76aa86；temp_build/r275-atomic-expert-v5-preflight/general.lua |
| 对手原始／活动清单 | 51fbbab24ea28dad045b9458d958b824699198d281caea8a7e4a452fb71595a0；df3dba0eacb3ca82c419cb67aea6cb9030180a8324a7ae4254dc9a913e146426 |
| 录像 | temp_build/abort-r275-9122359346.dem；17485963字节；f818f8693f6295d666836170eaee7a4db4b5c140fef15f02e4318b90f17444a2 |
| 控制台 | temp_build/console.9122359346.r275.log；73083d4d3bf831dff9d18a6cc8659bd3bbf8d2d8967b681d280b0af520eb7295 |
| 固定配置 | 本地主机、双困难、十Bot；天辉本地1对夜魇固定1627071163；Fret/Buff关；真人未分配、教练空，独立观战；有边框四分之一窗口、不改系统分辨率、不微操 |
| 实际身份 | 0:火枪/中；1:龙骑/上；2:骷髅王/下；3:术士/上；4:小Y/下；5:火枪/中；6:龙骑/下；7:骷髅王/上；8:小Y/上；9:术士/下；35–105秒各70活体分路票 |
| 文件恢复 | {'operation': 'Restore', 'botTarget': 'D:\\workspace\\OpenHyperAI\\bots', 'clientOverride': False, 'opponentSelector': 'CB500FC53F39EEF815154BE8DFFB5944278EFFDCF1E1AAA2B33CB84BF76A7EA0', 'clientBuild': ['ClientVersion=7010', 'SourceRevision=11310915'], 'observedUtc': '2026-12-05T21:23:31.5931782Z'} |

## 五／十分钟与双向消耗

| 截点 | 资产己:敌（差） | XP己:敌（差） | 正补 | 反补 | 赏金 |
| --- | --- | --- | --- | --- | --- |
| 5:00.67 | 6966:8483（-1517） | 6723:6957（-234） | 55:58 | 17:24 | 0:4 |
| 10:00.67 | 11152:14616（-3464） | 14836:15226（-390） | 109:139 | 31:60 | 0:5 |

| 分钟／路 | 经济差 | 正补己:敌（差） | 反补己:敌（差） | 消耗己:敌（差） |
| --- | --- | --- | --- | --- |
| 5/上 | -873 | 14:24（-10） | 4:9（-5） | 2526:3124（-598） |
| 5/中 | +184 | 20:18（+2） | 5:8（-3） | 1690:581（+1109） |
| 5/下 | -828 | 21:16（+5） | 8:7（+1） | 1024:2867（-1843） |
| 10/上 | -1371 | 40:54（-14） | 8:23（-15） | 8467:6753（+1714） |
| 10/中 | +37 | 35:37（-2） | 11:17（-6） | 3720:1867（+1853） |
| 10/下 | -2130 | 34:48（-14） | 12:20（-8） | 3051:9516（-6465） |

| 段 | 上己:敌 | 中己:敌 | 下己:敌 | 跨组己:敌 |
| --- | --- | --- | --- | --- |
| 0-5 | 2526:3124 | 1690:581 | 1024:2867 | 0:0 |
| 5-10 | 5941:3629 | 2030:1286 | 2027:6649 | 33:0 |

赏金以五人分金包/账本守恒确认；拾取人、河道/经验符未确认。正补含野怪/召唤物。未到15/20/25，不计完整局胜负。

## 普通兵源、兵种、核心辅助及离线

| 段 | 上普通源差区间 | 下普通源差区间 |
| --- | --- | --- |
| 0–5 | [-673, -288] | [-45, 156] |
| 5–10 | [-478, 30] | [-1128, -519] |
| 0–10 | [-1151, -258] | [-1173, -363] |

源兵轨迹锁路线，不以收金位置代替来源；歧义保留区间，重叠上界不相加。同V5未复现R274上源确定正；0–10上[-1151,-258]、下[-1173,-363]均确定亏。下路合计少14、WK18/小Y16，辅助并非每局大量抢刀；不能只修分配而忽略双方合计收入。

| 段／源 | 确认己:敌 | 己领取 | 敌领取 |
| --- | --- | --- | --- |
| 0/top | 518:915 | DragonKnight306、Warlock212 | ShadowShaman562、SkeletonKing353 |
| 0/bottom | 753:632 | ShadowShaman425、SkeletonKing328 | DragonKnight398、Warlock234 |
| 1/top | 977:1116 | DragonKnight367、Warlock610 | ShadowShaman503、SkeletonKing613 |
| 1/bottom | 405:1281 | ShadowShaman120、SkeletonKing285 | DragonKnight902、Warlock379 |

| 段／源／方 | 近战 | 远程 | 旗手 | 车 | 未分种 |
| --- | --- | --- | --- | --- | --- |
| 0/top/2 | 366 | 152 | 0 | 0 | 0 |
| 0/top/3 | 512 | 137 | 266 | 0 | 0 |
| 0/bottom/2 | 702 | 51 | 0 | 0 | 0 |
| 0/bottom/3 | 406 | 94 | 132 | 0 | 0 |
| 1/top/2 | 293 | 144 | 424 | 72 | 44 |
| 1/top/3 | 557 | 296 | 263 | 0 | 0 |
| 1/bottom/2 | 145 | 48 | 212 | 0 | 0 |
| 1/bottom/3 | 410 | 341 | 530 | 0 | 0 |

| 同英雄 | 正补5→10己/敌 | 资产5→10己/敌 | XP5→10己/敌 | 远兵0–5/5–10己/敌 |
| --- | --- | --- | --- | --- |
| 龙骑 | [9, 21]/[11, 33] | [1261, 2080]/[1965, 3472] | [1044, 2364]/[1174, 2660] | [33, 55]/[22, 52] |
| 小Y | [12, 16]/[15, 29] | [1358, 1911]/[1836, 2720] | [1222, 2274]/[1396, 2866] | [14, 158]/[23, 32] |
| 骷髅王 | [9, 18]/[9, 25] | [1253, 1891]/[1488, 2869] | [1169, 2405]/[1396, 2689] | [23, 146]/[20, 48] |
| 火枪 | [20, 35]/[18, 37] | [1904, 3132]/[1720, 3095] | [2159, 5182]/[1845, 4041] | [34, 52]/[94, 65] |
| 术士 | [5, 19]/[5, 15] | [1190, 2138]/[1474, 2460] | [1129, 2611]/[1146, 2970] | [36, 59]/[26, 80] |

远兵为活体距本路活敌兵>1600采样，不是挂机/安全漏兵秒数。

## 候选实际覆盖

ddeb005/7010/11310915与R274相同冻结；本局真实槽位0中火枪/1上DK/2下WK/3上术士/4下小Y。155入口/483语法/2JS、139控制器和32纯规划检查为同一冻结结果，未对未改代码反复跑构建。八WIP未改、不加载。
上路0–10消耗8467:6753（+1714），仍普通源确定亏；下3051:9516（−6465）且核心两次计分死亡。中路消耗3720:1867、经济+37、经验+1141。不能把消耗总量高直接等同压制经济，持续追击/恢复与每波接触分别看。
核心资源仍有两套实际入口：Snapshot.Capture对core调用旧GetLaningLastHitTarget/GetLaningDenyTarget，随后统一执行器IssueLaningAttack；只有未选Lua目标时再给nativeLane。这不等于原生独占核心补刀。当前能直接确认的是混合执行与频繁交接，不能据源码 alone 断言每笔损失都由此造成。
采样到DK91、WK135个不同receive移动回执，包含目标变化及重复点；不是所有发令次数、更不是全部错误数。WK1:12.93的Lua尾刀342到1:13.4兵死未推进真实LastAttack；随后原生Lane动作4但无释放。该兵的早期shot详细观察门从150秒才开始，不能补造1:13前的精确队列目标。
DK1:19.63实际LastAttack后到2:27附近近兵持续未推进，有原生Lane、短退、技能交替。WK6:36.70尾刀645，6:36.97仍unreleased-resource，6:37.17已变普通移动646且兵不可见、未释放。后者移动可能发生在兵已死后，不能硬称移动就是死因。反例：WK4:38.17→4:38.77的后继移动前LastAttack已推进，不算打断尾刀。
R273的Clear/Queue分裂由V5共同入口封闭，但两局仍有普通源失败；该修复不自动解决站位/核心尾刀所有权。下一职责是完整核心资源交接：普通核心尾刀/反补只保留原生，OHA保留独立且新鲜合格的安全接近/短退/勾兵/消耗与恢复，辅助现有资源/拉野不删除；接受接近后固定短段，不按每次移动的兵坐标重开指令。
全部21停位候选含2个中路正常对照、5双方计分死亡与11TP已按完整actions复核。只读public own-state，不让录像全图敌位置进入Bot资格。未出现的精确施法中途竞争仍标未验证。

## 带钟上下路决策窗口

| 钟／路／实体 | 可见断点与定位 |
| --- | --- |
| 0:40.00/上/13747367 | melee／uncollected-nonhero；DK满760已距121且1.2秒前释放、术士0.33秒前释放，仍本兵未收；保留正常动作但错目标/到点的反例。 |
| 2:51.93/上/10863501 | ranged／uncollected-nonhero；DK638/840距942、19.5秒未释放，术士满790距1278；双方未及时接触远程。 |
| 4:12.87/上/14303303 | melee／uncollected-nonhero；DK809/900距152、13秒未释放，术士满830距431，近兵低输出仍存在。 |
| 5:02.07/上/3588583 | melee／enemy-deny；DK4:55死亡后尸体距325，术士满830距552且近期释放；先算死亡导致核心缺位，不能叫活体塔下挂机。 |
| 8:11.20/上/4735971 | melee／enemy-deny；DK7:55再次死亡后尸体距924，术士满930距769、11秒未释放；辅助覆盖仍不及时。 |
| 9:47.53/上/10439036 | flagbearer／uncollected-nonhero；DK630/1070距2459，术士满880距971、39秒未释放；核心恢复/辅助覆盖同时落后。 |
| 0:48.60/下/2294924 | melee／enemy-deny；WK723/800距115、1.13秒前释放，小Y满690距302、1.47秒前释放，仍被反补，不能归因只是不在场。 |
| 3:02.53/下/10945512 | melee／enemy-deny；WK2:55死亡后离兵2970，小Y696/750距438、2秒前释放，核心缺位的刀权允许与实际收刀要分别核。 |
| 4:42.20/下/8421790 | melee／uncollected-nonhero；WK564/920距153、3.67秒前释放，小Y满790距357，近兵仍漏，本兵原生/Lua目标与预测窗口需连续追。 |
| 5:04.40/下/4016152 | ranged／enemy-deny；WK508/920距673、25.87秒未释放，小Y750/830距770，双方仍未赶上远程。 |
| 7:17.87/下/5734668 | melee／uncollected-nonhero；WK390/980距1562、35秒未释放，小Y505/830距1663，双方持续恢复/退离，安全重返与漏线代价分开。 |
| 9:40.13/下/5670689 | melee／uncollected-nonhero；WK9:31死亡后离兵2014，小Y636/890距619、30秒未释放；不能用中路领先掩盖下路后段成本。 |

12窗口按职责归并，不冒称独立bug；全图录像只用于复核，不给Bot额外安全许可。

## 全部停位候选、死亡、TP和关键刀

| 类型／钟 | 英雄／血量／距活兵 | 完整actions输出及复核 |
| --- | --- | --- |
| strict/0:02.67–0:19.67 | 术士 750/750→750/750；5099–9095 | {}；术士开局满血远兵，无本窗尾刀分母。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 18} |
| strict/0:06.67–0:20.67 | 龙骑 760/760→760/760；4904–8223 | {}；DK开局满血远兵，分开观察接触前等待。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 16} |
| strict/5:14.67–5:24.67 | 小 Y 695/830→565/830；1630–2533 | {}；小Y695→565、距兵1630–2533且未输出，确有接触/受压成本。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 11} |
| strict/5:47.67–5:58.67 | 骷髅王 287/980→875/980；8326–9302 | {}；WK低血回泉287→875，实际恢复，不算安全漏兵挂机。 仲裁采样{'kind=recovery reason=fountain-regeneration': 13} |
| strict/5:59.67–6:12.67 | 小 Y 224/830→743/830；8897–9627 | {}；小Y低血回泉224→743，实际恢复。 仲裁采样{'kind=recovery reason=fountain-regeneration': 14} |
| strict/6:28.67–6:38.67 | 术士 890/890→890/890；710–1255 | {}；术士满血距兵710–1255、10秒无输出，保留辅助近线低输出候选。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 12} |
| strict/6:29.67–6:47.67 | 龙骑 738/1010→915/1010；218–1467 | {'治疗': 197}；DK距兵218–1467，治疗197，恢复与覆盖同时审查。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 21} |
| strict/8:01.67–8:13.67 | 骷髅王 264/980→905/980；8710–9086 | {'治疗': 5}；WK泉区264→905，治疗存在，不能叫原地空等。 仲裁采样{'kind=recovery reason=fountain-regeneration': 12, 'kind=protect reason=cast-queue-or-disabled': 2} |
| strict/8:10.67–8:21.67 | 小 Y 252/830→718/830；9470–9846 | {}；小Y泉区252→718，确有恢复。 仲裁采样{'kind=recovery reason=fountain-regeneration': 12} |
| strict/9:28.67–9:38.67 | 术士 850/880→880/880；786–883 | {'伤害': 1546}；术士末段伤害1546，实战输出而非挂机。 仲裁采样{'kind=protect reason=cast-queue-or-disabled': 11} |
| drift/0:13.67–0:25.67 | 小 Y 690/690→690/690；2922–6157 | {}；小Y开局远兵，无已在射程的尾刀。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 13} |
| drift/0:13.67–0:26.67 | 骷髅王 800/800→800/800；2148–5674 | {}；WK开局远兵，同上。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 15} |
| drift/0:26.67–0:36.67 | 火枪 660/660→660/660；318–389 | {}；中火枪满血距兵318–389、10秒无输出，是未迁移中路正常/机会对照，不能强行归因统一边路。 仲裁采样{} |
| drift/0:30.67–0:46.67 | 骷髅王 800/800→720/800；72–212 | {}；WK首波近兵72–212，16秒无输出且掉80血；早期接触/目标转换仍有明显成本。 仲裁采样{'kind=receive reason=wave-contact-position': 5, 'kind=nativeLane reason=native-lane-continuation': 12, 'kind=drag reason=qualified-creep-aggro': 1} |
| drift/2:46.67–2:57.67 | 龙骑 607/820→683/840；101–304 | {'治疗': 190}；DK近兵101–304、治疗190，恢复期间释放取舍保留。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 10, 'kind=receive reason=wave-contact-position': 1, 'kind=nativeLane reason=resource-timing-reservation': 1} |
| drift/2:48.67–2:58.67 | 术士 790/790→830/830；439–3868 | {'伤害': 56}；术士有伤害56且距兵迅速拉开，不能将所有位移小算完全无动作。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 8, 'kind=receive reason=wave-contact-position': 3} |
| drift/3:16.67–3:28.67 | 小 Y 762/790→790/790；296–988 | {}；小Y满血近兵296–988、12秒无输出，辅助覆盖/刀权待核。 仲裁采样{'kind=receive reason=wave-contact-position': 7, 'kind=nativeLane reason=native-lane-continuation': 7} |
| drift/3:35.67–3:45.67 | 小 Y 702/790→739/790；279–516 | {}；小Y702→739且近兵279–516、10秒无输出，同职责候选，不冒称独立新bug。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 6, 'kind=receive reason=wave-contact-position': 5} |
| drift/3:56.67–4:08.67 | 火枪 750/800→800/800；282–359 | {}；中火枪750→800、近兵282–359，无输出属对照，不改中路逻辑。 仲裁采样{} |
| drift/5:13.67–5:25.67 | 骷髅王 567/980→427/980；1523–2843 | {}；WK567→427且距兵1523–2843，正在远离/接触不足，必须保留受压代价。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 13} |
| drift/7:28.67–7:40.67 | 龙骑 1010/1010→620/1010；132–735 | {'治疗': 342, '伤害': 628}；DK满1010→620且有治疗342/伤害628，实际交战不叫挂机；随后7:55死亡另查退离。 仲裁采样{'kind=nativeLane reason=native-lane-continuation': 11, 'kind=survival reason=existing-lethal-commitment-exit': 1, 'kind=protect reason=cast-queue-or-disabled': 1} |

完整actions.tsv为输出存在性来源；全部{'strict': 10, 'drift': 11}共21候选已核，持续伤害/施法/恢复保留正常反例。

| 计分死亡 | 实际来伤与复核 |
| --- | --- |
| 2:55.33/骷髅王/方2 | 前20秒660；[{'actor': 'npc_dota_hero_dragon_knight', 'spell': 'dota_unknown', 'damage': 216}, {'actor': 'npc_dota_hero_warlock', 'spell': 'dota_unknown', 'damage': 201}, {'actor': 'npc_dota_hero_warlock', 'spell': 'warlock_shadow_word', 'damage': 111}, {'actor': 'npc_dota_hero_dragon_knight', 'spell': 'dragon_knight_dragon_tail', 'damage': 44}, {'actor': 'npc_dota_hero_dragon_knight', 'spell': 'skeleton_king_vampiric_spirit', 'damage': 42}, {'actor': 'npc_dota_hero_dragon_knight', 'spell': 'dragon_knight_wyrms_wrath', 'damage': 40}, {'actor': 'npc_dota_hero_warlock', 'spell': 'warlock_fatal_bonds', 'damage': 6}]。WK2:35为426/820，二人普攻417+Word111等；先退出但最终36血持续伤害死亡，不能称无位移。 |
| 4:55.43/龙骑/方2 | 前20秒1303；[{'actor': 'npc_dota_hero_skeleton_king', 'spell': 'dota_unknown', 'damage': 407}, {'actor': 'npc_dota_hero_shadow_shaman', 'spell': 'shadow_shaman_ether_shock', 'damage': 274}, {'actor': 'npc_dota_hero_skeleton_king', 'spell': 'skeleton_king_hellfire_blast', 'damage': 260}, {'actor': 'npc_dota_hero_shadow_shaman', 'spell': 'dota_unknown', 'damage': 213}, {'actor': 'npc_dota_hero_shadow_shaman', 'spell': 'shadow_shaman_shackles', 'damage': 72}, {'actor': 'npc_dota_creep_badguys_melee', 'spell': 'dota_unknown', 'damage': 46}, {'actor': 'npc_dota_creep_badguys_flagbearer', 'spell': 'dota_unknown', 'damage': 22}, {'actor': 'npc_dota_creep_badguys_ranged', 'spell': 'dota_unknown', 'damage': 9}]。DK4:35满950，20秒1303伤害，WK普攻407/晕260、小YQ274/普攻213，退出太晚或接触过深需连续核。 |
| 7:42.70/火枪/方3 | 前20秒597；[{'actor': 'npc_dota_hero_sniper', 'spell': 'sniper_shrapnel', 'damage': 242}, {'actor': 'npc_dota_hero_sniper', 'spell': 'sniper_assassinate', 'damage': 205}, {'actor': 'npc_dota_hero_sniper', 'spell': 'dota_unknown', 'damage': 150}]。敌火枪7:23为451/880，榴弹242+暗杀205+普攻150，TP中阵亡；中路未迁移的正常击杀反例。 |
| 7:55.63/龙骑/方2 | 前20秒1405；[{'actor': 'npc_dota_hero_skeleton_king', 'spell': 'skeleton_king_hellfire_blast', 'damage': 301}, {'actor': 'npc_dota_hero_shadow_shaman', 'spell': 'dota_unknown', 'damage': 295}, {'actor': 'npc_dota_wraith_king_skeleton_warrior', 'spell': 'skeleton_king_bone_guard', 'damage': 269}, {'actor': 'npc_dota_hero_skeleton_king', 'spell': 'dota_unknown', 'damage': 241}, {'actor': 'npc_dota_hero_shadow_shaman', 'spell': 'shadow_shaman_ether_shock', 'damage': 183}, {'actor': 'npc_dota_hero_shadow_shaman', 'spell': 'shadow_shaman_shackles', 'damage': 72}, {'actor': 'npc_dota_creep_badguys_ranged', 'spell': 'dota_unknown', 'damage': 17}, {'actor': 'npc_dota_creep_badguys_flagbearer', 'spell': 'dota_unknown', 'damage': 17}, {'actor': 'npc_dota_creep_badguys_melee', 'spell': 'dota_unknown', 'damage': 10}]。DK7:35为916/1010，WK晕301+小Y普攻295+骷髅269等1405；其前有真伤害/治疗，不能叫静止等死。 |
| 9:31.37/骷髅王/方2 | 前20秒1050；[{'actor': 'npc_dota_hero_warlock', 'spell': 'warlock_shadow_word', 'damage': 242}, {'actor': 'npc_dota_hero_warlock', 'spell': 'dota_unknown', 'damage': 180}, {'actor': 'npc_dota_hero_dragon_knight', 'spell': 'dragon_knight_breathe_fire', 'damage': 173}, {'actor': 'npc_dota_hero_dragon_knight', 'spell': 'dota_unknown', 'damage': 136}, {'actor': 'npc_dota_hero_warlock', 'spell': 'warlock_imp_explode', 'damage': 116}, {'actor': 'npc_dota_hero_warlock', 'spell': 'warlock_fatal_bonds', 'damage': 111}, {'actor': 'npc_dota_hero_dragon_knight', 'spell': 'dragon_knight_dragon_tail', 'damage': 44}, {'actor': 'npc_dota_hero_warlock', 'spell': 'skeleton_king_vampiric_spirit', 'damage': 32}, {'actor': 'npc_dota_hero_dragon_knight', 'spell': 'dragon_knight_wyrms_wrath', 'damage': 16}]。WK9:11为667/1040，Word242+术士180+DK喷火173/普攻136等1050，退到3554,−6281仍死亡；持续伤害与撤离时机仍未关闭。 |

| TP读条钟 | 英雄／方 | 结果与复核 |
| --- | --- | --- |
| 3:06.20–3:09.20 | 骷髅王／2 | {'t': 185.66666666666666, 'x': 3538, 'y': -5911, 'hp': 0} → {'t': 190.66666666666666, 'x': 4919, 'y': -6074, 'hp': 860}；WK死亡重生后返下，实际860血落地；前快照尸体不当起点。 |
| 3:23.80–3:26.80 | 火枪／3 | {'t': 203.66666666666666, 'x': 192, 'y': 129, 'hp': 163} → {'t': 207.66666666666666, 'x': 6743, 'y': 6245, 'hp': 67}；敌火枪163血回泉，67血实际到场，途中受伤但成功。 |
| 5:13.60–5:16.60 | 龙骑／2 | {'t': 312.6666666666667, 'x': -6039, 'y': 2841, 'hp': 0} → {'t': 317.6666666666667, 'x': -6561, 'y': 1629, 'hp': 950}；DK死亡重生返上，满950落地，前快照尸体不当起点。 |
| 5:42.03–5:45.03 | 骷髅王／2 | {'t': 341.6666666666667, 'x': 5335, 'y': -5618, 'hp': 209} → {'t': 345.6666666666667, 'x': -6806, 'y': -6438, 'hp': 180}；WK209血下路回泉，180实际落地恢复。 |
| 5:54.90–5:57.90 | 小Y／2 | {'t': 354.6666666666667, 'x': 5516, 'y': -5854, 'hp': 395} → {'t': 358.6666666666667, 'x': -6831, 'y': -6452, 'hp': 196}；小Y395血回泉，196到场，途中大量掉血仍成功。 |
| 7:40.43–7:42.70 | 火枪／3 | {'t': 459.6666666666667, 'x': 139, 'y': 115, 'hp': 360} → {'t': 463.6666666666667, 'x': 166, 'y': 138, 'hp': 0}；敌火枪360血读条2.27秒后被暗杀，未落地；不算成功TP。 |
| 8:05.73–8:08.73 | 小Y／2 | {'t': 485.6666666666667, 'x': 4844, 'y': -5818, 'hp': 285} → {'t': 489.6666666666667, 'x': -6881, 'y': -6480, 'hp': 218}；小Y285血回泉，218实际到场。 |
| 8:11.63–8:14.63 | 骷髅王／2 | {'t': 490.6666666666667, 'x': -6402, 'y': -6276, 'hp': 745} → {'t': 495.6666666666667, 'x': 4704, 'y': -6306, 'hp': 980}；WK泉区745血返下，980血实际到场。 |
| 8:16.80–8:19.80 | 龙骑／2 | {'t': 496.6666666666667, 'x': -6325, 'y': 3000, 'hp': 0} → {'t': 500.6666666666667, 'x': -6455, 'y': 1723, 'hp': 1010}；DK再次死亡重生返上，1010血到场。 |
| 9:27.77–9:30.77 | 术士／3 | {'t': 567.6666666666666, 'x': 5454, 'y': -5416, 'hp': 745} → {'t': 571.6666666666666, 'x': -4681, 'y': 5600, 'hp': 813}；敌术士745血从下路转上，813实际到场，跨路任务另计。 |
| 9:51.23–9:54.23 | 骷髅王／2 | {'t': 590.6666666666666, 'x': 3270, 'y': -6290, 'hp': 0} → {'t': 595.6666666666666, 'x': 4847, 'y': -6551, 'hp': 1040}；WK末次死亡重生返下，满1040实际到场，不能将成功返线掩盖死亡成本。 |

| 关键刀提交 | 英雄 | 后2秒实际LastAttack推进 |
| --- | --- | --- |

旧native任务筛选0次提交（当前不使用该任务入口，不能推断全体攻击），0次有真实释放；释放不自动证明同实体收金。
预留21采样归并20目标：{'enemy-deny': 3, 'core-collected': 9, 'nonhero-collected': 4, 'unknown': 4}。仅选中辅助picker的观测，不冒充全部机会或安全许可。

## 补给实际到手及建筑

| 入包正增量钟 | 英雄／方 | 补给 |
| --- | --- | --- |
| 0:59.67 | 术士／3 | item_clarity +1 |
| 1:00.67 | 小Y／3 | item_clarity +1 |
| 1:41.67 | 火枪／2 | item_flask +1 |
| 1:58.67 | 火枪／3 | item_flask +1 |
| 3:55.67 | 骷髅王／2 | item_tango_single +1 |
| 4:41.67 | 龙骑／2 | item_tango_single +1 |
| 5:09.67 | 骷髅王／3 | item_tango_single +1 |
| 6:17.67 | 龙骑／2 | item_tango_single +1 |
| 7:21.67 | 小Y／3 | item_flask +1 |
| 7:46.67 | 龙骑／2 | item_tango_single +1 |
| 8:02.67 | 骷髅王／2 | item_tango +3 |
| 9:20.67 | 术士／3 | item_flask +1 |
| 9:28.67 | 小Y／2 | item_tango_single +1 |
| 9:31.67 | 骷髅王／3 | item_tango_single +1 |

实际手上正增量为到手下界，不全当信使送达或已消耗；开局库存、魔棒充能不重复算。永久装备、明确HEAL、塔伤及其它金币原账见supporting-metrics.json/gold-summary.json。英雄塔伤{'0-5/2/npc_dota_hero_warlock': 35, '5-10/2/npc_dota_hero_warlock': 21, '5-10/3/npc_dota_hero_skeleton_king': 8, '5-10/3/npc_dota_hero_warlock': 65}，建筑死亡[]。

## 对照、首断和下一轮

与规范R273 V4：队差−4057→−3464、XP−695→−390；三路经济−2386/+220/−1891→−1371/+37/−2130、正补−20/+7/−19→−14/−2/−14，普通源依旧两路亏；不能用少死7→4称整体通过。与同V5 R274邻近诊断+398相比本局明显失败；保持两种截点标签，不能删除失败或拼版本。
LANE-CORE-RESOURCE-OWNER / 原生完整资源执行不被另一套Lua尾刀/移动争用 / R274及R275ddeb005存在Lua core attack与nativeLane交替，本局普通源两路亏 / 候选receive采样回执91/135、真实未释放和已释放反例见上 / 双资源执行入口为代码事实；逐笔漏金的唯一因果仍缺部分早期目标观察 / 冻结混合核心执行，按完整职责收归原生并做旧版正常尾刀、到位交接、新危险和辅助反例 / 禁止只加rearm等待、提高追击阈值或按英雄补丁绕过。
下一局前先完成这一职责的离线复现/改写/再次静态审查及全量检查，推送冻结再测；本局失败不再同版无假设连续开。赏金0:5、下路低消耗与持续伤害撤离仍留档，不假称此次资源交接可以包治全部问题。稳定15分0。

证据：temp_build/r275-atomic-expert-v5-preflight、temp_build/review-r275-9122359346-analysis。使用现有编译录像工具、无构建。第一阶段未通过，稳定15分0。
