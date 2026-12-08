# R306 / XY-G06：9128521089（新客户端7014首局）

10分钟全队净资产+2642、上+1699/中+1878/下−935，下路普通线兵金+309，未过关。候选cfc7311的暗言观察器实际匹配到5次敌方跟身效果；下路3次死亡、TP交接与控制风险仍未解决。不能将这场上中恢复唯一归给暗言修复：启动时Steam已将客户端由7011更新到7014，本局单列新build。

## 加载、配置与结束

行为`cfc731129d577b0aa120481faf553c42fd641d3a`，开局文档`783e89abff6e7bef77528d7d52794b67b5a8957a`；7.42兼容分支、实际build7014/source11316987。本地主机、双困难、固定镜像火枪/龙骑/骷髅王/小Y/术士、十Bot，普通未分配观战，802×480有边框窗口，Steam启动。赛前76运行文件与冻结清单一致，天地星76文件除临时镜像选人外与原始哈希一致；十人选完即还原对手选人文件，结束恢复原bots联接、保留bots_example。

2026-12-09 00:02:26.050点击开始，00:03:41得到本局4倍/cheats=true/END/F11实际回执，前钟−87.8、随后−85.933；五英雄实际加载完整行为SHA。602.2秒触发F11，录像末钟10:03.27，USER/SourceTV完成，客户端保留。无Script Runtime Error。每段有界读日志连续跟踪，没有赛中持续截图。

## 三路5/10分钟

实际对位组：己下WK+小Y对敌龙骑+术士，己上反向，中路火枪；差值星奕−天地星。普通线兵金不含召唤物/野怪，英雄伤害只列相对路线组，跨组另存。

| 截点 | 路 | 净资产差 | 正补差 | 反补差 | 普通线兵金差 | 双向英雄伤害 星奕:天地星 |
|---|---|---:|---:|---:|---:|---:|
| 5:00.13 | 上 | +1288 | +6 | +2 | +404 | 3863:2052 |
| 5:00.13 | 中 | +957 | +14 | +7 | +592 | 1866:622 |
| 5:00.13 | 下 | -358 | +5 | +3 | +161 | 1713:3512 |
| 10:00.13 | 上 | +1699 | +6 | -4 | +295 | 9750:4006 |
| 10:00.13 | 中 | +1878 | +31 | +17 | +1407 | 4534:2376 |
| 10:00.13 | 下 | -935 | +6 | +5 | +309 | 5099:8837 |

5分钟全队9060:7173（+1887）、经验7969:6202（+1767）、正补69:44/反补23:11；10分钟15264:12622（+2642）、经验17681:14584（+3097）、正补144:101/反补53:35。PR终场击杀7:3、真实死亡4:8；无塔倒，主动截断不计胜负。

正式5/10分赏金分金包均3:3，双方每名英雄10分BountyGold均126。终场PR累计赏金3:4：敌队第四包到10:01.13才进入账本，不能倒填10分钟；水符2:0、强化符0:2（均按终场PR；未导出具体强化类型）。按亲手取符分组，己上1/中0/下2，敌上2/中0/下2为终场口径，分金仍属于全队。本局不是上一局赏金1:5的损失结构。

下路0–5伤害1713:3512、5–10为3386:5325，累计5099:8837；后五分钟仍少消耗1939。线兵差+161→+309（扩大148），资产−358→−935（恶化577）。10分钟收入桥：普通线兵+309、召唤物−10、击杀助攻−860、赏金0、死亡掉金−74、留存调整−300，合计−935，分类残差0。留存调整没有逐物品闭因，不能直接叫补给或TP浪费。

分到两人的资源很不均：WK15刀/724线兵金/2061资产，对位敌龙骑35刀/1464线兵金/3647资产；小Y38刀/1564线兵金/2913资产，对位敌术士12刀/515线兵金/2262资产。核心资产−1586、辅助+651。此可确认收益分布失衡；仅凭总刀不能证明小Y抢了WK本可取得的具体兵，还需逐兵当前动作/前摇和死亡离线反事实。

对照上一局R305（7011）全队+961、下−1023/线兵−170；本局+2642、下−935/线兵+309。R301/R302全队+3391/+2108后，风险重写R303/R304退到−740/−2264；R305撤下该重写后恢复。当前保留撤回决定，不把跨build波动当暗言单项因果；最好历史R297队伍+4604/下+1260仍保留轻量报告，原始录像已按滚动规范清理。

## 决策窗口（24项，不是24个独立bug）

