# 第234局 9117783259｜赛前4倍成功，28:00.40超时截断

2026-12-04（UTC+8）。实际行为 **e60ec59be2cd58f01ce1746235a19d9dc18fbce0**，7007 / SourceRevision11305768。号角前负钟读回4/true成功；预定十分钟结束未兑现，实际 **28:00.40** 才USER断开，客户端保留。5/10分钟数据独立可用，超时段不混入对线结果；不计规范十分钟、稳定15分钟或完整胜负。

## 实际设置与输入/结束证据

私人本地主机、双方困难、十Bot镜像，天辉脚本1、夜魇1627071163；真人独立观战，两队教练空。双方火枪中、WK+小Y优势路、DK+术士劣势路。实际PR及35–105秒位置各70票核：己p0WK/p1火枪/p2DK/p3术士/p4小Y；敌p5火枪/p6DK/p7WK/p8小Y/p9术士。有边框1600×900，未改桌面分辨率，未代Bot微操。

冻结`temp_build/candidates/r233-ordinary-native-setup-frozen`复用已检查e60ec59，316 Lua、918归档文件逐字节一致；八份他人WIP排除且原样保留。本局只改外部round234标记，行为与R233相同，无重复构建或无理由重跑全部回归。Bot清单SHA256 `8375f6efbe7cdeb139cfb1b5beb7152ba1e7def124ead6d911cc97350308b67e`，配置 `91f34d24e5e3186241c13398bf9c39b21bb80841c13423c1215e348d5e6f1093`；对手清单与实际build留preflight。

R233完整日志已否证“跨日志选人缺失”猜测，监控解析器未修改。本次负钟ready后点左上箭头回Dashboard，保持同一比赛运行，再F10、点击可见输入栏、输入完整exec命令、单独Return。**13:33:22**在本局日志出现完整BEGIN／host_timescale=4／sv_cheats=true／END；之后钟为**−9.9**，实际两核心e60ec59/v3也在号角前确认。该输入流程在活动比赛首次实际成功；不是用大厅CVar代填本局。归档后按0.133–628.267秒日志区间实测为2.82倍，设置4与负载下实际速度分开记录，不代表整段28分钟实测。选人完成后恢复对手临时文件，Bot联接直到USER结束后才恢复。

结束失败机制：监控进程只返回读钟结果，本身没有发断开动作。其9:29.967回读时间为**13:36:49**；之后实际断开输入为**13:43:11**，中间约6分22秒墙钟空档。13:42:59再查时最后心跳628.267已stale350秒；心跳只覆盖预设截点附近，不能把628.267写成实际终点。录像最终确认28:00.40。不能凭子进程完成就当十分钟结束已执行。

| UTC+8 | 操作与证据 |
| --- | --- |
| 13:30:29附近 | 暂置候选，完整保存预点击日志文件名/长度，再开始 |
| 13:31附近 | 正确脚本/十Bot名单已核，等待负钟 |
| 13:33:22 | Dashboard直接执行，负钟4/true完整回执 |
| 13:33:46 | 对手选人原件恢复 |
| 13:34:36／13:35:35 | 3:09.433／5:48.867，心跳新鲜 |
| 13:36:49 | 9:29.967回读；后续输入没有紧随deadline |
| 13:42:59 | 最后钟10:28.267已stale350秒 |
| 13:43:11 | 游戏X→确认，USER／SourceTV完成 |
| 13:44:58 | 录像/日志归档、原联接/外部配置恢复 |

为避免同类回读后空档，已写一次性`temp_build/control-side-cutoff.mjs`：在同一个持续运行调用里读本局日志，到600即用Sky发送已知F11并核新的USER回执，另有钟停/墙钟兜底；不恢复旧离线定时任务、不关闭客户端、不假定API成功。用假接口验证到点只发一次及已结束零输入通过。**真实客户端F11和这一连续调用仍待验**，不把假接口通过写成已解决。下一局需先核运行时绑定并对同一具体任务持续跟进。

## 五／十分钟团队和三路

取5:00.67/10:00.67，天辉减夜魇。十分钟前双方零英雄死亡、零倒塔；之后事件另列。

| 截点 | 资产我:敌（差） | 总经验差 | 正补 | 反补 | 赏金次数 |
| --- | --- | --- | --- | --- | --- |
| 5:00.67 | 7,695:7,556（+139） | +100 | 53:56 | 19:22 | 2:2 |
| 10:00.67 | 12,226:13,641（−1,415） | −113 | 115:138 | 37:59 | 2:2 |

| 截点／路 | 资产差 | 正补我:敌（差） | 反补我:敌（差） |
| --- | --- | --- | --- |
| 5／上 | +33 | 15:19（-4） | 6:8（-2） |
| 5／中 | +160 | 18:18（+0） | 7:6（+1） |
| 5／下 | -54 | 20:19（+1） | 6:8（-2） |
| 10／上 | -776 | 35:50（-15） | 11:25（-14） |
| 10／中 | +95 | 39:38（+1） | 16:17（-1） |
| 10／下 | -734 | 41:50（-9） | 10:17（-7） |

