# R310 / XY-G10：9130005601

正式10分钟：全队净资产+1909、下路−2612、下路普通线兵金−285，未达目标。上/中路分别+2210/+2311，仍在掩盖下路问题。下路己WK3死、小Y4死；本局首要亏损是下路击杀/助攻收入−1911，不是单纯尾刀少。

## 实际版本与条件

行为af2e4fea546f84d5e05c662a155de267d6209136；开局文档35afd77。build7016/source11322021，固定未修改天地星1627071163原始76Lua哈希，本地主机、双方Hard、十Bot、固定火枪/DK/WK/小Y/术士镜像。分路仍上己DK/术士对敌WK/小Y、下反向，中火枪。普通未分配观战、教练空，有边框802×480，客户端复用且赛后保留。bots临时指向冻结76文件，原bots_example保留；十人选齐恢复对手临时选人，赛后恢复D:/workspace/OpenHyperAI/bots。五实际完整行为SHA和五个defaultItem=false/hook=function/LuaComplement=function回执正确，无脚本运行错误。只读每2秒资源与返线资格探针在冻结清单记录，没有额外发令。

2026-12-09 20:01:51.283开局，20:03:27实际4倍/sv_cheatstrue/END/F11回读；前钟−59.8、后−57.933。602.3触发手动F11，USER与SourceTV完成，录像末点10:04.20；赛中只日志计时，无持续截图。一次还原对手命令误用参数Action，脚本默认尝试Activate而被原联接检查安全拒绝，没有改变文件；随后使用正确Operation=RestoreOpponent并核哈希成功。不能把这次操作拒绝计为Bot故障。

与同7016 R309比较：队伍+2056→+1909，下路+86→−2612、线兵+322→−285，死亡3→7全部落在下路。两个行为不同的单局不能隔离推断TP让经济退步；实际返线已兑现但没有解决死亡与压制。最好历史R297/ec4dc84/7011另列，不混同版窗口。

## 三路与控符

差值均星奕−天地星；伤害为真实非幻象英雄受敌方英雄/明确归属召唤物的实际伤害。

| 截点 | 路 | 资产差 | 正补差 | 反补差 | 普通线兵金差 | 双向伤害 星奕:天地星 | 伤害差 |
|---|---|---:|---:|---:|---:|---:|---:|
| 5:00.27 | 上 | +756 | +8 | +7 | +398 | 3622:2197 | +1425 |
| 5:00.27 | 中 | +525 | +12 | +7 | +490 | 1527:1011 | +516 |
| 5:00.27 | 下 | -917 | -1 | -2 | -226 | 3395:4400 | -1005 |
| 10:00.27 | 上 | +2210 | +33 | +18 | +1690 | 8797:6078 | +2719 |
| 10:00.27 | 中 | +2311 | +35 | +22 | +1619 | 4453:2046 | +2407 |
| 10:00.27 | 下 | -2612 | -7 | -4 | -285 | 6059:11597 | -5538 |

5分资产7888:7524（+364）、经验7259:6169（+1090）、正补58:39/反补31:19、赏金3:3。10分资产14457:12548（+1909）、经验16260:13935（+2325）、正补146:85/反补70:34、赏金3:4（收入差全队−260）。最终击杀4:7、死亡7:4、无塔倒；水符0:3，强化0:1（对方WK取得，种类未导出）。己方赏金DK1/WK2，对方小Y3/术士1；不平均分给各路。

下路资产闭合：线兵−285、召唤物−15、野怪−30、击杀助攻−1911、赏金−104、死亡多掉117、资产留存调整−150，共−2612；信使收入差0，分类残差0。留存未逐物品归因，不虚称漏刀钱。己WK15/4刀、2042资产，小Y25/7刀、2361；敌DK20/8刀、3320，术士27/7刀、3695。辅助收刀较多，但没有逐兵机会证据便不能称抢核心刀。

| 时段 | 上 双向伤害 | 中 双向伤害 | 下 双向伤害 | 跨组合双向 | 全队双向 |
|---|---:|---:|---:|---:|---:|
| 0-5 | 3622:2197 | 1527:1011 | 3395:4400 | 0:0 | 8544:7608 |
| 5-10 | 5175:3881 | 2926:1035 | 2664:7197 | 225:388 | 10990:12501 |

## 25个决策窗口（重复共因合并，不等于25个独立bug）