| 游戏钟 | 观察与首个断点 | 结论/修复方向 |
|---|---|---|
| 0:00.13–0:01.13 | 双方各两次全队赏金分金到帐 | 有实际开局资源收益；不把0秒的no-task日志叫挂机 |
| 0:37.57→0:38.13 | WK距龙骑201.5，Q58及后续15/15；血720→684 | 短消耗入口兑现，保护尾刀与短距离边界 |
| 0:55.93–1:48.13 | 三次友方暗言给龙骑；预算均未算敌伤 | 正常治疗反例；没有恢复被撤下的全局风险重写 |
| 2:04.33–2:14.33 | WK新敌Word，2:04.47关联可能伤害并按真实效果到期 | 新输入链实际触发，不把可能归属说成确定敌目标 |
| 2:59.27–3:09.27 | WK敌Word被记录，3:02.73为261血/275预算，3:02.80提交短退；到期风险归零 | 跟身伤害账目有实效；提前撤退是否充分仍看整段追杀 |
| 3:09.47–3:10.43 | WK TP；3:10.40我方判unsafe，清空后短退，同刻TP效果移除，无敌控新增 | 已定位：无Word时退出仍使用完整3秒，不按剩余TP交接。不能据此保证继续TP一定能活 |
| 3:20.20 | 敌WK在己龙骑/术士、兵伤下真实死亡 | 上路确实制造收益；延迟死亡结算只计一次 |
| 3:23.13–3:35.13 | 己DK静止12秒，近兵663、无射程内资源采样，HP890→920 | 停位候选，未证明有安全可执行刀，不虚构补刀算法原因 |
| 3:32.53–3:49.33 | 小Y敌Word入账；3:38.23为183/255后短退，最终仍死，最后12秒野怪75 | 退出已执行但沿泉水方向遭额外环境伤害；没有可行安全替代路线证明，不能只继续改血量阈值 |
| 3:58.93–4:08.93 | WK新敌Word没关联施法，标unknown=true、可能金额0，到期清理 | 未观察到施法不能编造归属/DPS；保留未知，不算7次全部精确建模 |
| 3:24.93–3:33.63 | 火枪符1显式接近1593→26.3，拾取后又偏到64/117，仍有AVAILABLE | 位移已兑现；近距后退/覆盖仍需逐次拾取增量，不能再猜32/64阈值或仅凭提交判失败 |
| 4:16.00–4:19.00 | 小Y TP完整9822位移 | 正常引导反例，不能禁止所有回城/低血TP |
| 4:16.87、6:12.33、7:52.27 | 己火枪三次击杀敌火枪，后两次狙击；敌短TP均死亡 | 中路技能收益仍在，不把敌方当从不犯错 |
| 4:20.97–4:26.43 | WK从1558接近符3、15.9距拾取后释放，4:27.13全队第三包赏金入帐 | Rune接近→结算有效一例，不能推及所有符点 |
| 4:33.87–4:41.70 | 火枪第二段接近符1到20.5，随后偏108，终场实际水符2 | 后段状态/PR需关联，保留动作与位置，未闭因近距偏移 |
| 5:37.20–5:50.07 | WK敌Word入账，5:39.33为259/295开始短退；5:45.80进入自身延迟死亡效果，5:47.23仍提交TP，5:50.07死亡 | 已定位TP准入缺少自身有限生存状态，不能把剩2.8秒且已延迟死亡的形态当正常1血幸存者 |
| 6:10.00–6:20.00 | 小Y敌Word在6:10.13关联，到期后清除 | 第5个敌效果关联；来源目标不可读仍保留有据可能伤害 |
| 6:24.27–6:34.27 | 小Y第二个未观察施法的Word仅保留unknown，无金额，结束后TP | 正常未知边界；不能用录像全知标签补进Bot输入 |
| 6:35.10–6:38.10 | 小Y约62血TP完整10178位移 | 低血并非必然不能TP，修复必须保留这种可完成反例 |
| 6:47.13–7:03.13 | DK/术士漂移；术士有57伤害/174治疗，12个射程资源采样无普攻 | 术士漏普攻候选要逐兵核；有技能/治疗输出不称整段挂机 |
| 6:48.40→6:49.13 | WK第二次普通Lane Q72+29，随后朝后移动 | 本局2/2新入口选择有真实效果；小Y新入口0，旧英雄技能仍有输出 |
| 7:16.87–7:18.43、8:49.87–8:50.97 | WK/小Y TP都在我方unsafe→clear/move链路退出，无新增敌控 | 与3:10相同TP生命周期问题，不按英雄/分钟拆成三个bug |
| 7:56.63–8:08.80 | WK进攻模式462血/480预算开始退，后多次safe/unsafe切换，8:04.53进入延迟死亡效果 | 第二次真实死亡前已失败；风险范围、退出选择/交接仍不足，不能拿终末1血TP代替首个失败点 |
| 9:16.67–9:19.53；9:26.73；9:41.13–9:57.13 | 己术士TP被敌小Y妖术打断；己火枪遭敌DK/火枪/兵伤死亡；WK满血静止16秒、近兵516无射程目标 | 分别是非致命控制的TP风险遗漏、可见抓人退出窗口、原生等待候选；不能统称自身clear或挂机 |

