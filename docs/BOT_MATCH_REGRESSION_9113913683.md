# 第188局：控制核验失败提前中止，保留移动执行边界证据（9113913683）

**不完整诊断，不计胜负或稳定样本。** 本局未可靠读回4倍速当前值，却在排查时推进过号角；原生F10在控制台仍开时尝试后没有USER回执，最终按用户“不能就重启”授权，从客户端电源按钮确认退出。09:27:27为NETWORK_DISCONNECT_EXITING和精确SourceTV完成，09:27:28 Source2Shutdown，不写成成功F10截止。专用末220.333、engine末221.77，缺5/10分钟，不能将它们补成0或把[0,221秒]叫完整0–5分钟。

最后实际共同帧**3:40.67/t11850**资产5573:6524（−951）、经验4548:5152（−604）、正补32:40、反补7:20，仅描述该帧，不作10分钟验收。全部实际英雄raw/计分阵亡均0，具体复核见附录。稳定15分钟批次仍未开始。

## 版本、加载、控制与完整性

- 约09:24本地主机私人十Bot镜像、双困难，天辉OHA对夜魇固定搭配1627071163；7.42/build6999/Source11286306、Nov30客户端。天辉左教练及十个空玩家席、房间cheats/fill、双困难/双方脚本在UI核；十Bot实际选人及回放互证。API **0WK/1SN/2DK/3SS/4WL**，敌5SN/6DK/7WK/8SS/9WL，与R187不同。SN中，己DK/WL上对敌WK/SS、己WK/SS下对敌DK/WL；FretBots/Buff关闭、全屏、不改分辨率、不微操。
- 实载代码 **6a009c3322ceb3dfcf0dc64cfbc2b791bf496446**，预登记b7e469e不是Bot版本；策略仍基于0988797，只加只读执行观测。新module156/真实consumer29及相邻回归、两独审通过。首clean412语法绿但新test固定LF marker遇归档CRLF失败，字节证实后仅读入正规化且保全部断言；全新clean25258 exit0，Lua5.1全套/412语法/diff通过，434代码测试配置文件与冻结树归一化逐一一致。不构建、排除他人术士和参数测试两份修改。
- 冻结`oha-r188-6a009c3/bots`、314 Bot清单 **6EF830AABD52095A43DC590B2ADEFBBE48C6EE2485BA8896C0449C75A4E140D1**，配置 **6E7720E2C0B9D0F1F2368BF0F8DB7B765B9A7AEC4CCC14198BA48C4196BFA375**，对手 **054DDEC22DD85B8695B088A7A1B0D5ECD46C6F82C32DCECF21E43EBBD3C2D23B**，选人覆盖 **E876AE2152B0BAE5228951E8E21A63DBB00810EC89737DF04A79ACB528A1E911**。本局控制排查期间未及时在十选后恢复selector，实际在退出归档stage finish统一恢复；不倒填已及时恢复。赛后联接/配置/工坊选人restored，bots_example保留。
- 原生粘贴设置sv_cheats1/host_timescale4/F10disconnect，raw09:25:27有F10绑定；help输出未可靠辨读，未获sv_cheats值。输入/显示未对齐的具体原因未唯一确认，不将设置、画面或墙钟加速冒作数值读回。F10尝试在console开着时未执行USER；后续用原生power/Yes退出，不能将QUIT包装成F10成功。**未遵守未核值先停的赛前承诺**，如实排除本局，后续必须先可靠核值。输入详单`temp_build/r188-client-input-overrides.json`。
- 旧客户端已确认退出，再通过Steam启动，新窗口7603620实际出现并成功绑定；全屏大厅已核可操作，F10重新明确输入unbind并查询可见空绑定、console关闭、客户端保留。没有改变分辨率；重启后的大厅恢复不等于局内CVar问题已经解决。后续中止先关闭console再使用已核热键或直接UI，不在有焦点的console里假定热键已经执行。
- 号角独立为**raw185.63335/t5230**；actions末221.53335、events/units等末钟分源见附录，绝不用R187185.70001当原点。5/10均missing，cutoff工具实际exit1/ConfirmedTenBots/两目标无完整共同帧；不当完整胜负或稳定局，也不把部分源钱上界作领先结论。
- 录像`temp_build/abort-r188-9113913683.dem` SHA256 **7C3D5D40F6F90AC68C8FC68A97215D98718178A683AB02187FAED1048873D10C**；日志`temp_build/console.9113913683.r188.log` SHA256 **2F9927A1C7AC5D5EA4D8511BA716B05B32743D7325953B0D47240BE9CF9B7FC1**。原demo`auto-20261202-0924-start-410283413.dem`，完整导出`C:\Users\41028\AppData\Local\Temp\oha-round36-preflight\review-r188-9113913683`。本局专用归档仅在输入授权+EXITING+Shutdown+精确Completed成立后接受client quit，不修改其它局USER守门。
- 首个归档helper的PowerShell换行语法被AST检查拒绝，尚未启动解析；纠正后58337的Java/XP/库存全部WaitForExit0，报告阶段因明确缺5/10返回1而退出。仅恢复当前报告阶段，保留failed-first记录、严格识别已知缺截点原因、不重跑Java；resume exit0、EXPORTS_COMPLETE=true/incompleteMatch=true/javaRerun=false后才读取完整导出。sourceGoldConserved=true仅为已观察流守恒，不是完整5/10收益。

## 最后共同帧与实际已观察贡献

下表资产/XP/正反补只取3:40.67共同帧；普通13及本人伤害/AA为实际已观察事件流（约0至3:41.53），二者末钟不同。没有完整0–5/5–10分账。

| 英雄 | 己最后共同帧资产/XP/LH/DN | 敌同英雄 | 普通13已观察己:敌 | 本人英雄伤害己:敌 | 本人英雄AA命中己:敌 |
|---|---|---|---:|---:|---:|
| 龙骑 | 1257/801/10/0 | 1233/758/5/5 | 385:191 | 445:0 | 1:0 |
| 术士 | 911/773/1/1 | 1167/757/4/3 | 39:155 | 1039:735 | 1:15 |
| 骷髅王 | 977/799/3/1 | 1292/1006/9/3 | 186:340 | 569:756 | 6:3 |
| 小Y | 1115/716/6/3 | 1103/823/4/2 | 288:148 | 203:741 | 2:3 |
| 火枪 | 1313/1459/12/2 | 1729/1808/18/7 | 511:777 | 839:862 | 8:12 |