赏金是全队实际拾取守恒结果，不按路线平均分。水/强化/经验符归属本轮未可靠联结，标未确认。

| 实际英雄伤害 | 上路我:敌 | 中路我:敌 | 下路我:敌 | 跨组我:敌 |
| --- | --- | --- | --- | --- |
| 0-5 | 2,284:1,768 | 1,353:603 | 907:1,770 | 0:0 |
| 5-10 | 3,451:3,481 | 1,384:1,223 | 992:3,739 | 0:168 |
| 累计0–10 | 5,735:5,249（+486） | 2,737:1,826（+911） | 1,899:5,509（−3,610） | 0:168 |

| 普通兵源 | 已证我:敌 | 纳入全部歧义后我方差 |
| --- | --- | --- |
| 上0–5 | 724:811 | [-233,+24] |
| 下0–5 | 668:640 | [-336,+358] |
| 上5–10 | 474:1470 | [-1,251,-685] |
| 下5–10 | 701:1316 | [-980,-338] |
| 上0–10 | 1,198:2,281 | [−1,484,−661]，确定落后 |
| 下0–10 | 1,369:1,956 | [−1,316,+20]，累计未确定领先 |

后五分钟两路普通兵源均确定落后，上至少685、下至少338；累计下路保留不确定区间，不能写成确定亏587，也不算已领先。R232同7007但1倍阶段不同，只作历史参照：本次下路补刀−9比其−28接近，上路−15比其−2更差；无同速可比较好基线，不能由此归因某一个修复或宣布稳定改善。

核心DK11→19、WK11→20；辅助术士4→16、小Y9→21。后五分钟活体离本路可见活兵>1600约一秒样本：DK96、WK161、术士90、小Y67；泉区DK14、WK39，对手核心0。样本不是全部无效离线秒数，支援/危险/资源用途需逐段判。恢复与补给到手的完整逐实例联结尚未完成，不填0。

账本截点已导出到`income-ledger-cutoffs.json`，普通兵源以路径联结为准，不用CreepKillGold字段替代。十分钟前击杀/建筑收益没有掩盖兵源结果。

## 全部23段停位／小移候选

完整actions重联：号角后33,943条，未知元数据0；仅过滤显式幻象。23段全列，涵盖5/10窗与意外超时段。活兵/敌距离是筛查，不是安全证书；有效持续伤害和恢复反例保留。

| 游戏钟／英雄 | 活兵最近／总位移 | 全目标实际输出／来伤 | 首断点或正常反例 |
| --- | --- | --- | --- |
| 1:06.67–1:20.67 术士（strict） | 452／0 | 69／0 | 链接及69实际伤害，保留有效持续伤害反例。 |
| 2:50.67–3:04.67 龙骑（strict） | 673／0 | 0／0 | 关键首断点：mode11守上塔、0.913、IDLE；native plan直接退出，所有资源资格not-evaluated。静态存在两名敌人选后点并提前返回的分支，其本窗实际触发尚待证明。 |
| 2:51.67–3:07.67 术士（strict） | 562／0 | 58／0 | 与核心同时在塔后，仍有58已释放伤害；不能把58抹成零。守塔和辅助接兵的交接须同窗核。 |
| 5:37.67–5:53.67 骷髅王（strict） | 9538／0 | 0／237 | 泉区恢复段，237来伤不等于没有治疗；先核回泉前换血和到手补给。 |
| 9:21.67–9:31.67 骷髅王（strict） | 8702／0 | 0／0 | 泉区恢复等待，不能将正常恢复标挂机；39泉区样本包含本段。 |
| 9:24.67–9:41.67 小 Y（strict） | 52／0 | 0／0 | 实际Lane .902末分支；近战兵在raw却被塔表排除，普通尾刀未评。9:34.53一只由己方远程兵收走；距离仍不证明每刀能补或可抢核心刀。见[过滤缺口复核](BOT_OFFLINE_TOWER_LOCAL_RESOURCE_R234.md)。 |
| 9:36.67–9:46.67 术士（strict） | 133／0 | 759／187 | 有759持续伤害、187来伤，不能以未移动判无贡献；敌压塔时的后继清线仍须核。 |
| 24:06.67–24:17.67 骷髅王（strict） | 2930／0 | 0／0 | 超时段满血、兵远2930、零动作产出；缺全部候选链，不把此段直接归咎接兵。 |
| 24:38.67–24:48.67 术士（strict） | 4575／0 | 0／0 | 泉区恢复反例，后续返线用途未在这段日志闭合。 |
| 26:40.67–26:59.67 骷髅王（strict） | 5477／0 | 0／0 | 含TP使用，需区分读条、等待和落地；不将19秒全算挂机。 |
| 4:48.67–4:55.67 术士（short） | 171／0 | 0／0 | 近兵171的短停、零输出；在真实尾刀/核心归属和守塔选择上继续查。 |
| 22:09.67–22:14.67 火枪（short） | 5832／0 | 53／0 | 中路有53伤害，保留正常反例。 |
| 27:32.67–27:37.67 术士（short） | 461／0 | 0／0 | 超时段短停，缺候选链；不擅造安全目标。 |
| 0:14.67–0:24.67 小 Y（drift） | 2887／144 | 0／0 | 初始兵远2887、144位移，正常开波前接线反例。 |
| 0:49.67–0:59.67 小 Y（drift） | 127／415 | 272／90 | 电击272伤害、90来伤，属于有作用的小移。 |
| 1:08.67–1:22.67 小 Y（drift） | 238／437 | 278／0 | 电击278伤害，属于有作用的小移。 |
| 1:49.67–1:59.67 火枪（drift） | 1040／405 | 0／0 | 中路小移、兵1040，非原地；是否有窗口缺实时选择证据。 |
| 2:34.67–2:44.67 骷髅王（drift） | 146／1144 | 0／0 | 近兵146却1144总位移且零伤害；与stage释放/原生再定位联查，不用移动距离当有效收兵。 |
| 5:08.67–5:21.67 术士（drift） | 44／433 | 0／191 | 活兵44、433位移、191来伤，当前风险变化必须保留；查首个否决，不强行点兵。 |
| 6:47.67–6:58.67 术士（drift） | 494／394 | 0／0 | 辅助394小移、零输出；部分接近/站位都可能，尚未形成唯一代码原因。 |
| 9:49.67–10:05.67 小 Y（drift） | 950／188 | 0／169 | 塔后小移、169来伤，跨10分钟边界，超时部分独立保留。 |
| 11:51.67–12:04.67 小 Y（drift） | 204／46 | 0／0 | 11分段使用隐刀零件暗影护符，46位移和零伤害；是否必要等隐身/有合格替代仍待核。 |
| 25:37.67–25:48.67 术士（drift） | 137／34 | 1801／1188 | 暗言/剧变，1801伤害及1188来伤，保留有效持续施法反例。 |