## 暗言效果专项

录像对己方新增敌暗言7次，5次匹配到可见施法和自身新modifier（2:04.33、2:59.27、3:32.53、5:37.20、6:10.00），以possible-hostile保留预算，期间出现54/52等有据可能伤害，到期清除。另3:58.93和6:24.27两次没有关联施法，正确保留unknown、金额不编造。5次友方暗言全部未加入敌伤；4次known-friendly、一次possible-friendly仍保留不确定。不能称全部敌持续伤害、链接或进退模型都修好了。完整输入/预算片段见轻量证据wordEffectReview。

## 全部真实死亡

- 3:20.20 天地星 npc_dota_hero_skeleton_king：前12秒npc_dota_hero_warlock/warlock_fatal_bonds:164；npc_dota_hero_warlock/warlock_imp_explode:116；npc_dota_hero_warlock/dota_unknown:211；npc_dota_hero_dragon_knight/dragon_knight_dragon_tail:44；npc_dota_hero_warlock/warlock_shadow_word:160；npc_dota_creep_goodguys_melee/dota_unknown:59；npc_dota_creep_goodguys_ranged/dota_unknown:19；npc_dota_hero_dragon_knight/dragon_knight_breathe_fire:58；npc_dota_creep_goodguys_melee/skeleton_king_vampiric_spirit:7。最终归属skeleton_king_vampiric_spirit只记录一次真实死亡。
- 3:49.33 星奕 npc_dota_hero_shadow_shaman：前12秒npc_dota_hero_warlock/dota_unknown:101；npc_dota_hero_warlock/warlock_shadow_word:99；npc_dota_hero_dragon_knight/dragon_knight_wyrms_wrath:24；npc_dota_hero_dragon_knight/dota_unknown:91；npc_dota_neutral_forest_troll_berserker/dota_unknown:52；npc_dota_neutral_forest_troll_high_priest/dota_unknown:23；npc_dota_hero_dragon_knight/dragon_knight_dragon_tail:43。最终归属dota_unknown只记录一次真实死亡。
- 4:16.87 天地星 npc_dota_hero_sniper：前12秒npc_dota_hero_sniper/dota_unknown:332。最终归属dota_unknown只记录一次真实死亡。
- 4:52.67 天地星 npc_dota_hero_shadow_shaman：前12秒npc_dota_hero_warlock/warlock_fatal_bonds:83；npc_dota_hero_warlock/warlock_imp_explode:87；npc_dota_creep_goodguys_melee/dota_unknown:100；npc_dota_creep_goodguys_flagbearer/dota_unknown:74；npc_dota_hero_dragon_knight/dragon_knight_dragon_tail:43；npc_dota_hero_warlock/warlock_shadow_word:88；npc_dota_hero_dragon_knight/dragon_knight_wyrms_wrath:38；npc_dota_hero_dragon_knight/dota_unknown:228；npc_dota_creep_goodguys_ranged/dota_unknown:36；npc_dota_hero_warlock/dota_unknown:106。最终归属dragon_knight_wyrms_wrath只记录一次真实死亡。
- 5:50.07 星奕 npc_dota_hero_skeleton_king：前12秒npc_dota_hero_warlock/warlock_fatal_bonds:112；npc_dota_hero_warlock/warlock_shadow_word:152；npc_dota_hero_warlock/dota_unknown:97；npc_dota_hero_dragon_knight/dragon_knight_wyrms_wrath:16；npc_dota_hero_dragon_knight/dota_unknown:129；npc_dota_hero_warlock/skeleton_king_vampiric_spirit:8。最终归属skeleton_king_vampiric_spirit只记录一次真实死亡。
- 6:12.33 天地星 npc_dota_hero_sniper：前12秒npc_dota_hero_sniper/sniper_shrapnel:22；npc_dota_creep_goodguys_melee/dota_unknown:78；npc_dota_hero_sniper/dota_unknown:146；npc_dota_creep_goodguys_ranged/dota_unknown:30；npc_dota_hero_sniper/sniper_assassinate:120。最终归属sniper_assassinate只记录一次真实死亡。
- 7:52.27 天地星 npc_dota_hero_sniper：前12秒npc_dota_hero_sniper/sniper_shrapnel:22；npc_dota_hero_sniper/dota_unknown:156；npc_dota_hero_sniper/sniper_assassinate:113。最终归属sniper_assassinate只记录一次真实死亡。
- 8:08.80 星奕 npc_dota_hero_skeleton_king：前12秒npc_dota_creep_badguys_ranged/dota_unknown:11；npc_dota_creep_badguys_melee/dota_unknown:13；npc_dota_hero_dragon_knight/dragon_knight_wyrms_wrath:32；npc_dota_hero_dragon_knight/dota_unknown:215；npc_dota_hero_warlock/warlock_fatal_bonds:15；npc_dota_hero_dragon_knight/dragon_knight_breathe_fire:173；npc_dota_hero_dragon_knight/dragon_knight_dragon_tail:44；npc_dota_hero_warlock/warlock_imp_explode:29；npc_dota_hero_dragon_knight/skeleton_king_vampiric_spirit:23。最终归属skeleton_king_vampiric_spirit只记录一次真实死亡。
- 8:53.53 天地星 npc_dota_hero_skeleton_king：前12秒npc_dota_hero_warlock/warlock_shadow_word:210；npc_dota_creep_goodguys_melee/dota_unknown:11；npc_dota_hero_warlock/dota_unknown:83；npc_dota_creep_goodguys_flagbearer/dota_unknown:12；npc_dota_hero_warlock/skeleton_king_vampiric_spirit:190。最终归属skeleton_king_vampiric_spirit只记录一次真实死亡。
- 9:21.47 天地星 npc_dota_hero_warlock：前12秒npc_dota_hero_skeleton_king/skeleton_king_hellfire_blast:154；npc_dota_hero_skeleton_king/dota_unknown:341；npc_dota_shadow_shaman_ward_1/dota_unknown:357。最终归属dota_unknown只记录一次真实死亡。
- 9:26.73 星奕 npc_dota_hero_sniper：前12秒npc_dota_hero_sniper/sniper_shrapnel:44；npc_dota_creep_badguys_ranged/dota_unknown:45；npc_dota_creep_badguys_flagbearer/dota_unknown:40；npc_dota_creep_badguys_melee/dota_unknown:38；npc_dota_hero_dragon_knight/dragon_knight_breathe_fire:169；npc_dota_hero_dragon_knight/dragon_knight_dragon_tail:42；npc_dota_hero_dragon_knight/dragon_knight_wyrms_wrath:14；npc_dota_hero_dragon_knight/dota_unknown:113；npc_dota_hero_dragon_knight/dragon_knight_elder_dragon_form:36；npc_dota_hero_sniper/sniper_assassinate:255。最终归属dota_unknown只记录一次真实死亡。
- 9:28.40 天地星 npc_dota_hero_shadow_shaman：前12秒npc_dota_hero_dragon_knight/dragon_knight_breathe_fire:168；npc_dota_hero_warlock/dota_unknown:168；npc_dota_hero_dragon_knight/dragon_knight_dragon_tail:42；npc_dota_hero_dragon_knight/dragon_knight_wyrms_wrath:21；npc_dota_hero_dragon_knight/dota_unknown:200。最终归属dota_unknown只记录一次真实死亡。