本人伤害不并独立召唤物，伤害持续、反补、HEAL/泉水恢复需与停位候选并核；0英雄AA不能说没有Attack命令。源工具虽保留0–5/5–10字段名，本局只有第一段的提前截断观察，第二段完全未观察，禁止当0收益。完整源/unknown守恒保留原JSON，不将收金地点冒作兵源。

前局R18710分−2881/XP−27（四边路−3985/−1523，上路源确定亏/下路未知），较好R18010分−270/XP+121且上路领先/下路仍亏，只能作既往背景。本局缺同档截点且CVar缺证，不能把3:40数据同其10分作改善比较，也不能凭这次观察SHA宣告策略修复。

## 实际执行观测的判断边界

新日志已经进入实际执行链，但“actual Move后IDLE”包括正常到点和真实重审取消；权威票nil常是动作已结束后的清理，不等于它取消了Move。必须以同actor/id/callSeq的真实entry/exit定位，再对照实际位移/释放/金币；只有回调之间变化时保持未知，不能据此断言引擎故障或再调距离门。完整首例、正常反例、最小后续责任见下附执行审计。

本局只产生诊断证据，不验收新导航/全部生产者，也不自动重试、换Move API或放松危险。先完成当前归档推送，再按具体证据决定修复或有明确区分假设的重复验证。


## 附录：早段决策窗口、全部停位与死亡

# R188 9113913683：中止局有限窗口与全停位/死亡审计

- 行为`6a009c3`；本局控制读回失败，原生QUIT结束后重启客户端。此操作元数据以root记录为准；本附件不操作客户端、不改生产/正式docs、不跑Java。
- 独立GAME_STATE5 raw`185.63335`/tick`5230`；API **0WK/1SN/2DK/3SS/4WL**，敌5SN/6DK/7WK/8SS/9WL。导出末钟`{"actions": 221.53334999999998, "events": 221.56664999999998, "units": 221.66666666666666, "state": 221.66666666666666}`。
- **只有0至3:41.533实测，完整5/10快照缺失，incomplete/comparable=false，不计胜负与稳定领先。** 源脚本0–5标签只能当partial observed；5–10为unobserved，绝不是0收入。
- 14定时窗口含决策缺口与正常反例，不是14独立bug。完整whole-match-idle母集4条(strict1/drift3/short0)均零本人DAMAGE，但含真实导航/恢复和窗外反补/尾刀；全actions、HEAL、友军DAMAGE、控制及资源原行存JSON。
- 全actual actions英雄raw DEATH0、所有PlayerResource计分增量0；没有未计分复活raw。预horn两队WK被动reincarnation_scepter各1个ADD另保留，不叫实战复活。

## 首个断点与正常反证

1. **2→1不自动等于Move被某回调清掉**：WK id35 40.63 registered，40.77 AbilityUsage入口就已action1但XY距实点约8.50，41.4真尾刀35；SS id25也在下一入口前到实点约7.24。新trace可证正常到点后IDLE，不能把接下来被调用的函数当取消者。
2. **真正explicit cancel可定位而不伪安全**：WL83.8实发后83.97support-uncovered-control取消；DK99.33 recent-unseen-enemy/unmatched7取消、176.53damage-budget取消。它们有具体gate，不由当前无入伤认预算错。
3. **长空窗里包含离线/受压/导航**：WK100.733→221.267普通13差120.533秒，期间打到中立怪、往返与恢复；DK93.8→195.933差102.133秒，期间真stun/shackles和低血撤退。不能统一当静止，也不能用0死称经济工作完成。
4. **Word准入与技能输出有正常实例**：DK94.67–96.03有qualified-legacy-word-resource和真实order；132.133 WL多目标Bonds实际成立，后155.5治疗DK。ownership/strict安全未升级，持续跳数不当施法次数。

## 14个实际观察窗口

### 1. 0:14.667–0:29.300 开局等待与首个有界段

观察：WK14.667–24.667固定满HPMP、最近波2852；29.17 stage原远fallback批准并实发，29.3 setup再次发Move。

首门/边界：接触前等待正常；提案不是批准，Move要继续核实际进展。

### 2. 0:29.300–0:41.400 新trace证明短Move可真实到点并尾刀

观察：WK由29.667(5182,-6061)到33.667(5581,-5601)。id35注册raw2265/40.63，actualPoint(5693.073,-5414.636)；raw2271/40.77 AbilityUsage入口已action1/q0但authority=same，实XY(5691.553,-5423.000)，距终点约8.50。41.4AA5收近战35。

首门/边界：2→1发生在下一个callback入口前，且已到点附近；不能认定AbilityUsage清Move，更不能把IDLE当仍停在起点。它是对R187假设的正常反证，尚不能解释所有订单。

### 3. 0:34.470–0:45.667 上路接近、气息与三刀真正闭合

观察：DK34.47 setup stage、36.43 fallback、36.57 setup step、37.23 last-hit step均实发；36.83必要施法保护。30–55实际Breath兵320/英雄58、AA英雄56，42.933/44.267/45.667收入38/37/43。

首门/边界：存在有效进场与释放，不能说trace新增后所有动作依然没执行。后续有tower crossing/far-no-screen拒绝，不能将首波许可借给更远推进。

### 4. 0:49.533–1:15.600 核心真消耗与辅助施法/近战回收

观察：WK49.53 necessary-cast保护，50.033Blast敌WL并stun至51.233；25–54英雄AA62+Blast103。SS本局37.067收34、51.4收远程45、79.333远程48；WK75.6再收近战36。

首门/边界：技能/点人真实，未推断该次换血总体有利。核心和辅助都有可证明回收，不能把SS远程收入自动称抢刀。

### 5. 1:06.200–1:24.300 术士友军攻击后13秒零输出窗

观察：66.2友近战AA52，之后66.667–79.667移动216、690→725、无DAMAGE/入伤/HEAL；61.03曾setup实发，74.97另一点setup。83.27ranged资格/远fallback拒，83.8实发fallback后83.97因support-uncovered-control取消，84.3才新Bonds。

首门/边界：真实cancel有原因，不能因当前位置无伤认前方预算必错。此前无输出窗仍有经济/消耗成本，需把已到点与下一目标选择接上，而非循环补Move。

### 6. 1:22.530–1:33.567 小Y到点与下一资源进展间隔

观察：82.53stage order到(6316.732,-3568.847)，id25在82.7 AbilityUsage入口action1/q0、authoritysame，实XY(6313.863,-3575.498)，距约7.24。母集82.667–92.667移动276但零输出；83.43 blocked-route、92.03uncovered-control，93.567才AA50收38。

