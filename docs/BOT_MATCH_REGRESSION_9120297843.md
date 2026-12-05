# 第254局 9120297843｜核心预留23采样，正常让刀占多数，边路仍亏

赛后离线追加：已用真实生产预测函数复现“无Lua订单字段的可见小兵，已释放40伤害弹道又被残留动画算40前摇，合计80”。`5fbee9f`统一原释放证明，20专项及干净141入口／463语法／2JS通过并推送，尚未实战。该测试输入不是本局车的完整历史重放；原8:02采样没有逐个弹道来源，不将修复回填成该车已确证根因。详见[修复契约](BOT_REWRITE_NATIVE_SIDE_CRITICAL_SHOT.md)。

2026-12-05，实际脚本`5ee13d520e173a32308d60fe33d728441778a5f3`，只读观测，实际策略仍`3820b23b5bb119b0e07b99856b08bac00f277046`；7010／SourceRevision11310915。10分队差−2968／XP−313，三路经济−1181／+665／−2452，正补−27／−1／−33；上下普通源至少亏101／793。1:1非结算，无塔／兵营死亡，短局不计胜率，稳定15分0。

## 配置、加载与归档

同R253的7010组、私人本地主机／全英雄选择、双困难十Bot、天辉本地1对夜魇1627071163、火枪中路、WK小Y优势路、DK术士劣势路。FretBots／Buff关，无微操；真人未分配、两队教练席为空，有边框四分之一窗口，沿用Steam启动客户端。实际己0DK／1火枪／2WK／3术士／4小Y，敌5火枪／6DK／7WK／8小Y／9术士，35–105秒各70活体票，不能沿用上局槽位。

房间保存触发工坊队列；13:25:56暂停，13:26:11明确None，13:26:39才最终安装并核317／76文件。选人镜像正确。主回归29项、干净140 Lua入口／462语法／2JS通过，982跟踪文件逐字节冻结，八份他人WIP不改／不加载，无构建。第一次冻结仅测试LF／CRLF不符，已按Git导出字节重验才使用。文档cfad97a不当实际脚本版本。

−49.77完成新BEGIN／4／true／END、两个完整实际SHA／v4及F11绑定回读；600.533触发F11，13:32:45 USER／SourceTV同秒确认，实际末tick10:01.67。控制器214.389墙钟秒，输入／刷新错误null，4为指令值。Script Runtime Error=0。

录像`temp_build/abort-r254-9120297843.dem`，16,250,497字节，SHA256 `10a705ec451c01083ba585c0769c3f0a1492f4d65874f5757196287658d9793a`；日志`temp_build/console.9120297843.r254.log`，SHA256 `4eab8f7843c84a6c6a0e5ed969c5c240aff5695c752b4edd38c2ddb4e5aadb42`。用已有Clarity导出、XP用未改state副本；临时Bot联接、配置和对手选人已还原，客户端保留。

| 清单 | SHA256 |
| --- | --- |
| manifest | `d839a038ddd6eb8dd0ecea21a7f5374ff75b260abf1d77e8fe5c6186acb1b87d` |
| config | `adbe3b93484ebd88bec37c4c2e3174d50d720513d0f6749054057999ce102a29` |
| opponentOriginalManifest | `8bf23d21d6beee6ea57b00b555b368f77d507b35b945d1ed754a478ad574a34a` |
| opponentActiveManifest | `df3dba0eacb3ca82c419cb67aea6cb9030180a8324a7ae4254dc9a913e146426` |

## 五／十分钟与普通兵源

| 截点 | 资产己:敌（差） | 经验己:敌（差） | 正补 | 反补 | 赏金 |
| --- | --- | --- | --- | --- | --- |
| 5:00.60 | 7464:9019（-1555） | 6458:7001（-543） | 45:81 | 10:33 | 2:3 |
| 10:00.60 | 12148:15116（-2968） | 14512:14825（-313） | 102:163 | 21:75 | 2:4 |