## 普通接兵实际执行和仍有的断点

十分钟前资源定位88条，用途{'ordinary-setup': 82, 'last-hit': 4, 'screen': 2}；释放原因{'resource-contact': 61, 'native-work-ready': 1, 'superseded': 4, 'arrived': 10, 'resource-route-unavailable:recent-enemy': 1, 'resource-route-unavailable:no-resource-progress': 4, 'resource-route-unavailable:paired-control-budget': 1, 'resource-route-unavailable:damage-budget': 1, 'resource-gone': 1, 'mode-ended': 2, 'resource-unavailable': 1, 'resource-route-unavailable:ongoing-damage-unknown': 1}。多条同波订单不算独立收益/问题。全部列表如下，后四秒伤害只作时序关联，未与同一实体/收金闭合就不记兑现。

| 开始／英雄 | 用途／步长 | 结束／原因／剩距 | 后4秒兵伤 |
| --- | --- | --- | --- |
| 0:30.20 DK | ordinary-setup／216 | 0:30.77／resource-contact／40 | 0 |
| 0:32.43 DK | ordinary-setup／78 | 0:32.60／resource-contact／47 | 270 |
| 0:34.13 DK | ordinary-setup／116 | 0:34.33／resource-contact／54 | 270 |
| 0:36.50 DK | ordinary-setup／129 | 0:36.70／resource-contact／88 | 44 |
| 0:36.60 WK | ordinary-setup／186 | 0:36.73／native-work-ready／145 | 0 |
| 0:38.37 WK | ordinary-setup／228 | 0:38.57／superseded／209 | 0 |
| 0:39.17 DK | ordinary-setup／157 | 0:39.33／resource-contact／126 | 0 |
| 0:40.43 WK | ordinary-setup／205 | 0:41.13／arrived／0 | 0 |
| 0:41.53 DK | ordinary-setup／149 | 0:41.67／resource-contact／128 | 32 |
| 0:42.93 WK | ordinary-setup／411 | 0:44.13／resource-contact／60 | 0 |
| 0:46.47 WK | ordinary-setup／401 | 0:47.50／resource-contact／101 | 0 |
| 0:51.80 WK | ordinary-setup／325 | 0:52.57／resource-contact／87 | 0 |
| 1:00.20 DK | ordinary-setup／323 | 1:00.97／resource-contact／85 | 0 |
| 1:02.60 DK | ordinary-setup／261 | 1:02.77／superseded／250 | 41 |
| 1:04.13 DK | ordinary-setup／250 | 1:04.63／resource-contact／95 | 41 |
| 1:07.10 WK | ordinary-setup／268 | 1:07.60／resource-contact／113 | 0 |
| 1:07.73 DK | ordinary-setup／337 | 1:08.70／resource-contact／47 | 0 |
| 1:10.40 DK | ordinary-setup／279 | 1:11.03／resource-contact／113 | 0 |
| 1:12.53 DK | ordinary-setup／268 | 1:13.23／resource-contact／82 | 0 |
| 1:14.77 DK | ordinary-setup／309 | 1:15.57／resource-contact／92 | 51 |
| 1:17.10 WK | ordinary-setup／118 | 1:17.23／resource-contact／97 | 54 |
| 1:18.00 DK | ordinary-setup／293 | 1:18.70／resource-contact／97 | 182 |
| 1:19.00 WK | last-hit／81 | 1:19.30／arrived／9 | 54 |
| 1:20.07 DK | last-hit／294 | 1:20.23／resource-route-unavailable:recent-enemy／263 | 182 |
| 1:20.93 WK | ordinary-setup／69 | 1:21.20／arrived／0 | 42 |
| 1:32.80 WK | ordinary-setup／262 | 1:33.60／resource-contact／35 | 4 |
| 1:37.83 WK | ordinary-setup／133 | 1:38.13／resource-contact／84 | 0 |
| 1:40.27 WK | ordinary-setup／263 | 1:40.67／resource-contact／160 | 0 |
| 1:47.17 WK | ordinary-setup／329 | 1:47.33／resource-contact／279 | 0 |
| 1:49.60 WK | ordinary-setup／472 | 1:50.53／resource-contact／204 | 0 |
| 1:52.50 WK | ordinary-setup／391 | 1:52.97／resource-contact／247 | 0 |
| 1:56.27 WK | ordinary-setup／441 | 1:56.90／resource-contact／255 | 63 |
| 1:59.70 WK | ordinary-setup／343 | 2:00.30／resource-contact／157 | 40 |
| 2:09.83 WK | ordinary-setup／441 | 2:11.40／arrived／0 | 0 |
| 2:18.43 WK | ordinary-setup／270 | 2:18.93／resource-contact／115 | 0 |
| 2:25.20 WK | ordinary-setup／423 | 2:25.33／resource-route-unavailable:no-resource-progress／403 | 0 |
| 2:27.50 WK | ordinary-setup／467 | 2:29.07／arrived／0 | 0 |
| 2:31.33 WK | ordinary-setup／239 | 2:31.67／resource-route-unavailable:paired-control-budget／159 | 0 |
| 2:35.50 WK | ordinary-setup／187 | 2:35.83／resource-contact／84 | 0 |
| 2:37.60 WK | ordinary-setup／325 | 2:38.20／resource-contact／139 | 0 |
| 2:41.27 WK | ordinary-setup／302 | 2:41.40／superseded／291 | 0 |
| 2:43.07 WK | ordinary-setup／313 | 2:43.87／resource-contact／96 | 0 |
| 2:49.97 WK | screen／385 | 2:50.77／resource-contact／151 | 0 |
| 2:53.30 WK | ordinary-setup／120 | 2:53.60／resource-contact／48 | 0 |
| 2:55.47 WK | last-hit／239 | 2:56.30／arrived／1 | 51 |
| 3:00.50 WK | ordinary-setup／258 | 3:01.03／resource-contact／92 | 0 |
| 3:03.17 WK | ordinary-setup／242 | 3:03.67／resource-route-unavailable:damage-budget／97 | 0 |
| 3:17.60 DK | ordinary-setup／437 | 3:18.27／resource-contact／231 | 0 |
| 3:21.23 DK | ordinary-setup／527 | 3:23.17／resource-gone／80 | 0 |
| 3:25.33 WK | ordinary-setup／100 | 3:25.67／arrived／0 | 0 |
| 3:36.20 DK | ordinary-setup／302 | 3:37.10／resource-contact／33 | 0 |
| 3:42.40 DK | ordinary-setup／526 | 3:43.17／resource-contact／292 | 0 |
| 3:45.07 DK | ordinary-setup／401 | 3:45.47／resource-contact／277 | 0 |
| 3:47.93 DK | ordinary-setup／405 | 3:48.30／resource-contact／294 | 0 |
| 3:53.37 DK | ordinary-setup／450 | 3:54.03／resource-contact／244 | 0 |
| 4:02.27 DK | ordinary-setup／251 | 4:02.73／resource-contact／137 | 35 |
| 4:10.67 DK | ordinary-setup／124 | 4:10.97／resource-contact／31 | 15 |
| 4:12.57 DK | ordinary-setup／169 | 4:12.93／resource-contact／87 | 15 |
| 4:29.03 WK | ordinary-setup／371 | 4:29.73／mode-ended／247 | 0 |
| 4:35.17 WK | ordinary-setup／373 | 4:36.20／resource-contact／63 | 0 |
| 4:41.87 WK | last-hit／224 | 4:42.17／resource-unavailable／162 | 0 |
| 4:44.43 WK | ordinary-setup／527 | 4:46.00／mode-ended／56 | 0 |
| 4:52.57 DK | screen／157 | 4:52.93／resource-contact／47 | 47 |
| 4:56.23 WK | ordinary-setup／474 | 4:57.60／arrived／0 | 0 |
| 4:59.23 WK | ordinary-setup／450 | 5:00.67／arrived／0 | 0 |
| 5:15.63 DK | ordinary-setup／168 | 5:15.97／resource-contact／65 | 0 |
| 5:17.60 DK | ordinary-setup／281 | 5:18.40／resource-contact／64 | 0 |
| 5:19.87 DK | ordinary-setup／323 | 5:20.80／resource-contact／55 | 64 |
| 5:24.40 WK | ordinary-setup／302 | 5:24.87／resource-route-unavailable:no-resource-progress／136 | 0 |
| 5:24.47 DK | ordinary-setup／114 | 5:24.60／resource-contact／73 | 0 |
| 5:26.97 WK | ordinary-setup／333 | 5:27.17／resource-route-unavailable:no-resource-progress／262 | 0 |
| 5:36.83 DK | ordinary-setup／127 | 5:37.03／superseded／127 | 56 |
| 5:42.10 DK | ordinary-setup／210 | 5:42.70／arrived／24 | 0 |
| 5:44.23 DK | ordinary-setup／196 | 5:44.60／resource-contact／114 | 0 |
| 5:46.07 DK | ordinary-setup／228 | 5:46.47／resource-contact／104 | 47 |
| 6:41.83 WK | ordinary-setup／603 | 6:43.57／resource-contact／54 | 51 |
| 6:49.63 WK | ordinary-setup／361 | 6:50.53／resource-contact／53 | 71 |
| 6:50.60 DK | ordinary-setup／216 | 6:50.97／resource-contact／90 | 0 |
| 7:48.23 DK | ordinary-setup／384 | 7:48.57／resource-route-unavailable:no-resource-progress／289 | 0 |
| 8:07.23 WK | ordinary-setup／366 | 8:07.93／resource-contact／117 | 64 |
| 8:07.93 DK | ordinary-setup／433 | 8:09.13／resource-contact／31 | 35 |
| 8:19.83 DK | ordinary-setup／365 | 8:19.97／resource-contact／341 | 0 |
| 8:22.03 DK | ordinary-setup／322 | 8:22.40／resource-contact／192 | 0 |
| 8:25.10 DK | ordinary-setup／445 | 8:26.00／resource-contact／162 | 0 |
| 8:35.17 WK | ordinary-setup／537 | 8:35.60／resource-route-unavailable:ongoing-damage-unknown／407 | 0 |
| 8:38.97 DK | ordinary-setup／201 | 8:39.30／resource-contact／94 | 0 |
| 8:40.80 DK | ordinary-setup／200 | 8:41.13／resource-contact／117 | 0 |
| 8:43.97 DK | ordinary-setup／111 | 8:44.13／resource-contact／76 | 0 |

