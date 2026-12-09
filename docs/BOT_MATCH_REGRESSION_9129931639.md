# R309 / XY-G09：9129931639

正式10分钟：全队净资产+2056、下路+86、下路普通线兵金+322，三项数值均正。只有本候选首场，且新盟友大药条件暴露地狱火灼烧遗漏，整体尚未验收，下一局先修恢复准入，不因经济正数跳过明确回归。

## 版本、实际配置和截点

行为c96a253217529072af8bfd88df19e11dbde15aca，开局文档f230315b787b3e2f9db591d6fb799aca4eed289d。Steam启动，实际build7016/source11322021（Steam启动前由7014更新），7.42兼容分支、本地主机、双困难、十Bot，固定镜像火枪/龙骑/WK/小Y/术士；普通未分配观战、双方教练席为空，802×480有边框。76冻结运行源与清单一致；对手1627071163的76原始文件哈希不变，只临时固定选人，十人选齐后还原；赛后恢复原bots联接，bots_example保留。暂停后两次未开赛的接管恢复尝试均无比赛ID，不计入局数。

2026-12-09 19:14:06.348点击开始；19:15:51新BEGIN/host_timescale4/sv_cheatstrue/END与F11=disconnect实际回读，前钟−53.8、后−51.933。五实际完整行为SHA、defaultItem=false/hook=function/LuaComplement=function均正确。资源探针仅每2秒读取自身TP/大药就绪、冷却、张数、血蓝及可见聚焦小兵owner；未发动作，冻结覆盖哈希在plan。普通线兵实际owner=-1，关键API没有运行报错。游戏时钟602.133触发F11，USER和SourceTV完成；录像末点10:03.73，客户端保留。赛中读取日志计时，没有持续截图。

当前7016 items.txt再次CRC核对，SHA仍7ee050c97496e801c50d28b18b327c9d079fa910972c1e74e8d3dbcc6ca04499，自身30×13=390恢复量没有随这次build变化。R308/7014只作历史固定阵容参照，不能把全部经济变化归因c96a253。最好历史R297/ec4dc84/7011保留轻量证据，不混进本版样本。

## 三路5/10分钟

星奕−天地星；上路己DK/术士对敌WK/小Y，下路反向，中路火枪。普通线兵金不含召唤物和野怪。

| 截点 | 路 | 净资产差 | 正补差 | 反补差 | 普通线兵金差 | 双向英雄伤害 星奕:天地星 |
|---|---|---:|---:|---:|---:|---:|
| 5:00.80 | 上 | +329 | +1 | -2 | +141 | 2804:1790 |
| 5:00.80 | 中 | +586 | +6 | +0 | +219 | 1632:989 |
| 5:00.80 | 下 | -209 | +8 | +8 | +376 | 3034:3183 |
| 10:00.80 | 上 | +1339 | +20 | +9 | +779 | 7088:5042 |
| 10:00.80 | 中 | +631 | +18 | +1 | +803 | 4083:3152 |
| 10:00.80 | 下 | +86 | +1 | +8 | +322 | 7021:8083 |

5分资产8105:7399（+706）、经验7391:6608（+783）、正补63:48/反补21:15、赏金2:3；10分资产14296:12240（+2056）、经验16338:14465（+1873）、正补140:101/反补58:40、赏金4:4。终场击杀4:3、真实死亡3:4，无塔倒；水符0:1、强化0:2，强化类型未导出，不声称每个都是双倍/加速的必控机会。己方亲手赏金WK3、术士1，其余0；对手WK1、小Y2、术士1，中路0；分金不等于亲手拾取。

下路+86的闭合来源：普通线兵+322、召唤物−5、击杀助攻−33、信使收入−100、赏金0、死亡掉金相对少22、资产留存调整−120。全队信使收入−250，补入独立CourierGold字段后分类残差0，未改任何正式截点或净资产结果；不能叫补刀漏钱。留存调整未逐物品闭因。

己WK13/5刀、2272资产，小Y33/16刀、3062资产；敌DK23/4刀、2558资产，术士22/9刀、2690资产。仍有辅助集中收刀和核心两次死亡；不凭数量直接称抢刀，需逐兵确认核心当时机会。上路正补+20、中路+18，是本局主要线兵优势，不能只靠下路+86就认为已经稳定。

## 决策窗口（24项，不是24个独立bug）