| 分钟／路 | 经济差 | 正补己:敌（差） | 反补己:敌（差） | 对敌消耗己:敌（差） |
| --- | --- | --- | --- | --- |
| 5/上 | -217 | 17:29（-12） | 4:11（-7） | 2068:1423（+645） |
| 5/中 | -345 | 15:25（-10） | 4:10（-6） | 1363:620（+743） |
| 5/下 | -993 | 13:27（-14） | 2:12（-10） | 542:3230（-2688） |
| 10/上 | -1181 | 37:64（-27） | 5:26（-21） | 6155:4270（+1885） |
| 10/中 | 665 | 40:41（-1） | 13:22（-9） | 3864:1573（+2291） |
| 10/下 | -2452 | 25:58（-33） | 3:27（-24） | 1299:7749（-6450） |

| 消耗段 | 上己:敌 | 中己:敌 | 下己:敌 | 跨组 |
| --- | --- | --- | --- | --- |
| 0-5 | 2068:1423 | 1363:620 | 542:3230 | 0:0 |
| 5-10 | 4087:2847 | 2501:953 | 757:4519 | 0:0 |

赏金按五人分金包及守恒确认；拾取人路线／其它符种未完整确认。正补含野怪／召唤物；15／20／25未到。以下以原始兵波实体来源统计，收金地点不当兵源，未知及歧义保留区间。

| 普通源差区间 | 上 | 下 |
| --- | --- | --- |
| 0 | [-1013, 118] | [-1256, -35] |
| 1 | [-1520, -219] | [-1413, -758] |
| 0–10 | [-2533, -101] | [-2669, -793] |

| 段／来源 | 确认己:敌 | 己领取 | 敌领取 |
| --- | --- | --- | --- |
| 0/top | 630:864 | 龙骑395、术士235 | 小Y485、骷髅王379 |
| 0/bottom | 482:834 | 小Y321、骷髅王161 | 龙骑601、术士233 |
| 1/top | 348:1231 | 龙骑270、术士78 | 小Y687、骷髅王544 |
| 1/bottom | 405:1239 | 小Y356、骷髅王49 | 龙骑743、术士496 |

| 段／路／方 | 近战 | 远程 | 旗手 | 车 | 未知 |
| --- | --- | --- | --- | --- | --- |
| 0/top/2 | 334 | 43 | 253 | 0 | 0 |
| 0/top/3 | 366 | 240 | 258 | 0 | 0 |
| 0/bottom/2 | 302 | 96 | 84 | 0 | 0 |
| 0/bottom/3 | 432 | 143 | 259 | 0 | 0 |
| 1/top/2 | 257 | 91 | 0 | 0 | 0 |
| 1/top/3 | 506 | 382 | 343 | 0 | 0 |
| 1/bottom/2 | 259 | 146 | 0 | 0 | 0 |
| 1/bottom/3 | 552 | 294 | 393 | 0 | 0 |

| 同英雄 | LH5→10己／敌 | 资产5→10己／敌 | XP5→10己／敌 | 远兵0–5／5–10己/敌 |
| --- | --- | --- | --- | --- |
| 龙骑 | [9, 22]/[19, 40] | [1537, 2376]/[2038, 3509] | [1164, 2308]/[1173, 2647] | [39, 104]/[18, 75] |
| 术士 | [8, 15]/[8, 18] | [1548, 2164]/[1536, 2655] | [1129, 2470]/[1173, 2922] | [34, 56]/[20, 70] |
| 骷髅王 | [5, 6]/[11, 27] | [1195, 1490]/[1563, 2747] | [770, 1642]/[1218, 2629] | [106, 141]/[6, 70] |
| 小Y | [8, 19]/[18, 37] | [1386, 2222]/[1739, 2974] | [1289, 2835]/[1218, 2877] | [63, 83]/[7, 16] |
| 火枪 | [15, 40]/[25, 41] | [1798, 3896]/[2143, 3231] | [2106, 5257]/[2219, 3750] | [26, 47]/[58, 91] |