新setup可以发令/位移，但多次接触后重新定位，没有证明能稳定兑现尾刀。更早的明确边界在**守塔模式**：2:50–3:04 DK持续mode11/0.913/IDLE，native_side_lane_handoff.plan只允许Lane/Roam/None等既有模式，直接返回，setup=not-evaluated。aba_defend普通分支在两名敌人且不判强于对方时，先选后方站点并返回；清兵选择排在其后且原条件要求hub附近没有敌人。当前真实模式与原生入口直接退出已证。旧日志没有打印守塔后方分支的专门回执，尚不能唯一认定该分支就是这一段的触发原因；后方分支只列静态候选。2:49仍有四条守塔Move API回执，2:50后IDLE，后续先核Defend自身的动作与交接。

当时下一最小职责是守塔普通站位与合格接兵工作的交接：保留已分配防守/TP、真实安全撤离、施法/攻击和高地职责，先核同一生产调用里有无可安全兑现的清兵工作，再确定唯一执行/交回。按止补丁规范收拢该边界，不提高Roam竞价，不删除潜在威胁保护。aba_defend为生成Lua，需同步TypeScript源；后续b3ddd26已离线实施并同步，详见文末暂停期间后续，实战未验。

## 超时段18个英雄DEATH：14计分、4未增死亡