首门/边界：这是到达短段后等待/改点的收益间隙；不能把正常到点误叫被callback取消，也不能将后来的收刀回填整窗。下一点是否可及时合法前进仍需原目标与风险，不凭range413判可抢。

### 7. 1:33.800–1:41.767 Word准入有实际order与recent-unseen取消

观察：93.8先收近战36；94.67出现qualified-legacy-word-resource in-range，95.27stage、95.47last-hit、95.67setup实际order。99.33 last-hit与fallback均recent-unseen-enemy，unmatched7，且cancel；101.767友Word效果移除。

首门/边界：不能把旧准入误称strict安全，也不能叫source缺失仍整段封死。真正取消已落在未见近期敌人门，未证明该门错误；之后核心无普通金到195.933仍需分段解释。

### 8. 1:40.733–2:04 下路核心离波后打野，长普通金空窗起点

观察：WK100.733AA10收34，随后从(6318,-3102)向西南到123.667(4066,-5124)，123.4左右AA中立kobold127；95–125入伤271（enemyWL119，中立152）。下一普通13直到221.267旗钱。

首门/边界：明确离线/野区承伤与资源机会成本；不能称120秒固定挂机，也不能把打到野怪当已获野金。是否该拉野/退路由当时任务与公开目标决定，未硬推动机。

### 9. 2:04.230–2:25.800 上路新段批准后仍被真实控制压走

观察：124.23setup stage query、125.43实发，130.77full-horizon、131.17paired-control预算、135.47bounded fallback实发，136.4melee-no-screen。141.1己DK龙尾敌SS；141.633敌WKstun，143.4敌SSshackles至145.8。DK145.667仅306/800。

首门/边界：候选预算与原生Mode17/Attack例外并存，后来真控制证明存在威胁却不逐项证明更早预算值正确。不能为要优势删控制门；需审已入局后撤退owner何时接手。

### 10. 2:10–2:51.533 小Y实际长退路、真实Word尾伤与反补

观察：SS130.667(4178,-2613)251/750→138.667(2322,-3182)190，再回到170.667(5654,-3502)436；130–180受兵128、敌WL AA49/Word114。139.233Word移除，142.43low-health拒、147.57必要cast保护；171.533真实反补友近战64。

首门/边界：完整actions里反补是正常动作，不能只筛敌伤判零工作。长恢复/往返确实掉覆盖，未证可安全留线；不将尾伤直接当所有持续效果归属推断。

### 11. 2:12.133–2:45.500 多目标链接真输出，同时核心仍被赶退

观察：132.133Bonds实际链接敌SS/WK及四只线兵；130–165英雄Bonds233+imp75、兵Bonds378+imp76。DK154.067再stun至155.467，155.5己WL给Word，DK157.667降至130/800，继续向南撤。

首门/边界：真实多目标技能应保留，不能把持续跳数当200次施法。团队输出不等于核心能站线，本窗须用核心受控/离场损失评价掩护效果，不能只比总伤。

### 12. 2:31.370–2:58.867 后续阶段反复与真实预算撤销

观察：WK151.37stage、151.73fallback、151.87step均发令，153.667到(5793,-5367)，之后又向西/北走，135–180无本人DAMAGE。DK176.27bounded fallback实发，176.53damage-budget拒并cancel；低血恢复后仍有进展但无立即资源。

首门/边界：Move/到点/预算变更都是真实，不能同一个stage证书复用下一段。需要查每段结束后的目标/有效动作，不为消除往返自动续期或自动追远兵。

### 13. 3:05–3:29.667 龙骑返线清波后完整TP回泉

观察：DK190.47stage、191.6fallback后受到敌技能，197.467stun至198.867；195.933/204.0/205.467收39/34/49（后气息清兵400+AA/被动）。204.367友Word后206.667开始TP，209.667移除，单位由(-6277,2181)实到(-6619,-6336)。

首门/边界：清波/资源收益和TP成功均闭合；不是原地channel被追杀。频繁承压退出损失真实，但不能从本段0死就认进退优秀，也不把完整TP说成无效挂机。

### 14. 3:19.867–3:41.533 末段回收与中止边界

观察：SS199.867普通39。WK199–218多次往返满920，217.13新stage、218.07setup step、220.1last-hit step；221.267实际AA旗60收36+45，SS同旗共享45。actions末221.53335，无五分钟或十分钟样本。

首门/边界：旗只一刀；实际最后兑现不能补前段120.533秒无普通金空窗。样本提前中止，不能将5–10工具空段解释0收入，更不能计胜负/稳定。

## 全4停位母集

|候选|游戏钟|DAMAGE英雄/非英雄/其它；入伤；HEAL入/出|MP首→末|复核|
|---|---|---|---|---|
|strict/1 WK|0:14.67–0:24.67|0/0/0；0；0/0|291.0/291→291.0/291|WK14.667–24.667在(4597,-6187)固定10秒、满800/MP291，wave2852/敌3532，零本人DAMAGE/入伤/HEAL，无即时接触目标；开局接触前等待正常，不是靠近兵却未工作。|
|drift/1 SN|0:33.67–0:43.67|0/0/0；0；0/0|303.0/303→303.0/303|SN33.667–43.667在中路实际移动570，满660，波距417、零输出/入伤/HEAL。33.467中路普通36发生在窗前0.20秒，不回填到±0.15边界；后64.333再收36。是10秒导航/等待产出缺口，几何417不证明可立即尾刀。|
|drift/2 WL|1:06.67–1:19.67|0/0/0；0；0/0|333.0/411→351.0/411|WL66.667–79.667移动216、690→725/750，零DAMAGE/入伤/HEAL。66.2本人对友近战52（actions391）在窗前0.467秒，不能硬算进母集；84.3才Bonds新施法。近兵388不代表辅助当时有尾刀/可选消耗资格，前后真实动作仍保留。|
|drift/3 SS|1:22.67–1:32.67|0/0/0；0；0/0|183.9/423→197.9/423|SS82.667–92.667移动276，653/700→736/750（上限变化单列），零DAMAGE/入伤/HEAL。82.53实际stage后到点，随后unobserved/blocked与uncovered-control拒绝并存，93.567AA50收近战38在窗外；不把该次收入回填，也不能把走位/上限变化全算恢复。|

全部4母集无stun/hex/shackle/TP增删，没有靠受控或HEAL事件掩盖的输出；HP恢复/上限变化不等于HEAL事件。母集边界±0.15秒：SN33.467入账和WL66.2友军AA均在边界外，诚实单列。全局友军DAMAGE/DEATH另附，SS171.533反补不能因为只看敌伤而遗漏。

## 新执行trace的有限结论