远兵为活主英雄距本路活敌兵>1600的逐秒采样，不是安全机会。己WK后5分只增1刀，辅助小Y增11；中路资产领先不能掩盖下路核心缺席／死亡和普通源亏损。

## 23个预留采样与21个目标后继

23条实际辅助picker采样归并21个(辅助,目标)，其中16个唯一源关联：核心收12、辅助收1、非英雄收2、被反补1；另5个未知。不是全部机会分母，0.7秒节流和未标actual-picker的普通塔工作存在覆盖边界。辅助预测可收仍不证明安全；coreQueue=-1表示跨Bot接口未知，不能当负队列或可靠无队列。LastAttack是原始GameTime，与录像horn时间181.200012对齐。

| 采样钟／辅助槽 | 候选实体 | 原预留／核心当前目标／辅助预计可收 | 后续结算 |
| --- | --- | --- | --- |
| 0:40.63–0:41.37/3 | [] | 0:40.63 native-lane-owned/none 辅预测False；0:41.37 actual-windup/same 辅预测False | unknown 未知 |
| 1:20.77–1:20.77/4 | ['7094650'] | 1:20.77 accepted-shot/none 辅预测False | core-collected 1:21.33 npc_dota_hero_skeleton_king/melee |
| 1:38.93–1:38.93/4 | ['9470362'] | 1:38.93 actual-windup/same 辅预测True | unknown 未知 |
| 2:13.67–2:13.67/3 | ['492551'] | 2:13.67 actual-windup/same 辅预测False | core-collected 2:13.80 npc_dota_hero_dragon_knight/melee |
| 2:46.07–2:46.07/3 | ['14139478'] | 2:46.07 entry-ready/none 辅预测False | support-collected 2:47.13 npc_dota_hero_warlock/flagbearer |
| 2:53.00–2:53.83/3 | ['13747243'] | 2:53.00 native-lane-owned/none 辅预测True；2:53.83 actual-windup/same 辅预测False | core-collected 2:53.87 npc_dota_hero_dragon_knight/melee |
| 3:12.50–3:12.50/3 | [] | 3:12.50 actual-windup/same 辅预测False | unknown 未知 |
| 3:57.93–3:57.93/3 | ['11684021'] | 3:57.93 actual-windup/same 辅预测False | core-collected 3:58.33 npc_dota_hero_dragon_knight/melee |
| 4:01.50–4:01.50/3 | ['8685785'] | 4:01.50 actual-windup/same 辅预测False | core-collected 4:01.87 npc_dota_hero_dragon_knight/flagbearer |
| 4:52.20–4:52.20/3 | ['2836932'] | 4:52.20 actual-windup/same 辅预测True | core-collected 4:52.93 npc_dota_hero_dragon_knight/melee |
| 4:58.03–4:58.03/3 | ['7424468'] | 4:58.03 native-lane-owned/none 辅预测True | core-collected 4:58.47 npc_dota_hero_dragon_knight/melee |
| 4:58.57–4:58.57/4 | ['8079822'] | 4:58.57 entry-ready/none 辅预测True | nonhero-collected 4:59.07 npc_dota_goodguys_tower1_bot/melee |
| 5:14.43–5:14.43/4 | [] | 5:14.43 actual-windup/same 辅预测False | unknown 未知 |
| 5:16.77–5:16.77/3 | ['5816444'] | 5:16.77 actual-windup/same 辅预测False | core-collected 5:17.07 npc_dota_hero_dragon_knight/melee |
| 5:19.57–5:19.57/3 | ['12125797'] | 5:19.57 native-lane-owned/none 辅预测True | core-collected 5:20.07 npc_dota_hero_dragon_knight/melee |
| 8:02.23–8:02.23/3 | ['15173670'] | 8:02.23 entry-ready/none 辅预测True | nonhero-collected 8:03.20 npc_dota_creep_goodguys_flagbearer/siege |
| 8:20.00–8:20.00/3 | ['8946747'] | 8:20.00 native-lane-owned/none 辅预测False | core-collected 8:20.53 npc_dota_hero_dragon_knight/melee |
| 8:23.77–8:23.77/3 | ['8438809'] | 8:23.77 actual-windup/same 辅预测False | core-collected 8:23.80 npc_dota_hero_dragon_knight/melee |
| 8:26.97–8:26.97/3 | ['8634887'] | 8:26.97 native-lane-owned/same 辅预测False | enemy-deny 8:27.67 npc_dota_hero_shadow_shaman/ranged |
| 8:38.37–8:38.37/3 | [] | 8:38.37 actual-windup/same 辅预测False | unknown 未知 |
| 8:41.87–8:41.87/3 | ['5867730'] | 8:41.87 entry-ready/none 辅预测False | core-collected 8:42.60 npc_dota_hero_dragon_knight/melee |