对每条DEATH读取同一PR槽位前后死亡计数（约±0.6秒）；敌WK16:36.73、21:47.17、26:51.03及己WK27:12.00未增加死亡，不能算四次真实阵亡。14次计分为己10/敌4，终止时比分4:10，未结算。逐条20秒来伤和位置/动作全存decision-audit；下表不把来伤总额当作当时技能伤害预测，也不从死亡倒推必定撤退晚。

| 游戏钟 | 英雄／计分 | 前20秒来伤及主要来源 | 位置与动作审查范围 |
| --- | --- | --- | --- |
| 14:25.70 | 己sniper／是 | 1422；badguys_tower1_mid/dota_unknown:529；hero_skeleton_king/dota_unknown:307；hero_shadow_shaman/shadow_shaman_ether_shock:171 | HP1200→0，[-492, -289]→[1517, 164]；死亡计数0→1 |
| 15:11.50 | 己warlock／是 | 1044；shadow_shaman_ward_1/dota_unknown:600；hero_shadow_shaman/dota_unknown:229；hero_skeleton_king/dota_unknown:118 | HP854→0，[-6212, 5021]→[-6104, 4527]；死亡计数0→1 |
| 16:36.73 | 敌skeleton_king／否 | 1439；hero_sniper/sniper_assassinate:400；hero_shadow_shaman/shadow_shaman_ether_shock:229；hero_dragon_knight/dragon_knight_breathe_fire:229 | HP1191→0，[-2028, 2002]→[-35, 28]；死亡计数0→0 |
| 16:39.57 | 己shadow_shaman／是 | 985；hero_warlock/warlock_fatal_bonds:286；hero_shadow_shaman/shadow_shaman_ether_shock:200；warlock_golem/dota_unknown:97 | HP970→0，[-985, 208]→[-410, -431]；死亡计数0→1 |
| 16:40.77 | 己sniper／是 | 1395；hero_warlock/warlock_fatal_bonds:323；hero_skeleton_king/skeleton_king_hellfire_blast:265；hero_shadow_shaman/shadow_shaman_ether_shock:219 | HP978→0，[-1223, -647]→[-342, -498]；死亡计数1→2 |
| 17:53.17 | 己dragon_knight／是 | 1584；hero_dragon_knight/dota_unknown:327；hero_skeleton_king/skeleton_king_hellfire_blast:211；hero_warlock/warlock_shadow_word:176 | HP1470→0，[-6198, 697]→[-5983, 4504]；死亡计数0→1 |
| 17:57.57 | 敌sniper／是 | 1225；hero_shadow_shaman/dota_unknown:704；hero_sniper/sniper_assassinate:306；hero_shadow_shaman/shadow_shaman_ether_shock:215 | HP1108→0，[578, -4686]→[775, -3771]；死亡计数0→1 |
| 21:47.17 | 敌skeleton_king／否 | 2287；hero_sniper/dota_unknown:899；hero_sniper/sniper_shrapnel:471；hero_warlock/warlock_fatal_bonds:311 | HP1490→0，[-163, -212]→[-2369, -1908]；死亡计数0→0 |
| 22:41.83 | 敌warlock／是 | 1205；hero_sniper/dota_unknown:698；hero_sniper/sniper_shrapnel:312；hero_warlock/dota_unknown:99 | HP1120→0，[348, -2707]→[79, -302]；死亡计数0→1 |
| 23:08.00 | 己sniper／是 | 1532；hero_shadow_shaman/shadow_shaman_shackles:288；hero_shadow_shaman/shadow_shaman_ether_shock:220；hero_dragon_knight/dragon_knight_breathe_fire:220 | HP1070→0，[-309, -407]→[-469, -505]；死亡计数2→3 |
| 24:02.27 | 己warlock／是 | 1273；hero_sniper/sniper_assassinate:353；hero_skeleton_king/dota_unknown:265；hero_skeleton_king/skeleton_king_hellfire_blast:233 | HP1170→0，[-6341, -555]→[-6286, -1756]；死亡计数1→2 |
| 25:49.17 | 己warlock／是 | 1315；hero_dragon_knight/dota_unknown:481；hero_skeleton_king/dota_unknown:321；hero_dragon_knight/dragon_knight_wyrms_wrath:188 | HP1170→0，[-6410, -218]→[-6261, 1732]；死亡计数2→3 |
| 25:53.87 | 己sniper／是 | 1661；hero_sniper/dota_unknown:467；shadow_shaman_ward_1/dota_unknown:452；hero_sniper/sniper_assassinate:265 | HP1400→0，[-734, -559]→[-109, -506]；死亡计数3→4 |
| 26:38.80 | 己dragon_knight／是 | 2128；wraith_king_skeleton_warrior/skeleton_king_bone_guard:451；hero_skeleton_king/dota_unknown:301；hero_skeleton_king/skeleton_king_hellfire_blast:266 | HP1980→0，[-6496, -1374]→[-6332, -802]；死亡计数1→2 |
| 26:51.03 | 敌skeleton_king／否 | 2799；goodguys_tower2_top/dota_unknown:1228；hero_sniper/dota_unknown:772；hero_dragon_knight/dragon_knight_breathe_fire:226 | HP1543→0，[-6341, -325]→[-6178, -364]；死亡计数0→0 |
| 27:01.93 | 敌skeleton_king／是 | 3386；hero_sniper/dota_unknown:1423；goodguys_tower2_top/dota_unknown:434；hero_sniper/sniper_shrapnel:421 | HP751→0，[-6456, 376]→[-5348, 678]；死亡计数0→1 |
| 27:07.03 | 敌warlock／是 | 1583；hero_sniper/sniper_shrapnel:624；hero_sniper/sniper_assassinate:413；warlock_golem/warlock_golem_flaming_fists:200 | HP1082→0，[-6345, 129]→[-5984, 317]；死亡计数1→2 |
| 27:12.00 | 己skeleton_king／否 | 2252；hero_skeleton_king/item_armlet:373；hero_dragon_knight/dota_unknown:340；warlock_golem/warlock_golem_flaming_fists:240 | HP1380→0，[-7050, -6560]→[-6684, -2484]；死亡计数0→0 |