- 原始新trace 1890行；phase `{'registered': 288, 'before-next-move': 254, 'entry': 674, 'exit': 674}`，entry/exit同callback动作/队列/authority变化对345组，完整行保留。
- 同bot/id/callback/callSeq配对，id仅本bot订单观测号；authorityRef与target opaque串不是replay handle。entry已经IDLE的变化发生在该callback之前，不能倒因果；registered不是实际攻击释放或收益。
- 本附件保存所有配对变化和窗口相关行；不把每个authority=replaced叫非法覆盖（同Lane下一合格Move本来就新receipt），也不把每个action2→1叫失败。更细执行专项以root/cadence独立审计为准。

## 全部死亡与复活相关原行

- 完整actions至221.53335共0英雄DEATH，state至实际末端所有10名m_iDeaths未增加；尾部无额外英雄死，没有提前中止局胜负结论。
- reincarnation相关仅预horn约−90秒被动ADD，两队各1，无active或复活DEATH，不以modifier存在冒称本局触发重生。

## 仅实际时段贡献与普通13

|英雄|本人英雄伤害/AA实际命中|敌同英雄伤害/AA|观察时段普通13|最大无普通13窗含观察边界|
|---|---|---|---|---|
|DK|445/1|0/0|385|1:33.80–3:15.93 (102.13s)|
|WK|569/6|756/3|186|1:40.73–3:41.27 (120.53s)|
|SS|203/2|741/3|288|1:33.53–3:19.87 (106.33s)|
|WL|1039/1|735/15|39|0:00.00–2:19.40 (139.40s)|

只比较0–221.533实测；镜像同英雄不是物理同路对手。AA为dota_unknown实际英雄命中，非订单/召唤物。普通13包括unknown路线和旗分享，不是LH或总NW；221.267旗收36+45且SS同旗45，一只旗不是三刀。

## 下一观察建议（未改行为）

1. 先按实际终点距离把正常到点IDLE与未到点停止拆开，再定位entry前后状态；单纯追下一被调用callback会产生错误归因。
2. 对尚未到点且无位移的精确订单再查owner/原生动作/路径，不能由authority被替换、query不通过或日志absence直接推Clear。
3. 长收入空窗按本窗真实恢复/受控/离波/打野和接兵交接拆解，保留多目标Bonds、核心首波三刀、成功TP、辅助反补等正常反例。
4. 这段不足完整5分钟，不复用工具5–10的空段作0收入，不并入稳定5局考核。


## 附录：移动实际执行边界

# R188 执行边界审计（冻结；完整的中止局数据）

本场9113913683，行为6a009c3，文档b7e469e。因为pre-horn原生CVar读回/输入不同步而中止；原生退出流程于09:27:27 EXITING/Completed、09:27:28 Shutdown，客户端已另启。约220秒，不具备5/10分钟样本，**incomplete，不计胜负/稳定性或策略收益验收**。

先只读已归档稳定`console.9113913683.r188.log`，没有读取pipeline58337的任何未完成导出；root确认specific resume EXIT0、EXPORTS_COMPLETE/complete=true/incompleteMatch=true/javaRerun=false并GO后，才加入12个选定units/actions/GOLD窄窗。没有启动Java/客户端或修改生产代码。由本局actions GAME_STATE5独立derive **origin185.63335 / tick5230**，actions末**221.53335**；原始1890行和完整配对均写入`r188-execution-audit.json`。script `audit-r188-execution.py`默认raw-only，`--exports-complete`才读完整中止局数据。

## 证据结构和分母

- 1890条新执行观察=288 registered、254 before-next-move、674 entry、674 exit；范围header约29.17–139.30。注册WK130/DK100/SS30/WL28，是订单/打印母集，**不是288个独立机会**。
- 用**同actor、order id、callSeq、callback名称**配对，674组均一进一出，无缺对。日志entry可能在原回调返回后才补打印，不能把raw行的打印先后当实际entry发生时序；更不能用2位header钟凑同帧。
- 288 registered全部与同actor的原`lane-creep-approach-order-*`唯一关联：用真实issuedAt对order的5位clock、相同actual XY，而不是header2位钟。288个diag在所有后续样本的issuedAt/deadline均不变，未见getterErrors。authority对象和target opaque字符串仅作同一次Lua观测身份，不替代录像entity handle。
- 所有674组中345组至少一项已观察状态变化：LaneThink322、OnEnd11、Ability10、Item2。**260组仅authority变化**（Think249、OnEnd11），action/q未变，不是260次动作被清。
- 真正同一callback内Move2→Idle1只有3组，均LaneThink；其余callback内Move变Attack或UseAbility是另一种行为，必须检查原必要动作与实际效果，不能一概叫异常。
- 以callSeq排序的相邻已配对回调，164个可见跨边界状态差，其中41个Move→Idle。这是缺口位置母集，**不是41次引擎错误或独立停位**；未覆盖producer、内部瞬态和未打印状态仍可能存在。
- queue API已有正值实测：145条q1样本的queued0为Move2×124、UseAbility6×11、Attack4×10。其余q0不调用queued0，未把missing方法伪成action0。没有证据声称读取队列即知道全部未来动作。

## 三次真正发生在LaneThink内的取消

| actor / diag / callSeq | 本次entry→exit | 同窗原取消证据 | 可证与不可证 |
|---|---|---|---|
|WL，id1 / seq9，35.13，raw1803→1804|Move2/q0/authority same → Idle1/q0/authority nil；距actual127.257|raw1800 qualification `support-uncovered-control`，1801原`cancel-lane-fallback`，1802 decline；requested/actual仍(-6239.524,4330.479)|可以定位原StopOwned拒后取消发生在这次LaneThink内。没有后续完整预算，不能只因停下就说该控制资格错误。|
|WL，id13 / seq729，83.97，raw4885→4886|Move2/q0/same → Idle1/q0/nil；距actual319.467|raw4883同target fallback `support-uncovered-control`，4884原cancel|同上。84.0原AbilityUsageThink又Idle→UseAbility（raw4897/4898），仍需actions才知道技能效果；不能把后者当重复清Move。|
|DK，id81 / seq1747，99.33，raw6167→6168|Move2/q0/same → Idle1/q0/nil；距actual432.992|6161 setup no-progress；6162 fallback最近未见；6164原last-hit continuation最近未见；6165 cancel-lane-last-hit；6166 decline|本次取消源于`recent-unseen-enemy`，不是engine自行结束。之后LaneThink seq1771（6184/6185）Idle→Move而旧authority仍nil，表明另一原动作可接手；未证新动作是去资源或已产生收益。|