正常反例：2:53.00术士原地预测49.26≤56、核心尚无目标；2:53.83核心真实同目标前摇，2:53.87同一近战13747243由DK收。4:58.03核心尚无目标，4:58.47同一近战7424468仍由DK收。不能把“没有指向目标”的理论预留全部取消。2:46.07辅助预测尚不致死，随后2:47.13由术士收旗手14139478，初次预留也不等于整窗始终封锁。

两项未收继续追首断点：4:58.57下近战8079822，辅助预计命中0.608秒，5:00前实际在299.067已被己塔收，比该预测命中更早；同时持续伤害覆盖未知、前进／setup受ongoing-damage-unknown拒，不能据预测正值判安全可救。8:02.23上车15173670，核心entry-ready／IDLE／未指向，辅助预计105→21／34伤害、距436；8:01.60及8:02.37同车当前位置完整资格in-range／allow=true，8:02.30核心stage到期；8:02.77原生转同车前摇，但8:03.20车由己旗手收，核心随后释放钟才更新。这里已确认原理论预留阻断辅助选兵，且预测和实际收兵窗口存在差异；还不能把立即解除预留当作必定多收一车，须先核原预测伤害来源／发生时间和真实前摇，不改全部让刀。

`NATIVE-SIDE-HANDOFF / 核心实际可兑现与辅助预留一致 / R254、5ee13d5、8:02.23 / 原place资格合格但辅助被entry-ready预留；核心原生前摇晚于预计，兵由非英雄收 / 原预测与实际兑现首断点继续核 / 12个核心收兵、1个辅助收兵正常反例保留 / 有机制证据后再收归同一资格；未知不当成功，不新增并行抢令。`

## 22个另行详查的边路资源窗口