己火枪14:25/23:08/25:53和己辅助16:39/16:40集中死亡需查可见多人、蛇棒/小鬼与脱离；己DK17:53从自塔后向北约3800码后死亡、26:38受多源控制，和普通接兵不是同一已证因果。术士15:11/24:02/25:49均有明确受伤序列，25:37段也有1801有效输出；保留代价与产出。每条计分/非计分事件已核，不宣称这些中期职责已经修复，仍按阶段门槛推进。

建筑：16:44.50/16:52.20己方攻城兵拆敌上/下一塔；17:25.77、18:45.60、20:08.37、23:44.67、27:57.93敌拆我方中一/上一/下一/中二/上二，共5塔。25:43.63敌火枪反补自家中一，不算我方主动推塔。兵营无摧毁记录。

## 故障判定与归档

`NATIVE-SIDE-HANDOFF / 普通setup唯一接任 / R234 e60ec59 / 多次stage→位移/接触，源收益未过 / 原生接回后重复定位及Defend跨模式入口断点 / R233短片同职责 / 实际触发，未验收 / 下轮先核守塔交接生产反例，回退点fc14d83`。

`SIDE-DEFENSE-WORK / 普通守塔必须有可执行工作或合格后继 / R234 2:50 DK / mode选择→后方点/IDLE，原生资源资格未评 / 首断点在守塔与接兵职责边界 / 同类窗口连回既有防守交接契约，不按英雄再造bug数量 / 冻结竞价/阈值补丁，审查最小交接 / 下一项为真实生产守塔bid/Think与原生planner的配对反证`。