因此“所有移动都被其它callback偷偷清掉”不成立，但“没有任何Lua清Move”也不成立。原日志已把这三次与跨callback未知分开，不用一个结论包办全部窗口。

## WK关键首故障：先结束Move，后清票

### 第一组可闭合的跨回调差：id27

- raw1792，issuedAt **35.099990844727**，expiry **36.699990844727**：实际setup，origin(5585.510,-5455.902)，actual(5705.328,-5396.146,144.972)，距133.892719，注册时Move2/q1/authority same。
- seq408 `AbilityUsageThink` raw1798/1799（header35.13）**entry与exit均Move2/q0、same**，保护状态全false，位置取到仍是(5585.510,-5455.902)。这次Ability回调没有观察到Move→Idle。
- 下一已记录同diag seq410，raw1806/1807（35.17）**entry已Idle1/q0，authority仍same**，坐标/距离完全相同；exit也Idle。
- raw1835 before-next-move才见authority nil；seq420 LaneThink的保存entry（1838）仍same/Idle，保存exit（1839）已换新order/Move/q1。因此清旧票是后续Lane处理，**不能倒因为它让此前的Move变Idle**。

### 同构重复：id55–58附近，不按四张票算四个独立机会

WK同origin(6227.521,-3658.405)，连续setup actual(6327.631,-3631.041,139.538)，距103.781868。用id57举例：

- raw3247，issuedAt58.366668701172，expiry59.966668701172，registered Move2/q1/same。
- seq1227 `AbilityUsageThink` raw3251/3252（58.40）entry/exit均Move2/q0/same。
- seq1229 raw3253/3254（58.43）entry已Idle1/q0/same，位置未变。没有同次callback内清Move证据。
- raw3258 before-next-move已经nil；随后新的真实order id58 raw3259/3260；原LaneThink seq1239的保存entry/exit（3261/3262）明确Idle→Move、authority same→replaced。
- 新id58又在seq1240 raw3263/3264保持Move、seq1242 raw3268/3269 entry变Idle，同origin不变。

这排除了：资格未通过、没调用原Move、原来<=100终端直接Hold、在上述Ability callback内部把Move清掉、以及“因先丢authority才停”。**不能排除**：两个已观察callback之间的其它producer、未观察的内部瞬态、原生动作结束条件、局部导航/单位碰撞。不能凭这些样本认证引擎故障或推断固定100/128容差；不建议直接换MoveDirectly或再加距离常数。

## 正常边界与至少10个可复核过程

以下按行为过程合并相邻票，不按1890行凑机会。表中是原raw能证的执行关系；其后独列完成导出的动作/损益，避免拿原命令替换冒充已经兑现收益。

| 过程 | 原始快照证据 | 现在能到的结论 |
|---|---|---|
|1.WK首段29.1667→29.3|id1 raw1404实际526.999距Move2/q0；1409 before-next距离506.332；LaneThink seq9（1412/1413）Move不变、authority被新真实order取代|有真实位置进展且新订单覆盖，仅替票不是清Move。不能据此计入资源成功。|
|2.WK30.37 OnEnd|id4 seq81 raw1452/1453 **entry已Idle1**，exit仍Idle，仅authority same→nil|OnEnd清理是真的；它不是这次Move变Idle的首个时点。后续又有Move，未知原生/其它owner。|
|3.WK35.1–35.37近点过程|id27/28，见上节；同点133.893距注册→Ability保持Move→下一entry已Idle|执行断点仍存在，清票事后，具体producer未知。|
|4.WL35.13取消后重新接近|id1 seq9明确原control veto cancel；36.4附近又原Issue|真实取消已定位；新旧风险不同不能凭重发令判进退抖动已证。|
|5.SS35.233小段正常完成边界|id8 actual(5711.339,-5668.186,170.626)；registered117.967距，seq142约108.467；seq150 LaneThink清票仍Move，seq165后Idle距13.466，seq200距0|**authority nil后仍能继续移动至actual点**，直接反证“清Lua票=清原Move”。不是到资源/完成补刀的证明。|
|6.DK36.667 Ability取代Move|id14 seq151 raw1989/1990：Move2/q0/same→UseAbility6/q1/using=true、same。36.77 LaneThink seq159才清authority，action仍6|先实际能力动作接手，后清票；不把能力优先或清票本身当异常。待actions查具体spell/收益。|
|7.WL36.9 Ability取代Move|id3 seq130 raw2030/2031：Move2→UseAbility6/q1/using=true，距actual37.256|同callback替换可证；必要性与效果待录像，不先当打断缺陷。|
|8.WK58.0–58.7近点重复|id55–58同103.782距，详上节|同一接触过程多个短票，不能计4个独立失败。|
|9.WK82.267 Item接手|id86 seq2263 raw4675/4676：Move2/q0→UseAbility6/q1/using=true，authority仍same；83附近LaneThink才清票且保UseAbility|Item回调内行为变更，不是未知engine。不能未查item/actions就称取消错误。|
|10.WL83.97拒进后84.0技能|原control cancel→id13 seq731 Ability Idle→UseAbility，见前表|已经有旧能力owner接手的可观测正常可能，收益未知。|
|11.DK96.633 Item接手|id80先OnEnd seq1636 entry已Idle，仅清票；Ability seq1647 Attack4→UseAbility6，Item seq1673 raw6021/6022 Idle1→UseAbility6/q1/using=true|同一票跨越多种合法职责，不能把后段UseAbility或移动统一归原creep order。|
|12.DK99.33未见敌取消→原Lane新Move|原cancel明确；seq1771后来Idle→Move，旧票仍nil|取消和后备Move都可证，但不伪称已经安全返线或获得资源。|

## 观测能力与边界

本局新观测真正回答了部分疑问：callback内合法能力/物品动作、原controlled cancel、只有authority清理的事后处理，以及跨callback未知结束均能区分。674组全配对、getters无打印错误，不等于所有native API可靠或所有producer已覆盖。没有CallSeq的registered/before-next通过真实issuedAt和唯一actualorder连接，不借2位header拼伪精确时钟。

没有5/10共同账，绝不以中止前约220秒经济外推10分钟或记胜负。当前不修改风险、距离、Move API或自动重试；若继续定位跨callback缺口，应先限定未观察producer/原生API实验，而非认定已抓到引擎bug。

## GO后的units/actions核对：接手有效与无收益分开

只给actions明确team2的行为归己方；ABILITY/ITEM的side0镜像名字不独立确队，另存`side0_abilities_unassigned`。必要时用己方公开modifier来源/受害对象证实。金币来自完整源回执，含分享/unknown的原始歧义，不换算成尾刀数。以下选定12窄窗均在JSON保留完整actions（包括modifier和HEAL）、units、普通回执。