| 游戏钟 | 观察与首个失败点/正常反例 | 结论与方向 |
|---|---|---|
| 0:00.53→0:00.80 | WK在符3距57.3提交，个人符计数0→1 | 有动作和实际结算；不是提交即成功 |
| 0:57.07–1:10.07 | 敌DK136血大药持续13秒至720血 | 敌方重消耗后仍可线上恢复，英雄伤害高不自动等于逼退 |
| 1:23.53→1:23.93 | 小Y普通Lane Q距523.4、蓝409，实际命中DK91伤 | 新普通消耗入口真实生效一例，不能由本场两次接受推出全部机会已覆盖 |
| 1:38、2:52–2:54 | DK资源探针记录缺血396/402、有药且部分表面条件满足，但未在这些点用药 | 仍缺同帧全部伤害/队列输入；候选样本不是已证实漏用 |
| 1:49.80–2:00.80 | WK在(6085,−3265)静止11秒，无输出，原生Lane/ActionIdle；附近兵604、射程资源采样0 | Rune日志明确no-task，不能再归为控符占用；安全接近路径/引擎为何无目标未闭因 |
| 3:01.60–3:05.87 | WK118血用药，仅4.2秒效果，118→283后被打断 | 须区分新出现敌方伤害与起手已存在威胁；本次不能算完整有效恢复 |
| 3:17.13 | WK暗言、术士普攻与少量野怪后延迟死亡结算 | 前段退出和敌方连续追击仍需查，最终被动名不是全部死因 |
| 3:28–3:44 | WK本机实际满血蓝、TP ready/CD0、2张，LANING步行距泉0→4402，后继续返线至4:15附近 | 首次补齐可用性证据；通用TP缺普通LANING返线动机是代码缺口，安全目的地/波收益仍须资格核验 |
| 4:16.33 | 敌火枪被己火枪持续普攻487等击杀 | 中路压制有实际断线收益，不能只看伤害总量；本场43:25刀 |
| 4:39.77→4:40.47 | WK普通Lane Q距380.1，实际72+29伤，蓝339→229 | 有真实动作效果，保护不追远与补刀仍继续审 |
| 5:34–5:44 | 火枪多个资源表面候选未立即用药，之后6:00才贴药 | 所有视野/持续伤害输入未齐，不能将探针候选计作全部安全机会 |
| 5:50.07–6:03.13 | 满血DK给术士贴药，实际13秒效果、术士579→800 | 新195盟友缺血条件放行的正常恢复；HP差含自然恢复，不全归大药 |
| 5:59.07 | WK被喷火、暗言/链接、龙尾、普攻和小鬼爆炸组合击杀 | 共用三秒预算并非完整连招/退出决策，记录实际伤害与首次准入，不再改TP阈值冒充修复 |
| 6:00.03–6:13.07 | 火枪114血实际大药持续13秒至655 | 正常恢复保留，但没有证明自身更早恢复已稳定改善 |
| 6:14–6:28 | WK再一次满血蓝、TP ready/CD0、3张，LANING步行泉0→4051，约7:00才到下线 | 第二段真实返线可用性缺口，不能再用“只有库存、不知冷却”解释 |
| 6:29.80–6:32.87 | 小Y101血Lua TP完整8272位移 | 有提交、引导、落地闭合，低血可安全TP反例应保留 |
| 6:33.80–6:45.80 | 小Y泉区169→811，有治疗输出 | 恢复而非挂机；之后刚用过TP，不把步行一律叫可TP未用 |
| 7:27.80–7:37.80 | 火枪漂移但有榴霰弹408伤、治疗4 | 有效技能输出反例，不能按无普攻叫十秒挂机 |
| 7:57.53 | 敌DK被下塔226、己小Y与WK连招击杀 | 已转化一波防守击杀；不能只查补刀，保留塔和队友配合收益 |
| 8:03.07–8:06.20 | WK Lua TP落地；火枪同钟起TP，8:05.87死于233狙击和此前散弹 | 己3次TP全有Lua回执；火枪需查可见施法/弹道首次入预算时点，不自动归因自我取消 |
| 8:43.90–8:47.80 | WK距符53.9反复近距拾取，个人计数于8:44.80和8:47.80各+1 | 实际拿到两颗，重复日志不能误判为同一符卡住，不改近距阈值 |
| 8:37.60、9:51.80 | 敌WK死于上路连招；敌术士死于下路蛇棒447等伤害 | 三路都有实际交战成果，稳定性与死亡代价分别核算 |
| 9:16.80–9:26.80 | WK满血小范围漂移、无输出，兵434/敌1034、无射程资源采样 | 仍为普通Lane停位候选，缺安全可执行目标与选择链，未宣称已修 |
| 9:55.20–9:55.73 | 小Y给WK贴药；起手前已有地狱火灼烧/火焰之拳，风险break0/chip51，药约0.47秒被下一次灼烧打断 | 新195门允许缺血222的盟友用药，旧550不会；minion风险仅算聚焦普攻、遗漏持续灼烧，明确新恢复回归，修复后再开 |