| 游戏钟／路 | 资源／结果 | 末活体双方状态 | 首个断点或正常反例 |
| --- | --- | --- | --- |
| 0:43.20/top | melee/uncollected-nonhero | 槽0 731/760血 距223 mode3；槽3 750/750血 距871 mode1 | 核心stage尚距223、辅助871，未达到近战接触；上一核心释放1.6秒前，不能称从未动作。 |
| 1:23.73/top | ranged/uncollected-nonhero | 槽0 222/820血 距871 mode4；槽3 790/790血 距1753 mode1 | 核心222/820撤退、辅助1753，真实受压恢复导致缺席，不应强冲收远程。 |
| 2:24.73/top | melee/uncollected-nonhero | 槽0 698/800血 距1403 mode1；槽3 790/790血 距1880 mode16 | 核心1403、辅助1881且TeamRoam，接触之前已丢失机会。 |
| 3:01.27/top | ranged/enemy-deny | 槽0 900/900血 距986 mode3；槽3 697/790血 距775 mode1 | 核心满900仍距986、辅助775；早期准备位置不足，不只是末端一击。 |
| 4:14.33/top | melee/enemy-deny | 槽0 950/950血 距804 mode1；槽3 830/830血 距1245 mode1 | 核心满950仍距804、辅助1245，双方未覆盖接触。 |
| 4:50.00/top | ranged/enemy-deny | 槽0 950/950血 距827 mode1；槽3 830/830血 距988 mode1 | 核心原生正瞄友方近战反补，目标远程距827；不能把必要反补前摇直接清除抢另一刀。 |
| 5:48.20/top | melee/enemy-deny | 槽0 905/1010血 距11981 mode17；槽3 890/890血 距1379 mode1 | 核心满血在泉区、辅助1379；本波空档与恢复返线有关。 |
| 6:15.13/top | melee/uncollected-nonhero | 槽0 1010/1010血 距4758 mode3；槽3 890/890血 距1081 mode1 | 核心满1010尚距4758，辅助1081；普通源损失发生于回线途中。 |
| 7:01.13/top | ranged/uncollected-nonhero | 槽0 887/1010血 距338 mode2；槽3 806/890血 距854 mode1 | 核心处Attack且距338、辅助已安全退出；资源与战斗目标优先级需追实际对象，不以有Attack当已收兵。 |
| 8:03.20/top | siege/uncollected-nonhero | 槽0 755/1010血 距115 mode1；槽3 890/890血 距437 mode1 | 同车15173670，已单独查预留／完整原地资格／原生前摇；首次有合格辅助位置，但预测时序仍待核。 |
| 9:36.40/top | melee/uncollected-nonhero | 槽0 1012/1070血 距11745 mode3；槽3 930/930血 距1577 mode4 | 核心再次回泉后距11745、辅助1577；末期资源缺席未消除。 |
| 0:36.67/bottom | melee/enemy-deny | 槽2 725/800血 距1153 mode3；槽4 640/640血 距716 mode1 | 第一波核心距1153、辅助717，尚未进接触就被反补。 |
| 2:11.93/bottom | melee/enemy-deny | 槽2 333/840血 距6440 mode4；槽4 653/750血 距1734 mode1 | 核心333/840且Retreat、距6440，辅助1734；共同恢复/留线覆盖空档。 |
| 2:44.00/bottom | melee/enemy-deny | 槽2 676/840血 距2729 mode3；槽4 750/750血 距1103 mode1 | 核心返线尚距2729，辅助1103；核心75%血也不能解决几千距离。 |
| 3:55.20/bottom | melee/uncollected-nonhero | 槽2 204/860血 距7019 mode4；槽4 703/790血 距277 mode1 | 核心204/860向泉远7019，小Y277且176.7秒无主英雄释放；已允许短步不等于取得尾刀，需要同资源后继。 |
| 4:23.27/bottom | melee/uncollected-nonhero | 槽2 860/860血 距792 mode1；槽4 790/790血 距714 mode13 | 核心满860距792、小Y714且DefendBot；满状态恢复后的接兵仍慢。 |
| 5:13.00/bottom | ranged/enemy-deny | 槽2 597/920血 距852 mode1；槽4 611/830血 距1168 mode1 | 核心距852、小Y1168，双方在吃树；物品动作与缺接触分开，不把每条请求当消耗次数。 |
| 5:51.53/bottom | melee/uncollected-nonhero | 槽2 523/920血 距296 mode13；槽4 529/830血 距234 mode13 | 双方距296／234但均DefendBot，核心有committed-duty拒；先核真实防守指派，不盲删保护。 |
| 6:29.80/bottom | melee/enemy-deny | 槽2 587/920血 距7297 mode13；槽4 698/830血 距5995 mode1 | 双方离线7297／5995，核心DefendBot；普通兵在任务远行期缺覆盖。 |
| 7:09.13/bottom | melee/enemy-deny | 槽2 459/920血 距6928 mode17；槽4 821/830血 距1161 mode1 | 核心459/920、Farm远6928，小Y1161；回线与模式后继未闭合。 |
| 7:40.40/bottom | flagbearer/enemy-deny | 槽2 558/920血 距4274 mode3；槽4 890/890血 距1318 mode1 | 核心4274、辅助1318，旗手因返线空档被反补，不是核心在兵旁算错最后一下。 |
| 9:13.73/bottom | ranged/enemy-deny | 槽2 596/980血 距759 mode1；槽4 890/890血 距550 mode13 | 核心596/980距759、小Y550且刚释放；辅助实际动作保留，不能把本刀未收称所有提交未执行。 |