| 游戏钟 | 观察 | 首断点/反例/下一步 |
|---|---|---|
| 0:38.27–0:50.27 | 小Y满血原地、无输出，兵447/敌730、射程资源0 | 普通LANING停位候选；不能凭近兵认定当前可安全出手，须补原生任务/目标与敌距证据 |
| 1:08–1:25.87 | WK约303血库存大药就绪；1:12.83使用，持续13秒至满720 | 恢复实际兑现；仍有约4秒资源候选等待，完整队列/风险未齐，不造额外迟用bug |
| 1:29.97–1:32.87 | WK普通LANING向416距离DK交Q，真实59+15+15伤害 | 唯一普通poke接受有实效；小Y全场无普通Q接受，拒因以范围/恢复为主，需查位置而非强放施法 |
| 1:46.43–1:59.47 | DK156血用大药，效果13秒，157→780血 | 原暗言观察并未把友方治疗当有害；HP变化含其它恢复，不把623全归大药 |
| 1:58.67–2:12.67 | 小Y107血，风险138仍admission-safe；退行中被追、眩晕、暗言，最终死亡 | 原生/TeamRoam已有退行，非原地没执行；需回溯更早进入危险点、控制与残留伤害，不能把最终死因等于第一错 |
| 2:28.20–2:32.27 | 小Y新LANE-RETURN实际3秒引导、从泉水落到下塔后 | 新增唯一物品入口真实兑现；未证明后续所有交战有益 |
| 3:10.20 | 对方小Y被己术士/龙骑/兵击杀 | 己方上路配合正常收益反例；保留，不因下路弱同时改坏上路 |
| 3:20.27–3:30.27 | 己小Y原地满血恢复后仍无输出，兵982/敌1099 | 无射程可补资源，不能算已证实补刀漏发；需定位安全接近选择 |
| 3:20.27–3:30.27 | DK位置不动但喷火288伤害/47恢复 | 自动停位表命中但非挂机；不能给全体十秒自动挪动 |
| 3:56.77–4:09.80 | 己火枪348血大药实际13秒，之后继续中路压制 | 保留恢复和火枪已有优势，中路10分+2311 |
| 3:59.27–4:13.20 | 小Y689血风险205；4:02.90攻击DK，已出现暗言不确定与354预算，随后死亡 | 攻击承诺与脱离时机需对照；unknownDot阻静止承诺但未直接等同致死撤退，不能以风险日志当其已撤 |
| 4:31.83–4:36.27 | 小Y第二次新返线TP实际落地 | 不是TP下塔无落地；后续核心保护/交战需另查 |
| 5:36.70–5:50.60 | WK219血风险236，后退；5:44附近进入终末状态，5:50.60最终死亡 | 终末阶段预算0不表示此前没危险，也不能再计一次死亡；首错需前移到有效生命结束前 |
| 6:07.57–6:11.27 | WK复活即新返线TP，从实际−6791,−6286落到4690,−6305 | 审计before一秒样本仍是尸体位置，3532位移属取样口径；真实大位移落地已确认 |
| 7:02.87 | 对方火枪在2.7秒TP中被己火枪狙击击杀 | 对手也有死亡中止TP；不是所有短TP都由脚本取消 |
| 7:25.87–7:39.93 | WK305血风险296；随后暗言/链接，经过中立区终末死亡 | 伤害与退出裕量可能不足；还需组合施法/已有DOT/退路时间，不能仅调一条血量阈值 |
| 7:44.50–7:58.47 | 小Y92血持续被追，中立蛙伤害、后续暗言死亡 | 退行动作已发且兑现位移；应定位更早的接战退出与路线，不归成移动脚本未执行 |
| 8:06.43–8:10.27 | WK第二次复活返线TP落地 | 合计4次新返线均落地，无重复取消/回泉循环由本入口直接证实 |
| 8:24.03–8:36.03 | 小Y满资源TP ready仍步行，意图no-safe-benefit | 资格拒绝原因还没拆到波次/塔/可见威胁，不直接认定新入口失效或放松安全条件 |
| 8:23.77–8:36.80 | 术士给己DK大药13秒 | 正常盟友195门仍能用，未因持续伤害否决扩大成所有恢复拒绝 |
| 9:11.27–9:24.27 | 己DK小幅移动但无输出，兵1136/敌599、射程资源0 | 另一停位候选，和小Y静止同归位置/机会调查，缺当帧任务证据不拆新bug |
| 9:13.43–9:26.47 | 己小Y给WK大药，444→752血、13秒 | 正常盟友恢复实效；不宣称净308全部由药贡献 |
| 9:27.33–9:37.47 | 小Y880血接近，预算361；后链接/暗言/地狱火/喷火尾等集中伤害死亡 | 共享风险仅每敌人选一项技能加普攻，地狱火光环无生存预算、链接条件伤害未建模；代码局限已定位，但各项当帧可用和因果待配对 |
| 9:29.03–9:39.27 | WK708血预算360、随后同波死亡 | 与小Y是同波共因候选，不算第二个独立伤害模型bug；终末死亡计一次 |
| 9:53.97–10:04.20 | 火枪TP完成；术士/WK/小Y最后3个TP跨结束点 | 3条右删失不判成功或失败；死后before采样尤其不能把复活位移算TP落地 |