| 同一过程/窗口 | 完整导出中的真实结果 | 可证边界 |
|---|---|---|
|WK29–35正常接近|units29.667(5182,-6061)→34.667(5700,-5433)，HP800；本人无DAMAGE/普通金。|实际有进展，不能以单一stage或替票认已收刀。|
|WK35.1跨回调缺口，35–37窗口|35.667(5620,-5405)→36.667(5581,-5428)，敌兵入伤58、本人伤害/普通金0。|raw能证约35.13→35.17的瞬时Move结束，但**本局没有在这整两秒都固定原点**；不能把它写成完整复现R187的12秒长停位，也不能排除别的原动作/退位。|
|SS35.233–38，id8正常到点并工作|units35.667/36.667/37.667均(5711,-5668)，与actual point吻合；37.06666 actions124–126 EtherShock三近战125+125+98=348；ordinary event209在37.06667得34，source bottom/melee确定；入伤0。|**清authority时Move仍在，之后真实到点并技能收兵**。这是“清票不等于清Move”的实战正常反例，不只看API调用。|
|WL35–36.6第一cancel|units35.667(-6245,4203)，保持在取消点附近；无DAMAGE、普通金、入伤。|真实取消闭合；没有此窗反事实预算，仍不称误拒或安全损失。|
|DK36.5–40，Ability接手|36.667(-6231,4426)→39.667(-6120,4930)。37.2–37.466 actions134/140/146/152/162 Fire实际兵伤320+敌WK58=378；39.26666 actions211 AA敌WK56，窗总434，入伤17，普通0。|Move被原Ability取代有真实清兵/消耗，不能为延续旧Move强行取消必要技能。无普通金不等于技能无效。|
|WL36.7–39，Ability接手|37.13333 actions129–133由己WL向敌WK+4线兵加Bonds；之后本窗401总伤，入伤0、普通0。|side0 ABILITY128单独不能确队，但team2 modifier和team2后续伤害已证多单位链接真正释放；原移动停止后有有效工作。|
|WK57.7–60.3重复近点过程|58.667 units(6228,-3658)与raw重复原点相符；59.667已(6317,-3372)，两秒多内本人DAMAGE/入伤/普通金均0。|103.782距的跨callback结束仍缺唯一原因；随后有真实位移，不能称整个窗口挂机，亦不能将后续位移归该旧actual point（其Y已远超旧点）。|
|WK81.9–84.4，Item接手|83.00001 ITEM477为side0 Tango；同刻MODIFIER_ADD478明确己WK→己WK `modifier_tango_heal`，units82.667 HP593→83.667 HP602，无DAMAGE/入伤/普通金。|有可确队的真实自体补给效果，是正常Item接手反例；HP变化还含自然恢复，不把9HP全部当Tango净收益。|
|WL83.7–86，第二cancel后Ability|84.3 actions488–493己WL对敌WK、SS及4兵加Bonds；84.533–85.533后续伤57。units84.667/85.667(-6188,5003)，普通/入伤0。|取消后站定确实施法，不归“0金币就是挂机”；仍不证明上前原point安全。|
|DK95.9–98，Item/其它职责|96.667(-5613,5159)→97.667(-5891,5145)，入伤18、本人伤害/普通0。96.66667 ITEM791是side0 `item_quelling_blade`，与Item回调时间相符。|raw已证该callback UseAbility接手；**不能仅凭同名side0事件进一步断言己方砍了哪棵树/路径已疏通**。本窗未补一个不存在的治疗或收入收益。|
|DK99–102，最近未见取消后原新Move|99.667(-6261,5096)→100.667(-6040,5313)→101.667(-5842,5329)，满800、本人DAMAGE/入伤/普通0。|取消之后有另一实际移动接力，旧receipt仍nil；不以这段移动称已返线收刀成功。|
|WK48.5–52，Ability/原攻击实际工作|50.03332 actions302 Blast打敌WL58，51.23333后续15，51.83332 actions315 AA62；总135，入伤49、普通0。|同一cast接手与真实后续AA有产出，不能把任何旧Move终止都当失败；也不凭135伤宣布交换有利。|

最重要的收口是：**已直接找到的3个Lane内部Move→Idle均有明确取消源；大量仅清票和正常能力/物品接手已由实际结果反证误归因。WK剩余关键差落在两个已观察callback之间，原因仍未知。** 本场因控制失败中止，且没有5/10；适合做执行证据诊断，不能闭合策略验收或稳定领先。下一步若补观察/受控API对照，须继续保护必要技能和普通订单，以本次明确的缺口为边界；不把观察次数当修复数，不把原生结束假设写成已证引擎错误。


## 附录：运行、控制、TP与补给

# R188 aborted run: runtime / controls / execution observations

主pipeline58337最初EXIT1仅因没有5/10分钟cutoff报告；所有Java/XP/inventory Wait0，特定review resume EXIT0后root GO才读完整导出。EXPORTS_COMPLETE为complete=true/incompleteMatch=true/javaRerun=false，REVIEW_COMPLETE为cutoffExit1/comparable=false/sourceGoldConserved=true。只写ignored附件，无UI、Java、生产或正式docs修改。

## 结束与控制边界

- 比赛9113913683，行为 **6a009c3322ceb3dfcf0dc64cfbc2b791bf496446**、预登记docs b7e469e。Client/Server6999、SourceRevision11286306、2026-11-30 11:46:35；314 Bot文件。
- manifest `6EF830AABD52095A43DC590B2ADEFBBE48C6EE2485BA8896C0449C75A4E140D1`，对手 `054DDEC22DD85B8695B088A7A1B0D5ECD46C6F82C32DCECF21E43EBBD3C2D23B`，配置 `6E7720E2C0B9D0F1F2368BF0F8DB7B765B9A7AEC4CCC14198BA48C4196BFA375`，draft `E876AE2152B0BAE5228951E8E21A63DBB00810EC89737DF04A79ACB528A1E911`。
- 独立raw核十Bot controller/十条精确`PR:SetSelectedHero [I:0:0]`，实际 **0WK 1SN 2DK 3SS 4WL / 敌5SN 6DK 7WK 8SS 9WL**。root核真人天辉左教练席。不可沿用R187的1SS/3WL/4SN。
- **4×仍无可靠数值readback**；input记录号角前设置与help，但反复输入/显示不同步、`cvarReadbackVerified=false`。这次仅约220秒即中止，没有5/10分钟共同样本，不作速度、胜负或稳定样本。
- F10尝试时控制台仍开，raw没有USER断开，**不记成功手动cutoff**。在用户授权重启下，root原生大厅power+Yes退出：**09:27:27 EXITING与精确Completed SourceTV，09:27:28 Source2Shutdown**，随后新Dota窗7603620。不是本代理关客户端或调用UI。
- 最后dedicated **220.333**（raw10175，09:27:27），最后engine **221.77**。raw结束只支持本次特定授权clientquit的EXITING/Shutdown归档，不能把一般EXITING当作USER断开成功。
- 最新input已更新`restoredAfterMatch=true/f10CleanupPending=false`：新Dota7603620全屏大厅responsive，root显式refocus-input、paste可见、Enter得到F10空查询，控制台关闭、客户端保留；`resolutionChanged=false`。这只验证重启后的大厅输入，不声称重启修复局内CVar。