21个目标跟踪加22个分布窗口，重复实体不作独立问题；不据数量宣称43个新bug。末快照与模式各有采样误差，回放真值不进入Bot决策。

## 全部计分阵亡及停位候选

8:07.70 槽5 npc_dota_hero_sniper，计分死亡0→1；前20秒总来伤1081，主要来源：npc_dota_hero_sniper/dota_unknown:622、npc_dota_hero_sniper/sniper_assassinate:240、npc_dota_creep_goodguys_melee/dota_unknown:132、npc_dota_hero_sniper/sniper_shrapnel:66、npc_dota_creep_goodguys_ranged/dota_unknown:21；首末状态[{'t': 468.6, 'pos': [-762, -595], 'hp': 801, 'maxhp': 880}, {'t': 487.6, 'pos': [345, 28], 'hp': 240, 'maxhp': 1080}]。
8:19.33 槽2 npc_dota_hero_skeleton_king，计分死亡0→1；前20秒总来伤858，主要来源：npc_dota_hero_dragon_knight/dragon_knight_breathe_fire:348、npc_dota_hero_warlock/warlock_shadow_word:185、npc_dota_hero_dragon_knight/dota_unknown:114、npc_dota_hero_warlock/dota_unknown:90、npc_dota_hero_warlock/warlock_fatal_bonds:56、npc_dota_hero_dragon_knight/dragon_knight_dragon_tail:44、npc_dota_hero_dragon_knight/dragon_knight_wyrms_wrath:16、npc_dota_hero_warlock/skeleton_king_vampiric_spirit:4、npc_dota_creep_badguys_melee/dota_unknown:1；首末状态[{'t': 479.6, 'pos': [5690, -5937], 'hp': 695, 'maxhp': 980}, {'t': 498.6, 'pos': [3991, -6107], 'hp': 3, 'maxhp': 980}]。

敌火枪8:07.70由我方刺杀收尾；己WK8:19.33计分死亡。WK前20秒695→3血，火焰气息348、Word185及DK普攻114为已知主因，退离路径5690,-5937→3991,-6107；不能只凭死亡画面断言哪条阈值命中，须追公开技能／持续伤害和最早可撤时机。阵亡不能被中路优势抵消。