`LANE-TOWER-WORK / 塔区工作集不能屏蔽身边普通尾刀 / R234 小Y9:24–9:41 e60ec59 / Lane mode1、raw有兵→filtered排除→末分支IDLE；9:34.53一只漏给己兵 / 首断点在候选集合，非DefendBot / 连回R200–R204同职责，不按两只近战兵新增两个根因 / 原地普通尾刀交接8406857离线修复，实战待验 / 资格和原生核心收益另验，回退关闭现有边路接兵开关或撤回该提交`。

`NATIVE-SIDE-HANDOFF / 远端意图失去视野时仍评估真正可见的归线段 / R234 WK7:36.73 e60ec59 / 原4686码归线→held端点不可见→全部远候选失败→取消；之后Farm实际收一只27金小野，不能标整段挂机 / 首断点在实际段生成，不是Farm先抢有效归线 / 连回R231长段职责 / 798b831在同规划器内收归可见近段，离线旧红新绿，实战待验 / 反证可见危险和缺失视野不放权，回退整个提交`。详见[返线与野怪收益复核](BOT_OFFLINE_RETURN_VISIBILITY_R234.md)。

继续核对[27条原生抬手和共享接触保护](BOT_OFFLINE_NATIVE_SWINGS_R234.md)：19条采样关联14个唯一死亡，其中9次由本人收取（7正补、2反补），另3次本方队友收取，2次由敌方收取（一次敌正补、一次敌反补），不能把它们都算团队漏刀。WK1:15在188.3中心距、98HP起手后确有本体尾刀，不能泛称原生无法在这段距离补刀。静态生产反证另发现`IsFinishingLaningAttack`/接兵资格仍只按面板保护前摇，已按既有接触契约修至02e96ba；该独立遗漏不能冒充原生核心2:19迟起手原因，实战仍暂停。

后续[原录像局部补导](BOT_OFFLINE_NATIVE_HANDOFF_GAP_R234.md)把2:18.93–2:19.53的空档拆开：WK在178.7中心距交回原生，随后先退到229.4，再回头；DK最早2:19.40、WK2:19.53观测为攻击活动，2:19.80敌反补。期间未见新包装Lua动作，WK上次释放不变；原生为什么先退及当时新鲜工作/风险判断仍未闭合，不直接归成该硬补。另修复最终资格仍用面板范围拒绝原地可命中目标的同源遗漏，行为622c1de通过真实旧红/新绿及完整离线检查，尚未实战；本局身份和结果不变。

录像`temp_build/abort-r234-9117783259.dem`，47,262,499字节，SHA256 `5097622a4e6591c6ad87cc2a55522b33380abaeafe9e793dd8af50b0184375bd`；日志`temp_build/console.9117783259.r234.log`，SHA256 `abfd8bfeffb5d785c36c227da18ab7fed426032953e31aeb43bd6326423682ac`。完整分析`temp_build/review-r234-9117783259-analysis`；预备目录`temp_build/r234-e60ec59-preflight`保存双manifest/配置、速度和版本实际回执、cutoffs、分路、消耗、源钱、恢复样本、全部候选和死亡计数括号。

确认USER/SourceTV后恢复Bot联接到工作区，移除本轮哈希相符的外部配置、恢复原对手选人，bots_example和客户端保留。以后新局继续排除八份WIP。报告/索引/专项表先完成推送，再考虑下一局；本次超时不增加阶段有效局数。

## 用户暂停真实对局

用户在本局已结束/归档后要求暂停客户端真实对局。当前不再启动下一局，不进行实战/F11试验，客户端保留。后续只做守塔与接兵职责的离线审查、修复和回归；真实时机与收益验收保留待恢复实战。

## 暂停期间的离线后续

`b3ddd264d64bf1dc69b004e2dfdc26501f98623e`完成原生边路核心的普通Defend↔资源工作交接并推送；本局实际行为SHA仍为e60ec59。生产旧基线先红，修改后的真实范围/planner/DefendThink/Roam消费者及相反边界通过，精确隔离121组Lua、442语法、两组JS及diff通过，无构建；八份其他WIP未进入候选。详见[职责契约与离线证据](BOT_REWRITE_NATIVE_SIDE_DEFENSE_HANDOFF.md)。

