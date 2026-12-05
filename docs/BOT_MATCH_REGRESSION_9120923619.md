# 第262次启动 9120923619｜赛前回执读取起点错置，2:59.87主动中止

无效配置流程启动，不计10分钟经济效果、胜负、职责实战验收或15分钟稳定。5/10/15/20/25均未到，三路经济/补刀/反补/双向消耗及控符在这些截点不可得，不能补零。实际行为e820077已加载并触发，不因本次操作错误回滚无关Bot修复。

## 实际配置、结束和归档

行为`e820077da893238bac0e36af13c9a82261a85a05`；7010／11310915，原镜像、双困难、本地主机、天辉本地1对夜魇1627071163，真人未分配、教练空，四分之一有边框窗口，Fret/Buff关。998文件干净冻结，147Lua入口/470语法/2JS通过，八份WIP排除且哈希不变，无构建。
Bot清单fe50e65d602b1dcd11b954087f7bd80a99f91b4a13632e7523c18782d561a30b，配置6c1f3724855ce9ee7ae11eb52c96bab705449fd81a609ae5c94ed3a113acf1a3；对手原始8bf23d21d6beee6ea57b00b555b368f77d507b35b945d1ed754a478ad574a34a、活动df3dba0eacb3ca82c419cb67aea6cb9030180a8324a7ae4254dc9a913e146426。工坊19:41:27 None，19:41:58.972暂置，19:42:22.811最终318/76逐文件读回。
实际开局分路{'0': 'bottom', '1': 'mid', '2': 'bottom', '3': 'top', '4': 'top', '5': 'mid', '6': 'bottom', '7': 'top', '8': 'top', '9': 'bottom'}；身份{'5': 'npc_dota_hero_sniper', '6': 'npc_dota_hero_dragon_knight', '7': 'npc_dota_hero_skeleton_king', '0': 'npc_dota_hero_skeleton_king', '8': 'npc_dota_hero_shadow_shaman', '9': 'npc_dota_hero_warlock', '1': 'npc_dota_hero_sniper', '2': 'npc_dota_hero_shadow_shaman', '3': 'npc_dota_hero_warlock', '4': 'npc_dota_hero_dragon_knight'}。35–105秒各70票、真实独立观战，未微操。
19:45:02确有新BEGIN、host_timescale4、sv_cheatstrue、END和F11=disconnect；前一钟−54.833，后续负钟存在。实际速度已经设成4，不是R258的1倍故障。错误在于第二次watch仍waiting/clockNone时先提交倍速，随后覆盖entry为命令之后的−14.833/offset109439，finalize只从新offset找回执而漏掉19:45:02的现存回执。第一次还因beforeClock=None报错，第二次等待已越过号角；没有取得赛前完整通过状态。
按规范立即结束时，控制台仍打开，官方截停器发F11后无新USER；返回disconnect-unconfirmed，不能当已结束。随后刷新观察，在原生控制台提交disconnect，19:46:29 USER和SourceTV均完成；没有继续等到10分钟。下次先保存命令前ready快照，保留该offset；结束前先关闭控制台再用F11。
实际hornTick5080、lastTick10476，终点2:59.87。录像temp_build/abort-r262-9120923619.dem，5449791字节，SHAd07a3cba449e1b6a389e8c46bd7d0c8efa5388be4b009d7f54621c4541b146a6；日志temp_build/console.9120923619.r262.log，SHA7be86104681c1f88c2757562bd6066793f9cbc4e01afbf3b35a517687b76067e。
还原{'operation': 'Restore', 'botTarget': 'D:\\workspace\\OpenHyperAI\\bots', 'clientOverride': False, 'opponentSelector': 'CB500FC53F39EEF815154BE8DFFB5944278EFFDCF1E1AAA2B33CB84BF76A7EA0', 'clientBuild': ['ClientVersion=7010', 'SourceRevision=11310915'], 'observedUtc': '2026-12-05T11:47:59.3790432Z'}；clientAlive=True。正常赛后保留客户端。

## 仅作机械诊断的新分支

所有5次关键刀均为我方DK，均有实际LastAttack释放；其中3次resource-contact-last-hit、2次native-idle-last-hit，native-move-last-hit本片段0。新到位分支确实选中并执行，不代表普通移动分支已经实战验证，更不代表整路经济改善。

| 提交钟 | 类型 | 实际释放 | 结算联结及限制 |
| --- | --- | --- | --- |
| 1:09.53 | native-idle-last-hit | 1:10.00 | 同tickDK36金，源路线在中/上间歧义，保持未知。 |
| 1:47.53 | resource-contact-last-hit | 1:48.07 | 同tick唯一近战5654141、上路源37金，无临近收金混淆；订单无实体句柄，不冒充反事实净新增。 |
| 2:25.03 | native-idle-last-hit | 2:25.53 | 同tickDK35金，唯一上路近战源。 |
| 2:29.33 | resource-contact-last-hit | 2:29.87 | 同tickDK34金，源路线在下/上间歧义，保持未知。 |
| 2:42.77 | resource-contact-last-hit | 2:43.30 | 2:43.26667唯一上路旗手4948424，DK同tick两笔34/46金；释放采样2:43.30仅一tick精度差，不拆成两个独立机会。 |