| 类／钟 | 英雄／血 | 活敌兵距离 | 完整actions／候选原因 |
| --- | --- | --- | --- |
| strict/1:31.60–1:41.60 | 小 Y 710/710→544/750 | 165–187 | {'伤害': 329, '治疗': 6}；已有治疗/伤害或施法，不能称无动作；full-action-horizon,no-resource-progress |
| strict/1:42.60–1:52.60 | 术士 790/790→790/790 | 435–779 | {'伤害': 59}；已有治疗/伤害或施法，不能称无动作；hold-lastseen-veto,full-action-horizon,hold-advance-veto,support-uncovered-control |
| strict/3:02.60–3:19.60 | 小 Y 750/750→790/790 | 586–663 | {'治疗': 35}；已有治疗/伤害或施法，不能称无动作；no-resource-progress |
| strict/4:11.60–4:21.60 | 骷髅王 407/860→860/860 | 10009–10550 | {}；泉区恢复407→860，正常恢复反例；离线成本另计； |
| strict/7:02.60–7:22.60 | 小 Y 779/830→830/830 | 1039–1145 | {'治疗': 137}；已有治疗/伤害或施法，不能称无动作； |
| strict/7:32.60–7:42.60 | 术士 890/890→890/890 | 547–547 | {'伤害': 1822}；实际Upheaval及1822持续伤害，明确施法正常反例；full-action-horizon |
| strict/7:48.60–8:02.60 | 术士 890/890→890/890 | 437–437 | {}；无新主输出；距离与模式仍不单独证明安全刀；full-action-horizon |
| short/9:48.60–9:57.60 | 小 Y 806/890→794/890 | 206–461 | {'治疗': 15, '伤害': 737}；已有治疗/伤害或施法，不能称无动作；no-resource-progress |
| drift/1:07.60–1:17.60 | 小 Y 710/710→710/710 | 598–684 | {}；无新主输出；距离与模式仍不单独证明安全刀；no-resource-progress,support-uncovered-control |
| drift/2:01.60–2:12.60 | 术士 755/790→788/790 | 187–759 | {}；无新主输出；距离与模式仍不单独证明安全刀；hold-advance-veto,hold-point,in-range,support-uncovered-control |
| drift/2:36.60–2:46.60 | 术士 790/790→746/790 | 54–835 | {'伤害': 595}；已有治疗/伤害或施法，不能称无动作；support-uncovered-control,support-paired-control-budget,hold-lastseen-veto,hold-advance-veto |
| drift/3:02.60–3:15.60 | 术士 703/790→655/830 | 133–794 | {'治疗': 41, '伤害': 29}；已有治疗/伤害或施法，不能称无动作；support-uncovered-control,no-resource-progress,support-actor-damage-budget,in-range |
| drift/3:29.60–3:41.60 | 小 Y 588/790→641/790 | 1635–1947 | {}；无新主输出；距离与模式仍不单独证明安全刀； |
| drift/3:54.60–4:10.60 | 术士 774/830→826/830 | 149–722 | {}；无新主输出；距离与模式仍不单独证明安全刀；in-range,hold-advance-veto,hold-point,no-resource-progress |
| drift/3:58.60–4:09.60 | 小 Y 722/790→774/790 | 1359–1819 | {}；无新主输出；距离与模式仍不单独证明安全刀； |
| drift/4:35.60–4:47.60 | 骷髅王 906/920→767/920 | 136–516 | {'治疗': 16}；已有治疗/伤害或施法，不能称无动作；hold-lastseen-veto,hold-point |
| drift/4:46.60–4:59.60 | 术士 830/830→830/830 | 194–2215 | {'伤害': 32}；已有治疗/伤害或施法，不能称无动作；support-actor-damage-budget,support-uncovered-control |
| drift/5:02.60–5:18.60 | 术士 830/830→890/890 | 310–889 | {'伤害': 11}；已有治疗/伤害或施法，不能称无动作；support-actor-damage-budget,hold-advance-veto,in-range,full-action-horizon |
| drift/5:05.60–5:15.60 | 龙骑 950/950→1010/1010 | 115–320 | {'治疗': 70}；已有治疗/伤害或施法，不能称无动作； |
| drift/5:44.60–6:02.60 | 术士 890/890→890/890 | 1111–1494 | {}；无新主输出；距离与模式仍不单独证明安全刀； |
| drift/6:31.60–6:41.60 | 火枪 880/880→880/880 | 283–362 | {}；无新主输出；距离与模式仍不单独证明安全刀； |
| drift/8:15.60–8:25.60 | 术士 890/890→930/930 | 495–1125 | {}；无新主输出；距离与模式仍不单独证明安全刀；support-actor-damage-budget,hold-advance-veto |

strict7／short1／drift14，全部22项用完整actions.tsv，含泉区恢复、技能输出、微移、中路原生空档；不是22次已证挂机。

## 补给、TP、目标与比较