## 全部死亡、停位、TP及离线代价

- 3:17.13 星奕 npc_dota_hero_skeleton_king：前12秒npc_dota_hero_warlock/warlock_shadow_word:172；npc_dota_hero_warlock/dota_unknown:197；npc_dota_neutral_froglet/dota_unknown:4；npc_dota_hero_warlock/skeleton_king_vampiric_spirit:3；最后skeleton_king_vampiric_spirit只算一次死亡。
- 4:16.33 天地星 npc_dota_hero_sniper：前12秒npc_dota_hero_sniper/dota_unknown:487；npc_dota_creep_goodguys_ranged/dota_unknown:22；npc_dota_hero_sniper/sniper_shrapnel:22；npc_dota_creep_goodguys_melee/dota_unknown:9；最后dota_unknown只算一次死亡。
- 5:59.07 星奕 npc_dota_hero_skeleton_king：前12秒npc_dota_hero_dragon_knight/dragon_knight_breathe_fire:116；npc_dota_hero_warlock/warlock_shadow_word:60；npc_dota_hero_warlock/warlock_fatal_bonds:76；npc_dota_hero_warlock/dota_unknown:152；npc_dota_creep_badguys_ranged/dota_unknown:31；npc_dota_hero_dragon_knight/dragon_knight_dragon_tail:44；npc_dota_hero_warlock/warlock_imp_explode:58；npc_dota_hero_dragon_knight/dragon_knight_wyrms_wrath:24；npc_dota_hero_dragon_knight/dota_unknown:158；npc_dota_hero_dragon_knight/skeleton_king_vampiric_spirit:4；最后skeleton_king_vampiric_spirit只算一次死亡。
- 7:57.53 天地星 npc_dota_hero_dragon_knight：前12秒npc_dota_hero_shadow_shaman/shadow_shaman_shackles:12；npc_dota_creep_goodguys_melee/dota_unknown:12；npc_dota_goodguys_tower1_bot/dota_unknown:226；npc_dota_creep_goodguys_flagbearer/dota_unknown:19；npc_dota_hero_shadow_shaman/dota_unknown:184；npc_dota_hero_shadow_shaman/shadow_shaman_ether_shock:183；npc_dota_hero_skeleton_king/dota_unknown:123；npc_dota_creep_goodguys_ranged/dota_unknown:7；npc_dota_hero_skeleton_king/skeleton_king_hellfire_blast:157；最后skeleton_king_hellfire_blast只算一次死亡。
- 8:05.87 星奕 npc_dota_hero_sniper：前12秒npc_dota_creep_badguys_melee/dota_unknown:19；npc_dota_hero_sniper/sniper_shrapnel:229；npc_dota_hero_sniper/sniper_assassinate:233；最后sniper_assassinate只算一次死亡。
- 8:37.60 天地星 npc_dota_hero_skeleton_king：前12秒npc_dota_hero_warlock/warlock_fatal_bonds:97；npc_dota_hero_warlock/dota_unknown:138；npc_dota_hero_dragon_knight/dragon_knight_dragon_tail:44；npc_dota_hero_warlock/warlock_imp_explode:29；npc_dota_hero_dragon_knight/dragon_knight_wyrms_wrath:16；npc_dota_hero_dragon_knight/dota_unknown:98；npc_dota_hero_warlock/skeleton_king_vampiric_spirit:6；最后skeleton_king_vampiric_spirit只算一次死亡。
- 9:51.80 天地星 npc_dota_hero_warlock：前12秒npc_dota_hero_skeleton_king/skeleton_king_hellfire_blast:154；npc_dota_shadow_shaman_ward_1/dota_unknown:447；npc_dota_hero_shadow_shaman/shadow_shaman_ether_shock:178；npc_dota_creep_goodguys_melee/dota_unknown:28；npc_dota_hero_skeleton_king/dota_unknown:109；npc_dota_hero_shadow_shaman/dota_unknown:148；npc_dota_creep_goodguys_ranged/dota_unknown:22；最后dota_unknown只算一次死亡。
- 己槽2死亡3:17.13→首个正血录像采样3:28.80；具体TP就绪以资源探针为准。
- 己槽2死亡5:59.07→首个正血录像采样6:13.80；具体TP就绪以资源探针为准。
- 己槽0死亡8:05.87→首个正血录像采样8:34.80；具体TP就绪以资源探针为准。
- 己槽0泉区采样：8:34.80–8:35.80，共约1.0秒；与死亡/返线不重复相加。
- 己槽2泉区采样：3:28.80–3:29.80、6:13.80–6:14.80、8:06.80–8:22.80，共约18.0秒；与死亡/返线不重复相加。
- 己槽3泉区采样：6:33.80–6:49.80，共约16.0秒；与死亡/返线不重复相加。
- 信使死亡9:55.80：npc_dota_hero_dragon_knight→队2 npc_dota_courier；对应全队独立信使收入差−250。