## 全部死亡、TP和停位

伤害仅列最后12秒，已排除幻象受伤，不能当全段总伤害或第一决策错误。WK延迟死亡的最终passive inflictor不等于刚在该秒首次被杀。

- 2:12.67 星奕 npc_dota_hero_shadow_shaman：npc_dota_hero_warlock/warlock_fatal_bonds:30；npc_dota_hero_dragon_knight/dragon_knight_dragon_tail:43；npc_dota_hero_dragon_knight/dragon_knight_wyrms_wrath:24；npc_dota_hero_dragon_knight/dota_unknown:105；npc_dota_hero_warlock/warlock_shadow_word:16。终结标记dota_unknown。
- 3:10.20 天地星 npc_dota_hero_shadow_shaman：npc_dota_hero_warlock/warlock_fatal_bonds:35；npc_dota_hero_warlock/warlock_shadow_word:18；npc_dota_creep_goodguys_ranged/dota_unknown:10；npc_dota_hero_dragon_knight/dragon_knight_wyrms_wrath:32；npc_dota_hero_dragon_knight/dota_unknown:195；npc_dota_creep_goodguys_melee/dota_unknown:34；npc_dota_hero_warlock/dota_unknown:169。终结标记dota_unknown。
- 4:13.20 星奕 npc_dota_hero_shadow_shaman：npc_dota_hero_warlock/dota_unknown:330；npc_dota_creep_badguys_melee/dota_unknown:62；npc_dota_creep_badguys_ranged/dota_unknown:79；npc_dota_hero_warlock/warlock_fatal_bonds:37；npc_dota_hero_warlock/warlock_shadow_word:162；npc_dota_hero_dragon_knight/dragon_knight_breathe_fire:57；npc_dota_hero_dragon_knight/dragon_knight_dragon_tail:43；npc_dota_hero_dragon_knight/dragon_knight_wyrms_wrath:31；npc_dota_hero_dragon_knight/dota_unknown:123。终结标记dragon_knight_wyrms_wrath。
- 5:50.60 星奕 npc_dota_hero_skeleton_king：npc_dota_hero_warlock/warlock_fatal_bonds:115；npc_dota_hero_warlock/dota_unknown:45；npc_dota_hero_warlock/skeleton_king_vampiric_spirit:14。终结标记skeleton_king_vampiric_spirit。
- 7:02.87 天地星 npc_dota_hero_sniper：npc_dota_hero_sniper/sniper_shrapnel:66；npc_dota_hero_sniper/dota_unknown:54；npc_dota_hero_sniper/sniper_assassinate:148。终结标记sniper_assassinate。
- 7:39.93 星奕 npc_dota_hero_skeleton_king：npc_dota_hero_warlock/warlock_fatal_bonds:104；npc_dota_hero_warlock/warlock_shadow_word:198；npc_dota_hero_warlock/dota_unknown:48；npc_dota_neutral_kobold_taskmaster/dota_unknown:6；npc_dota_neutral_kobold/dota_unknown:1；npc_dota_neutral_kobold_taskmaster/skeleton_king_vampiric_spirit:5。终结标记skeleton_king_vampiric_spirit。
- 7:58.47 星奕 npc_dota_hero_shadow_shaman：npc_dota_hero_dragon_knight/dragon_knight_wyrms_wrath:7；npc_dota_hero_dragon_knight/dota_unknown:64；npc_dota_hero_warlock/warlock_shadow_word:31；npc_dota_neutral_froglet_mage/dota_unknown:24。终结标记warlock_shadow_word。
- 9:31.93 天地星 npc_dota_hero_skeleton_king：npc_dota_hero_dragon_knight/dragon_knight_breathe_fire:173；npc_dota_hero_warlock/warlock_fatal_bonds:149；npc_dota_hero_dragon_knight/dragon_knight_dragon_tail:44；npc_dota_creep_goodguys_ranged/dota_unknown:8；npc_dota_hero_warlock/warlock_shadow_word:28；npc_dota_hero_dragon_knight/dragon_knight_wyrms_wrath:9；npc_dota_hero_dragon_knight/dota_unknown:51；npc_dota_hero_warlock/dota_unknown:34；npc_dota_hero_warlock/warlock_imp_explode:1；npc_dota_hero_warlock/skeleton_king_vampiric_spirit:1。终结标记skeleton_king_vampiric_spirit。
- 9:34.87 天地星 npc_dota_hero_sniper：npc_dota_hero_sniper/sniper_shrapnel:160；npc_dota_hero_sniper/sniper_assassinate:155。终结标记sniper_assassinate。
- 9:37.47 星奕 npc_dota_hero_shadow_shaman：npc_dota_hero_warlock/warlock_fatal_bonds:197；npc_dota_hero_warlock/warlock_shadow_word:148；npc_dota_creep_badguys_flagbearer/dota_unknown:49；npc_dota_hero_dragon_knight/dragon_knight_breathe_fire:167；npc_dota_hero_warlock/warlock_imp_explode:84；npc_dota_warlock_golem/warlock_golem_permanent_immolation:76；npc_dota_hero_dragon_knight/dragon_knight_dragon_tail:42；npc_dota_warlock_golem/warlock_golem_flaming_fists:40；npc_dota_warlock_golem/dota_unknown:74；npc_dota_hero_dragon_knight/dragon_knight_wyrms_wrath:7；npc_dota_hero_dragon_knight/dota_unknown:66；npc_dota_hero_warlock/dota_unknown:59。终结标记warlock_golem_permanent_immolation。
- 9:39.27 星奕 npc_dota_hero_skeleton_king：npc_dota_hero_warlock/dota_unknown:132；npc_dota_hero_warlock/warlock_fatal_bonds:191；npc_dota_hero_warlock/warlock_shadow_word:39；npc_dota_hero_dragon_knight/dragon_knight_breathe_fire:173；npc_dota_hero_warlock/warlock_imp_explode:176；npc_dota_warlock_golem/warlock_golem_flaming_fists:40；npc_dota_warlock_golem/dota_unknown:75；npc_dota_warlock_golem/warlock_golem_permanent_immolation:22；npc_dota_hero_warlock/skeleton_king_vampiric_spirit:17。终结标记skeleton_king_vampiric_spirit。