12次真实死亡，己WK2/小Y1/火枪1、己DK/术士0；敌WK2/小Y2/火枪3/术士1、敌DK0。己WK两次终末均有自己的延迟死亡modifier，最终被动名不代替前面伤害链。

## 全部停位候选

- strict 龙骑 3:23.13–3:35.13：疑似施法，归属不明；位移0，波663/敌2333、射程资源采样0，890/920→920/920，输出{}。
- strict 小 Y 6:40.13–6:50.13：泉区（治疗／复活待命）；位移0，波9945/敌11589、射程资源采样0，181/860→792/860，输出{'治疗': 114}。
- strict 龙骑 7:19.13–7:29.13：停位但确认用技能／道具；位移0，波635/敌942、射程资源采样0，1240/1240→1240/1240，输出{'治疗': 18}。
- strict 骷髅王 9:41.13–9:57.13：原地等待／无近目标；位移0，波516/敌2153、射程资源采样0，1070/1070→1070/1070，输出{}。
- drift 龙骑 6:47.13–7:02.13：原地等待／无近目标；位移451，波508/敌1119、射程资源采样0，931/980→980/980，输出{}。
- drift 术士 6:49.13–7:03.13：射程内资源，未普攻；位移312，波357/敌1268、射程资源采样12，687/800→733/800，输出{'伤害': 57, '治疗': 174}。