| 停位类 | 英雄/时段 | 证据 |
|---|---|---|
| strict | 骷髅王 1:49.80–2:00.80 | 近敌，未普攻；位移0、兵604/敌691、射程采样0，604/740→640/740，输出{} |
| strict | 小 Y 6:33.80–6:45.80 | 泉区（治疗／复活待命）；位移0、兵9213/敌9545、射程采样0，169/860→811/860，输出{'治疗': 366} |
| strict | 骷髅王 8:06.80–8:18.80 | 泉区（治疗／复活待命）；位移0、兵8251/敌8949、射程采样0，229/1010→896/1010，输出{} |
| drift | 骷髅王 4:30.80–4:43.80 | 停位但确认用技能／道具；位移1132、兵62/敌285、射程采样3，911/930→887/930，输出{'治疗': 24, '伤害': 130} |
| drift | 火枪 7:27.80–7:37.80 | 停位但确认用技能／道具；位移938、兵312/敌941、射程采样11，509/920→547/920，输出{'治疗': 4, '伤害': 408} |
| drift | 骷髅王 9:16.80–9:26.80 | 近敌，未普攻；位移181、兵434/敌1034、射程采样0，1010/1010→1010/1010，输出{} |

严格3段中两段泉水恢复、一段普通Lane无输出；漂移3段中两段有输出、一段WK无输出。无多人同时长停。

| TP槽位（0–4己方） | 起止 | 秒 | 实位移 |
|---|---|---:|---:|
| 7 | 4:27.00–4:30.00 | 3.000 | 11713 |
| 8 | 5:16.37–5:19.37 | 3.000 | 10971 |
| 5 | 5:52.27–5:55.27 | 3.000 | 8299 |
| 3 | 6:29.87–6:32.87 | 3.000 | 8272 |
| 7 | 7:06.33–7:08.13 | 1.800 | 154 |
| 8 | 7:48.57–7:49.10 | 0.533 | 241 |
| 2 | 8:03.20–8:06.20 | 3.000 | 13133 |
| 0 | 8:03.23–8:05.87 | 2.633 | 10 |
| 6 | 8:39.87–8:42.87 | 3.000 | 12224 |
| 5 | 9:06.33–9:08.70 | 2.367 | 161 |
| 8 | 9:13.00–9:16.00 | 3.000 | 11202 |

11次TP：7次大位移、4次未落地，无EOF；己3次均有Lua提交（WK/小Y落地、火枪死亡中止），不能把敌方短TP全叫自身取消或被控。所有因果以实际可见状态、施法与效果事件联结，不单凭画面判哪条代码触发。

## 首断点和下一步

`RECOVERY-BREAK-SOURCE / R3099:55.20..9:55.73 c96a253 / 已有玩家地狱火持续伤害→恢复预算break0/chip51→盟友大药真实提交→0.47秒打断 / 共享minion输入只统计聚焦普攻，持续伤害遗漏；新盟友195条件让该例出现 / 已定位回归，下一局前修最小完整恢复否决，不重调全局伤害秒数。`

`LANE-RETURN / R3093:28..3:44、6:14..6:28 / 本机ready/CD0/2和3张、满血蓝、LANING且实位远离泉水 / 通用TP无普通LANING动机；相较R308首次取得真正可用性证据 / 候选可用已证实，尚需安全落点、真实兵线和回线收益资格，不写第二个移动控制器。`

`LANE-IDLE / R3091:49.8..2:00.8 / 原生Lane/Idle、无Rune任务、无输出、近兵但不在射程 / 已排除本场Rune占用，原生目标/安全可达缺失原因未闭因 / 不用无证据的周期挪动兜底冒充修复。`

本候选经济数值1/1达标，整体未通过、尚非稳定；先修恢复回归后重新累计新行为五局，保持同样至少四局下路线兵金/下路资产/全队资产均正，上中不明显退化。完整[轻量证据](evidence/9129931639.json)。本局报告、证据、索引完成后再推进下一局。


录像保留：已删除R306的20个旧录像/大型生成文件，约1022.41MiB；R307/R308/R309六份录像SHA复验通过，源码、回归、冻结版本、NPC基准和轻量报告保留。