| TP槽（0–4己方） | 起止 | 时长 | 观察与边界 |
|---|---|---:|---|
| 3 | 2:28.30–2:31.30 | 3.000 | 原1秒采样位移11361 |
| 8 | 3:30.73–3:33.73 | 3.000 | 原1秒采样位移11021 |
| 7 | 3:43.53–3:46.53 | 3.000 | 原1秒采样位移11434 |
| 5 | 3:44.27–3:47.27 | 3.000 | 原1秒采样位移8964 |
| 3 | 4:31.93–4:34.93 | 3.000 | 原1秒采样位移11509 |
| 7 | 5:22.60–5:25.60 | 3.000 | 原1秒采样位移11833 |
| 5 | 5:38.47–5:41.47 | 3.000 | 原1秒采样位移8404 |
| 8 | 5:59.40–6:02.40 | 3.000 | 原1秒采样位移11370 |
| 2 | 6:07.77–6:10.77 | 3.000 | 原1秒采样位移3532；before为尸体，按实际提交起点至后采样11731 |
| 6 | 6:19.33–6:20.23 | 0.900 | 原1秒采样位移0 |
| 5 | 7:00.20–7:02.90 | 2.700 | 原1秒采样位移214 |
| 2 | 8:06.60–8:09.60 | 3.000 | 原1秒采样位移11561 |
| 8 | 8:37.00–8:40.00 | 3.000 | 原1秒采样位移10419 |
| 5 | 9:32.30–9:34.87 | 2.567 | 原1秒采样位移0 |
| 9 | 9:40.90–9:43.90 | 3.000 | 原1秒采样位移15232 |
| 6 | 9:41.20–9:46.20 | 5.000 | 原1秒采样位移15259 |
| 0 | 9:53.97–9:56.97 | 3.000 | 原1秒采样位移7202 |
| 4 | 9:59.70–10:04.20 | 4.500 | 原1秒采样位移125；结束点右删失，不定落地 |
| 2 | 10:00.03–10:04.20 | 4.167 | 原1秒采样位移214；结束点右删失，不定落地 |
| 3 | 10:02.13–10:04.20 | 2.067 | 原1秒采样位移12391；before为尸体，按实际提交起点至后采样11；结束点右删失，不定落地 |