严格4、漂移2，共6段，无同时多人长静止。小Y泉水段明确回血；DK7:19段有喷火动作，术士漂移段有伤害/治疗。其余保留为待查，不凭几何距离判安全可补。

## 全部TP

| 槽位（0–4己方） | 起止 | 秒 | 位移 | 结论 |
|---|---|---:|---:|---|
| 2 | 3:09.47–3:10.43 | 0.967 | 266 | 自身退出clear/move链路 |
| 8 | 3:26.20–3:29.20 | 3.000 | 9629 | 完整大位移 |
| 5 | 4:14.37–4:16.87 | 2.500 | 40 | 未落地；与随后死亡/控制复核 |
| 3 | 4:16.00–4:19.00 | 3.000 | 9822 | 完整大位移 |
| 8 | 4:48.70–4:51.47 | 2.767 | 129 | 未落地；与随后死亡/控制复核 |
| 2 | 5:47.30–5:50.10 | 2.800 | 37 | 自身延迟死亡到期 |
| 7 | 6:08.63–6:11.63 | 3.000 | 12639 | 完整大位移 |
| 5 | 6:10.00–6:12.37 | 2.367 | 228 | 未落地；与随后死亡/控制复核 |
| 3 | 6:35.10–6:38.10 | 3.000 | 10178 | 完整大位移 |
| 2 | 7:16.87–7:18.43 | 1.567 | 317 | 自身退出clear/move链路 |
| 5 | 7:49.83–7:52.30 | 2.467 | 198 | 未落地；与随后死亡/控制复核 |
| 7 | 8:47.33–8:50.33 | 3.000 | 11348 | 完整大位移 |
| 3 | 8:49.87–8:50.97 | 1.100 | 416 | 自身退出clear/move链路 |
| 6 | 9:07.80–9:10.80 | 3.000 | 7579 | 完整大位移 |
| 4 | 9:16.67–9:19.53 | 2.867 | 152 | 敌小Y妖术打断 |
| 9 | 9:19.80–9:21.50 | 1.700 | 186 | 未落地；与随后死亡/控制复核 |
| 8 | 9:27.57–9:28.43 | 0.867 | 108 | 未落地；与随后死亡/控制复核 |

17次中6次完整大位移、11次未落地，无EOF截尾。不能按duration>=2.8就当落地：WK5:47这次持续2.8秒但37位移后死亡。己方3次主动取消、1次有限生存形态到期、1次被敌Hex、2次完整小Y TP；所有己方TP均已分类。敌方8:47 WK虽48血仍完整落地，保留正常对照。

## 代码首断点与下一步

`TP-LIFECYCLE / 准入与引导交接 / R306cfc7311、3:10/7:18/8:50重复 / 3次自身clear取消、1次延迟死亡到期、1次敌Hex打断 / J.ShouldDisengageLane仅Word+teleporting时缩短窗口，普通TP仍完整3秒；TeamRoam紧接clear；TP准入只看伤害unsafe，遗漏有限生存和非致命控制 / 既往R302有取消/晚TP问题，已修后仍失效 / 冻结该职责局部阈值补丁，按最小完整TP准入→保留→危险取消契约重写并补可完成TP反例；不恢复撤下的全局连招/退出模型，不另建移动器。`

`WORD-EFFECT / 可见施法到自身持续效果账目 / R306cfc7311 / 7个敌新效果中5个观察匹配、2个未知；5友方均0敌伤；无运行错误 / 已观察输入链得到实战支持，整体避战与经济未验收 / 保留窄观察器，未观察效果不得读取隐藏施法者补值。`

Rune远距接近已有真实位移和WK入账；火枪近点移动与拾取兑现仍未逐次闭合，不再盲改距离阈值。上中领先而下核心资源弱，后续需把主动进场、退出、辅助保护和逐兵收取串起来，不能以全队+2642冒充下路成功。

本行为/新build窗口1/5、通过0局，未达稳定目标；TP职责审查修复前不重复开同版碰运气。下一候选若改变行为，重新累计五局。完整[轻量证据](evidence/9128521089.json)，本局录像和大型导出按最近三局滚动保留。

归档后按既有授权清理R303旧录像/大型导出21份、约1032.27MiB；保留R304/R305/R306六份原始录像副本并重新校验SHA，源码、回归、冻结脚本、NPC资料和轻量报告保留。