这项只接管合格原生边路核心的本路普通一塔交接，未把小Y9:24或中期阵亡归为已修。龙骑这段已确认的历史首断点仍是Defend模式下原生资源未被评估，具体旧后退分支与原生接回后收益继续待验。后续核对小Y9:24实际为Lane，见下述独立复核；不再混入Defend归因。未开新局，未增加本局机会、阶段或胜负样本。

继续复核[接触后实际工作与后撤用途](BOT_OFFLINE_RESOURCE_HANDOFF_R234.md)：61次接触释放中，WK24/DK37，后4秒无兵伤分别17/21；82条ordinary-setup里11条实际点远离当时资源，是必要性未定的后撤，不算11个根因。已定位消费者混淆pressure-rear与资源进展，`e1ea986`在原执行器内区分并阻止已到后点重派；生产资格/消费者先旧红后新绿，隔离完整检查通过。仍未实战，不变更本局e60ec59身份、经济结果或有效局数。

响应用户晚接兵/被反补观察，[下路16次已确认兵源反补逐兵复核](BOT_OFFLINE_BOTTOM_DENIES_R234.md)保留2:19核心/辅助188/296、3:09的77/395近兵失败，以及9次核心距兵>1200的不同首断点。`7be1697`离线修复旧handoff rearm同时挡迫近合格尾刀短步的问题，真实picker和唯一执行器旧红新绿、完整隔离回归通过，未改变最终原生出刀或风险门。旧日志合并压力/撤退/冷却，未将每刀唯一归因于此；辅助后继和核心离线任务继续待查。客户端实战保持暂停。

进一步核验本局对手76文件全部匹配：对手Lane没有Think，但TeamRoam另有CarryFindTarget／SupportFindTarget和Lua最终攻击；我方e60ec59排除边路普通兵，不能再以通用Lane同形断言双方完整补刀链相同。由[最小关键刀职责](BOT_OFFLINE_NATIVE_CRITICAL_SHOT_R234.md)限定修订原生交接：正常原生动作保留，仅新鲜安全、实际闲置且可见对手能争刀时，由原Roam通过IssueLaningAttack提交一次并保护至释放。a9220b9已推送，旧红新绿、202专项和隔离123入口／444语法／2JS通过；929文件精确冻结，八份WIP保留。原生回退依据和2:19对手实际回调仍未证，新行为未实战，不改变本局版本、结果或有效局数。

[核心离线行程与符文职责补证](BOT_OFFLINE_RUNE_SHOT_HANDOFF_R234.md)确认DK7:17.17经验符给己DK／WK各200XP；其6:58.73攻城兵由己兵收走早于Rune，不能倒因。另以生产反例定位Rune候选／缓存／Think可抢未释放尾刀，以及错过刷新分钟后漏认当前经验符周期，两项已在d6f33c5离线修复推送；221专项、隔离123入口／444语法／2JS通过，931归档文件精确冻结，无构建，八份WIP保留。仍未实战；回泉前换血、健康核心转野、辅助停位和中期死亡未据此标为已修，本局身份与统计不变。

[七项逐项循环第1项](BOT_OFFLINE_SEVEN_ISSUE_LOOP_R234.md)补齐自有资源移动正常完成时的关键刀交接，行为9971523已推送冻结；原版先清移动再交回的缺口和原型压力反例均先红后绿，301专项及隔离全套通过。只收归同一有效订单，不接管任意原生Move；实际C++回退原因仍未知，也未证明本局2:18.93完整风险必合格。本局实际行为仍e60ec59，未增加比赛或收益样本；第2–7项按顺序继续。

同一逐项循环已完成第2–3项离线复审：03cdd64统一已接收关键刀的通用保护；7240bc4把普通Defend与辅助主Lane资源方案的候选、投票和消费边界收归一致。核心／辅助执行器保持原职责，安全、恢复、拉野及指派反例保留。最终59新专项及隔离124入口／446语法／2JS通过、936文件精确冻结；本局原生迟起手和全部辅助消耗选择未据此标为已解释或有实效。第4–7项继续，实际版本、数据和有效样本数不变。

逐项循环现已完成第4–7项：e595e1e补实际前进／单敌致死评估，924fea0补恢复后空闲Farm到原返线交接，ad216af统一守塔TP的拥挤读条和最终新鲜时间下界，0ebaf4a补接触中的原生Attack到已有散开执行器交接及真实移动身份。每项分别旧红新绿、隔离全套与再次静态复审；最新936文件精确冻结、124 Lua入口／446语法／2JS通过，无构建、八份WIP保留。全部仍未实战，不改本局e60ec59身份、结果或稳定样本。中期补证确认16:34两人原生Attack且相距约131码；14:25前Farm冲塔和17:53前DefendMid北走的完整首个发令依据仍缺，未把所有死亡都归为同一个已修缺口。用户允许七项完成后恢复Steam、有边框四分之一窗口、4倍速诊断；新局需独立建档。