独立actions75 `GAME_STATE5` 得 **185.63335/tick5230**；combat减本局185.63335，units/state为(tick−5230)/30，不复用R187 raw185.70001。

| 来源 | 最后游戏钟 | 边界 |
| --- | ---: | --- |
| dedicated | 220.333 | raw10175，09:27:27 |
| engine | 221.77 | 完整raw最后engine样本 |
| actions | 221.53335 | 原407.16670 |
| events | 221.56665 | 第3列原407.20000，第1列仍tick |
| units/state | 221.66667 | 最大tick11880 |
| inventory | 221.5 | 0.5秒采样末点 |

分源末点不当同一最后帧或固定偏移。income导出0–5字段实际只覆盖已观察的0–221秒；**5–10未观察不能当0**，不足5分钟不报告可比5/10分经济领先。

## 错误与getter证据

raw Bot Lua runtime/stack/attempt/Error-running检索 **0**。raw未找到`GetCurrentActiveAbility`或Warning字串；屏上黄色警告未落本raw，不能推其来源。新module本身没有调用GetCurrentActiveAbility，不能将未归档屏幕警告硬归新module。

新execution日志 **1890行**，所有`getterErrors=-`。这不代表每条都调用所有可选API，但本局确有q>0实际机会：

| 已打印状态 | 行数 | 边界 |
| --- | ---: | --- |
| q0 / queued0=none | 1745 | 按实现不调用队列头API |
| q1 / queued0=2 | 124 | 真实GetQueuedActionType(0)成功返回正值 |
| q1 / queued0=6 | 11 | 同上 |
| q1 / queued0=4 | 10 | 同上 |

这些是限频/变化日志样本，不是145个独立动作或调用总数；只能证此build这些条件下API可得，不能推出每条覆盖或语义完备。自身mode/action/queue/施法/channel/TP/root/stun均有实际值，未见诊断actor-replaced机会；不累计换hero情景成功。

## 新观测范围和配对

- 只在 **29.17–139.30** 打印，没有150秒以后execution事件。最早29.16667/首WK真实订单，最后DK139.30仍处原固定期限。不能把139.30后没有新日志当作此后没有移动或停位。
- 实际Register **288个actor-local订单ID**：WK130、DK100、SS30、WL28；中路SN没有本职责注册。不把288个ID当288个资源机会，更不当已修成功。
- `registered`288、`before-next-move`254；记录的issuedAt/deadline来自已有权威票，不用now+2.5补；actualPoint保XYZ、requested保原intent。
- 回调成对 **674组**，每组按(p,id,callback,callSeq)有本次entry+exit，未配对0：Lane Think322、Ability309、GetDesire23、OnEnd18、Item2。`authority=same`1013、nil623、replaced254行；它们是观测状态，不是同数清令或覆盖。
- positionEvaluated=true1225、false665。后者是未求XY，不拿前一个callback位置补本次entry；statekey不依赖XY/clock/callback/callSeq。普通0.5秒进展与实际状态变化区别保留。
- raw1404/WK29.17先注册id1、actual(5585.742,−5836.086,128)、requested(5593.706,−5831.069)，原地到点距526.999；raw1409/29.30先观察旧id1，1410生成id2的新setuppoint；1412/1413同callSeq9记录旧id1在该Lane Think内由same变replaced。这是实际新订单替换，不能一概当其它执行器抢令。
- raw1417/1418同WK29.47 id2/callSeq21，Lane Think entry=same、exit=nil，仍为q0/action2；此记录可定位原权威字段在该回调内释放，**不等于已证Move被清、引擎完成或碰撞**。首次失败因果由执行链专项审计继续。

两个可证ItemUsage边界：

| raw / clock | Hero / id / seq | 本次entry→exit |
| --- | --- | --- |
| 4675/4676 / 82.27 | WK /86/2263 | q0、using=false → q1、queued0=6、using=true；authority始终same |
| 6021/6022 / 96.63 | DK /80/1673 | q0、using=false → q1、queued0=6、using=true；authority始终nil |

这些定位到原ItemUsage回调内真实状态变化，不以观察日志断言必要道具动作错误、唯一指令生产者，或此前Move全部被它取消。Lane/Ability/GetDesire/OnEnd其它边界与录像位移需结合完整actions。

## 早段死亡、TP与恢复

完整actions英雄DEATH0、courier DEATH0；独立完整state.tsv的PlayerResource死亡字段全为0，无计分增死。无复活raw，不把这段中止记完整胜负，也不把0死亡等同不危险。

唯一TP为己DK **206.66667→209.66667**（actions1769/1770/1816），完整3秒并实际位移。207.667上路(−6277,2181)574/900，210.667泉(−6858,−6480)688/900；库存210起1200泉圈，219.667首完整units样本900/900、MP326.5。raw10139/219.27、10205/221.30泉水entry第二布尔IsDisarmed均false，合格disarm机会0。221.5末尚在泉圈，**未有返线/下一波工作的完整结果，右截断，不按未工作叫挂机**。

defense-tp-task0；无实际提交任务可验。recovery-check虽对WL125.83、SS130.33、DK145.90等低血运行，已打印均`no-trip`或`higher-priority-bid`，没有有效tracked transit/HomewardProgress机会；不能把这些候选行数当恢复trip失败数，也不能说没有低血撤退需求。没有跨固定30秒的合格机会，不累计该职责成功。

旧support→native有2条实际mode4/MOVE终态，均WL：

- raw7544/138.26668，原137.0短票；138.667(−5843,4997)327/790→139.667(−5927,4709)337/790，确有退位，但138.633又受敌SS EtherShock89。
- raw7966/154.90001，原154.233短票；155.667(−6512,1999)439/790→156.667(−6571,1705)450/790，154.966又受敌SS EtherShock89。