| 槽 | 到手正增量 |
| --- | --- |
| 0 | 1:30.60 item_magic_stick×1、2:57.60 item_magic_wand×1、8:08.60 item_tango_single×1、9:27.60 item_tango×3 |
| 1 | 3:21.60 item_magic_wand×1、3:21.60 item_flask×1 |
| 2 | 3:17.60 item_tango_single×1、3:45.60 item_magic_wand×1、4:09.60 item_tango×3 |
| 3 | 4:11.60 item_sobi_mask×1 |
| 4 | 1:00.60 item_magic_wand×1、5:08.60 item_tango_single×1 |
| 5 | 2:15.60 item_flask×1、2:15.60 item_magic_stick×1、3:05.60 item_magic_wand×1 |
| 6 | 1:04.60 item_magic_stick×1、2:21.60 item_magic_wand×1 |
| 7 | 1:29.60 item_magic_stick×1、4:01.60 item_magic_wand×1、5:38.60 item_tango_single×1、6:30.60 item_tango_single×1 |
| 8 | 1:05.60 item_clarity×1、2:23.60 item_magic_stick×1、7:13.60 item_flask×1、7:13.60 item_magic_wand×1、8:21.60 item_ring_of_regen×1、9:27.60 item_headdress×1 |
| 9 | 0:56.60 item_clarity×1、4:29.60 item_sobi_mask×1、8:38.60 item_flask×1、8:38.60 item_magic_wand×1 |

正增量不含开局、只为到手下界，不证明信使路径／使用。HEAL总量不是净恢复，分段原数保存在supporting-metrics。

| 槽／英雄 | TP开始→结束 | 前→后状态 | 位移 |
| --- | --- | --- | --- |
| 2/npc_dota_hero_skeleton_king | 4:19.63→4:22.63 | {'t': 259.6, 'x': -7083, 'y': -6590, 'hp': 782}→{'t': 263.6, 'x': 4722, 'y': -6231, 'hp': 860} | 11810.5 |
| 0/npc_dota_hero_dragon_knight | 5:39.87→5:42.87 | {'t': 339.6, 'x': -6298, 'y': 3663, 'hp': 539}→{'t': 343.6, 'x': -6766, 'y': -6402, 'hp': 668} | 10075.9 |
| 5/npc_dota_hero_sniper | 6:15.13→6:18.13 | {'t': 374.6, 'x': 481, 'y': 286, 'hp': 287}→{'t': 379.6, 'x': 6752, 'y': 6240, 'hp': 272} | 8647.3 |
| 2/npc_dota_hero_skeleton_king | 6:28.33→6:31.33 | {'t': 387.6, 'x': -2163, 'y': -6434, 'hp': 579}→{'t': 392.6, 'x': 4849, 'y': -6204, 'hp': 601} | 7015.8 |
| 7/npc_dota_hero_skeleton_king | 7:36.13→7:39.13 | {'t': 455.6, 'x': -6298, 'y': 3838, 'hp': 346}→{'t': 460.6, 'x': 6467, 'y': 6105, 'hp': 283} | 12964.7 |
| 5/npc_dota_hero_sniper | 8:05.07→8:07.70 | {'t': 484.6, 'x': 228, 'y': 26, 'hp': 411}→{'t': 488.6, 'x': 345, 'y': 28, 'hp': 0} | 117.0 |
| 2/npc_dota_hero_skeleton_king | 8:36.20→8:39.20 | {'t': 515.6, 'x': 4089, 'y': -6075, 'hp': 0}→{'t': 520.6, 'x': 4841, 'y': -6208, 'hp': 980} | 763.7 |
| 0/npc_dota_hero_dragon_knight | 9:23.07→9:26.07 | {'t': 562.6, 'x': -5632, 'y': 3136, 'hp': 209}→{'t': 566.6, 'x': -6754, 'y': -6410, 'hp': 231} | 9611.7 |

英雄归属塔伤：己火枪114，敌火枪47、术士396；非英雄塔伤另存，无塔钱。

同7010 R253对照：队差−3765→−2968，上／下资产−1626／−1824→−1181／−2452，普通源最低亏损821／852→101／793；本轮策略未改变，单局波动不归功于观测。较好7008 R247只作历史定位。上一局断开12:48:28至本局13:32:45相隔44分17秒，因完整复核、两次诊断边界补齐、最终字节行尾重验及工坊暂停，未达到每小时三局，不按调用次数充数。下一项离线先核8:02预测时序及预留实际任务，不连开刷局，稳定15分0。