3次到位提交→3释放→2次有唯一兵源联结，另一源路线歧义；无效且仅一启动，不满足两场可比验收。实际命令、释放、结算和经济效果分开报告。

## 十二个上下路决策窗口

| 钟／路／实体 | 结果与首个可见断点 |
| --- | --- |
| 0:44.20/top/9617712 | enemy-deny；DK距1184、术士630，尚未形成近战接触；此前LastAttack为开局基准，不把225秒误算局内挂机。首缺口在提前接兵。 |
| 1:15.40/top/1459808 | collected；普通兵由英雄收取，为正常反例；DK最近采样距209、术士370，快照后仍能进攻，不把采样略远判必漏。 |
| 1:23.00/top/1574459 | enemy-deny；DK满血距189、术士719，远程被反补；已到接触边缘但缺同帧完整安全与目标输入，不把本次新职责自动算一次合格机会。 |
| 2:07.33/top/5162971 | enemy-deny；DK满血距830、术士585，核心未接触，辅助在射程附近；继续追完整辅助接任，而非只改核心尾刀公式。 |
| 2:12.60/top/8718284 | enemy-deny；DK1183、术士1014，两人均未提前到位；高血量并未变成持续接触。 |
| 2:57.07/top/5818007 | uncollected-nonhero；DK满血距183，临近日志确有creep-windup；近战由非英雄收。不能删除真实前摇保护，要前追起手时序及之前移动。 |
| 0:52.87/bottom/4964640 | enemy-deny；WK距1036、小Y583，远程被反补；第一处缺口为两人都未进入各自攻击范围。开局尚无释放不能据跨号角LastAttack算234秒挂机。 |
| 1:08.00/bottom/15074906 | enemy-deny；WK满血距369、小Y665，近战被反补；仍缺接触，不给原地新分支记失败。 |
| 1:22.73/bottom/5523014 | enemy-deny；WK距474、小Y671，近战被反补；连续数波接近不足仍在，新到位职责不能追回这些兵。 |
| 1:47.40/bottom/5736107 | uncollected-nonhero；WK448/780且距3791，3.8秒前后有真实恢复回程记录，小Y距1695；合理恢复是反例，须追受压与返线成本。 |
| 2:13.80/bottom/14583791 | uncollected-nonhero；WK733/820距323且前1.6秒有释放，小Y满血距849；近战由非英雄收，需核目标与前进时序，不概括脚本完全未执行。 |
| 2:38.27/bottom/14139659 | uncollected-nonhero；旗手被非英雄收，WK与小Y分别距2116/1956；两人离波先于末端尾刀问题。 |

这些是12个独立兵的窗口，不等同12个代码bug；无完整安全输入时不声称本次必应出手。

## 全部停位、阵亡和TP

| 候选钟 | 完整actions与复核 |
| --- | --- |
| 1:00.67–1:10.67，术士 | 740/750→满血，活兵距222–268，无普攻/伤害/治疗；先有unknown-risk，后independent-safe，继而control约束。1:09.53核心已接尾刀并释放，不能把合理让刀全部判挂机，也不能据后段安全解释整个十秒。 |
| 1:33.67–1:48.67，术士 | 满血，完整actions含105治疗/16伤害，是有效恢复/输出反例，非完全无事可做。 |
| 2:34.67–2:47.67，术士 | 790→789血，最近活兵约104，无输出；相邻核心确有到位尾刀，不凭组合有人出手证明辅助整段合理。目标资格与替代动作待证。 |
| 2:43.67–2:54.67，小Y | 610→597血，活兵最近176，有67治疗；独立安全和实际伤害预算变化，未证明整段有可补安全目标。 |

全部4个候选（strict1、drift3、short0）以完整actions.tsv复核；本片段全部英雄计分阵亡0、TP0、建筑死亡0，不能推广到未到的后续时间。
辅助预留7采样/7目标：{'unknown': 2, 'core-collected': 3, 'nonhero-collected': 1, 'enemy-deny': 1}；3个正常核心收兵反例保留，不整体取消让刀。

## 下一次同冻结验证

先修复操作顺序：等待同一比赛的ready且有负钟，保存entry-ready.before-speed.json；然后打开控制台、提交速度、只用该命令前offset核新回执与版本，禁止覆盖成命令后起点。成功即Esc关控制台并启动600秒控制器；失败也先关控制台再F11，若未获USER立即恢复原生disconnect。已结束后才能分析，不能把观察器waiting当新游戏重开。
R263可沿用同冻结e820077，假设为上述到位交接是否真实提高源收取，普通移动接任尚待机会。最近有效R261普通源至少亏225/270，较好同build R255也仍未达标；本次短片段不能与它们比较10分钟收益。
证据目录：temp_build/r262-ready-resource-preflight、temp_build/review-r262-9120923619-analysis；现有已编译Clarity导出，无构建。稳定15分0。