两条短票可能是同一持续退线中的不同阶段，不直接算2个独立安全成功。交接有动作和位移仍会受伤，不能由clear receipt推native路径无危险。

## 信使在途与真实补给

全段courier-route-audit240行、新inflight-review236行；原courier-return-cause4次：

| raw / clock | Hero | 原owner实际返回原因 |
| --- | --- | --- |
| 6042–6045 / 97.0 | SN | visible接触，原点(−1013.26,−798.28)→(−815.87,−620.91)，敌contact(92.07,−7.91)、reach1252.5；RETURN accepted=true |
| 7779–7781 / 147.5 | DK | visible，原点(−6074.19,3746.08)→(−6057.88,4011.00)，contact(−5818.04,4750.08)、reach942.5；RETURN accepted=true |
| 8176–8178 / 161.0 | SN | visible，原点(−539.97,−519.72)→(−316.34,−357.20)，contact(775.50,123.91)、reach1252.5；RETURN accepted=true |
| 9759–9761 / 207.0 | DK | 短段short-clear，仍因recipient-teleport RETURN；该英雄实际正读TP回泉。短段许可没有覆盖收货人保护 |

raw courier-loss0、actions courier DEATH0；未出现short-unknown实战机会，不累计unknown分支成功。危险召回并非配送缺陷本身，后续是否真实交付须追物品。

**己SN大药handle9865714**：70.0首stash slot10→72.5 raw3963真实stash-send→73.0首cargo→108.0仍cargo。97.0有上述真实短段接触危险召回，97.5开始returning；104.5 raw6373在返程中carry-send，105.0回DELIVERING；108.0已接近收货人，108.5信使value归0/自动返程。actions880/881在 **108.43333** 记录己SN ITEM+flask healing，121.43333移除，完整13秒；主包采样没有药帧，是交付后立即使用的一致链。combat不带item handle，不伪装它直接打印9865714；该handle是库存中唯一相符己方候选。

本次stash→应用 **38.433秒**、首cargo→应用35.433秒，包含一次有证接触召回+携货重发。R187是72→176.5主包104.5秒（且直到566.5才喝），R186是80→512.166即时应用432.17秒；只比较物品链，不因中止与速度缺口将本局当正式稳定验收。初次发送没有基地附近full-only反复召回的同结构；不能据这1条成功声称全配送已修。

双方新增主包恢复品采样：敌WL57.5净化（handle14796903，30stash→30.5cargo）、敌SS53.0净化（3426457，30→30.5）、敌SN76.0大药（10371731，52.5cargo）；己方DK210.0回泉restock吃树2883835×3，不冒线上配送。敌SS149.53335净化ITEM+modifier同帧移除，**到手不等有效25秒恢复**。敌WL净化和敌SN大药本段未见实际应用，不按新增数量认收益。己SN持初始吃树5702116，103.5 charges3→2、199.5→1，与实际用树一致。

装备正常样本敌WL鞋13271789：146cargo→169.5主包；其它组件/recipe合成不能因缺独立主包帧当丢失。SN161第二次实际接触召回的350货值未在本报告虚填到货结果；截断前可再细查该批组件，但不据未观察5–10分钟补成失败。

## 归档边界

本局只增加执行证据，不计行为修复/稳定领先；674配对/288注册不是674/288个已修问题。日志证明getter本build有实际可用样本，也仍有未覆盖回调与未读XY；事件间变化不能硬归引擎。对首段Move消失、原Lane取消和局部导航的进一步因果，引用独立执行链审计，不以观察日志直接放宽风险或调距离阈值。

本文件与`temp_build/r188-runtime-audit.json`仅ignored归档附件；raw、完整exports和控制记录分别保留，正式报告/索引由root合并。


## 归并结论与下一轮范围

本局14个早段决策窗口、全部4个停位候选（1strict/3drift）、全部0 raw/计分死亡及正常反补/治疗已核，不把14窗当14个新bug。1890条执行日志包括288个实发注册、254个下一令前观察和674组本次entry/exit完整配对；所有原deadline固定。q>0的145条有实际GetQueuedActionType(0)返回2/6/4，属于引擎接口正例，不是只因proxy测试通过就说可用。

三组callback内Move→Idle都有原有取消：WL35.13/83.97为control、DK99.33为recent-unseen；260组仅authority改变而动作/q未变，不能当260次清Move。SS小段清票后仍到actual点并EtherShock三兵348、普通34；DK必要能力接手后Fire+AA434、WL两段Bonds401/57、WK自吃Tango等正常例均保留。WK40.63→40.77距actual点约8.5即idle并后续收35，说明不是看到idle就有故障。WK58.4→58.43跨callback消失仍未知，之后有实际位移，本局不足以完整复现R187长停位。

| 故障编号 / 承诺 | 本局结果与首个断点 | 下一项 |
|---|---|---|
| CLIENT-CONTROL / 开兵前可靠读回及中止 | help数值未可靠获得仍越过号角；console开着时F10尝试无USER，最终授权原生QUIT并重启；5/10缺 | 当前唯一实际阻塞：用明确输入焦点和实际读回核控制；失败先关console再执行已核结束动作并验证回执，不重复带缺口跑完整局。重启后大厅正常不当局内问题已解 |
| LANE-CREEP-EXECUTION / 获批后实际资源工作 | 新观测已实载，正常到点/必要接手/真实风险取消与事后清票已区分；跨callback缺口未唯一定位，本局不完整复现R187长停 | 保原风险/MoveAPI与唯一owner，不按误读的authority nil重写、不再猜100/128阈值。归档后仅允许明确区分假设的同策略10分钟复核，先解决控制；每轮至少10关键窗而非继续扩大数目 |
| COURIER-INFLIGHT / 已载配送前进 | SN70stash→73cargo，97真实接触召回，104.5重发，108.433瞬用且恢复；无独立主包帧不当失败，无信使死 | 已有局部真实收益，不用中止短流关闭两场可比验收。继续保真正接触召回，避免为了早到撤安全门 |
| SIDE-RECOVERY / 正常恢复与返线 | 唯一DK206.667→209.667回泉TP实际完成，截断时尚未返线；无合格disarm/recovery/defenseTP过程 | 不把未覆盖写通过，也不将EOF缺返线当已证卡死；仅在下一真实机会审原期限/首效 |

R188没有新行为修复提交；6a009c3只加观测，策略依据仍0988797。没有上下路稳定领先或完整胜率达标，稳定15分钟批次未开始。当前归档推送后才进入下一轮；控制失败和中止局不用于凑局数。