四次新LANE-RETURN均真实落下塔后、未在引导中受损中断；并非只下脚本命令。四次尚属一场，按重写规范至少两场/三次机会和阶段门槛仍未验收。20条全部TP含最后3条右删失；原审计若before是尸体不能直接用位移分成功失败。

| 停位类 | 英雄/时段 | 行为证据 |
|---|---|---|
| strict | 小 Y 0:38.27–0:50.27 | 位移0、兵447/敌730、射程资源采样0，680/680→680/680，输出{} |
| strict | 小 Y 3:20.27–3:30.27 | 位移0、兵982/敌1099、射程资源采样0，747/760→760/760，输出{} |
| strict | 龙骑 3:20.27–3:30.27 | 位移0、兵536/敌934、射程资源采样0，867/920→920/920，输出{'治疗': 47, '伤害': 288} |
| drift | 龙骑 1:49.27–2:00.27 | 位移302、兵917/敌1439、射程资源采样0，323/700→780/780，输出{'治疗': 514} |
| drift | 火枪 5:19.27–5:33.27 | 位移926、兵295/敌933、射程资源采样13，813/840→804/840，输出{'伤害': 90} |
| drift | 龙骑 9:11.27–9:24.27 | 位移293、兵1136/敌599、射程资源采样0，1134/1240→1240/1240，输出{} |

严格3段：小Y两段无输出候选，DK一段实际有喷火；漂移3段：DK恢复、火枪有Q输出、DK晚段无输出候选。无多人同时挂机样本。不得把所有表命中叫挂机，更不能没有安全可执行机会就周期清队列挪动。

## 原因与下轮顺序

`RECOVERY-ACTIVE-DAMAGE / R310 af2e4fe / 5次己方真实药效全13秒，无新增打断 / 同范围正常恢复保持；实际带对应伤害效果且药物合格的拒绝机会分母未证实，未宣称彻底验收。`

`LANING-RETURN-TP / R3102:28、4:31、6:07、8:06 / 候选→唯一物品提交4→引导4→下塔后实际落地4 / 一场已触发有实效；经济仍失败，不能把此项当全部根因。8:24有ready步行但no-safe-benefit，须核具体资格，不盲放远行或危险落点。`

`R296-LANE-SURVIVAL / R3102:12、4:13、5:50、7:39、7:58、9:37、9:39 / 7次下路死亡且前置退行真实兑现；同一危险承诺在多轮修复后仍失败 / 停止零碎血量阈值补丁，下一职责审查公开威胁的组合技能/持续效果与退出释放，不另写移动控制器。已证实代码每敌人预算取单个最佳技能，地狱火光环未进入生存预算、条件链接不直接预算；尚不能把每个缺项分别归因为每次死亡。需配对可见法力/技能等级/施法/自己的效果时长与首个可逃时点，构建真实输入反例后修复。`

`LANE-IDLE / R3100:38及3:20小Y、9:11DK / 无输出+无射程可补资源 / 原生目标/安全接近仍缺选择链；不与已正常喷火和恢复混算，不宣称本次返线已修复普通站位。`

本版第1局有效但数值不合格（0/1），尚未完成五局。先完成本局档案/索引与公开伤害/退出职责的证据审查，再决定下一局的可证伪改动。未经实战不能宣布下路改善。完整[轻量证据](evidence/9130005601.json)。


已滚动删除R307的21个旧录像/大型生成文件，约1018.71MiB；R308/R309/R310六份录像SHA复验通过，源码、测试、冻结版本、NPC基准、Git与轻量报告保留。


返线后的实际收兵回执：槽3 151.300秒引导完成→161.267秒首笔线兵金增加39（间隔9.97秒）；槽3 274.933秒引导完成→280.267秒首笔线兵金增加123（间隔5.33秒）；槽2 370.767秒引导完成→390.267秒首笔线兵金增加51（间隔19.50秒）；槽2 489.600秒引导完成→503.267秒首笔线兵金增加38（间隔13.67秒）。此为实际落地后收入关联，不能把所有随后金币或战绩全部归因TP。
