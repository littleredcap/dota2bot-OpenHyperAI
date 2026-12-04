# 第233次尝试 9117766781｜速度未确认，2:31.07中止

2026-12-04（UTC+8）。实际加载行为 **e60ec59be2cd58f01ce1746235a19d9dc18fbce0**，7007 / SourceRevision11305768。本次没有获得负钟4/true回执，13:20:18通过游戏右上角断开及确认按钮结束，末tick **2:31.07**。录像完整归档但本次没有5/10分钟数据；不计有效十分钟、稳定15分钟或胜负样本。

## 版本、实际环境与启动失败

私人本地主机、双困难、自动填满十Bot；天辉脚本1，夜魇固定搭配1627071163，双方火枪/WK/DK/术士/小Y镜像。复用上一房间配置，真人移出天辉、教练空席、独立观战；有边框1600×900，客户端未关闭、桌面分辨率未改，未代Bot微操。冻结候选`temp_build/candidates/r233-ordinary-native-setup-frozen`来自已推送行为，八份他人WIP排除。Bot316 Lua，manifest `8375f6efbe7cdeb139cfb1b5beb7152ba1e7def124ead6d911cc97350308b67e`，配置SHA256 `078001fa045a6bfa96e696eb629e6a5f4aa6d5e85766c5668a0199c36a9af131`；对手清单及全部实际文件在preflight。

实际路线由35–105秒位置各70票核实：己上p2DK+p3术士，对敌p7WK+p8小Y；己中p1火枪，对敌p5火枪；己下p0WK+p4小Y，对敌p6DK+p9术士。双方身份以实际PR记录连接，不能沿用R232的p3/p4。

行为只增加原生资源职责消费已有主Lane普通setup，原生仍负责最后正反补。已有尾刀/反补、施法/队列、风险和原点原期限保护不变。两类生产回归旧红新绿，干净隔离121 Lua／442语法／2JS通过，无构建；918文件归档逐字节一致后冻结。行为e60ec59与文档33bc9d1分别提交推送，文档SHA没有当实战版本。

| UTC+8 | 实际事件 |
| --- | --- |
| 13:13:58–59 | 暂置候选后点击开始；时间由紧邻Activate回执推定 |
| 13:14:55 | GC分配9117766781，切新日志后缀 |
| 13:15:00–25 | 新日志十条实际Bot选人 |
| 13:16:17 | 两核心实际e60ec59/v3导入回执 |
| 13:16:22 | −84.9心跳；后续−64.9片段可被现有监控判ready |
| 13:17附近 | F10与输入尝试，但没有倍速执行回执 |
| 13:20:18 | 右上角X→确认断开，USER与SourceTV完成 |
| 13:21:55 | 录像/日志归档及本轮文件恢复，客户端保留 |
| 13:23:43／13:24:29 | 大厅echo实际执行、运行时F9绑定查询成功 |

预点击文件名单未成功写出：把PowerShell脚本调用后的空LASTEXITCODE按非零处理，提前退出了该次准备命令。后续在新日志出现前恢复已有文件名单，旧后缀在加载期持续写入；此项不伪称有完整预点击字节快照。以后对PowerShell脚本使用其实际异常/成功状态，原生命令才检查LASTEXITCODE。

期间曾怀疑选人留在旧日志并在聊天这样报告；完整归档已否证：**新日志同时有1/1627071163、十条选人、两核心版本和v3标记**，旧后缀仅留了一次配置初始化字串。按−64.9处截取同一原日志，现有inspect_pregame返回ready；因此没有以此改动日志解析器。保留`pre-id-console.log`作反例，不拼接旧局选人来凑ready。

真正未完成的是输入执行：F10后控制台显示出来，type_text/Return尝试没有BEGIN／4／true／END，后来Return还打开了聊天输入。不能把画面有console或按键API返回当命令执行。大厅点击可见输入栏后echo OHA_R233_LOBBY_INPUT_PROBE在13:23:43实际入日志；13:24:29原生bind F9查询为`exec oha_side_trial_speed.cfg`，说明运行时绑定本身存在，不能归咎于缺绑定。游戏内输入焦点/投递的唯一原因尚未证实。下一启动先验证游戏活动时切回Dashboard后的已验证控制台流程；仍须本局负钟真实4/true，不拿大厅证明代填。

## 数据范围

只达到2:31.07，5/10分钟三路资产、补刀、反补、经验、双方消耗和控符均为**未到截点**，不能补0或用本次早段与上一局十分钟比较。全片零主英雄DEATH、零建筑DEATH，非结算胜负。R232同7007但速度失范，只作历史动作/收入参照；尚无严格速度可比的7007较好完整十分钟基线。

## 全部停位与小移候选

完整actions.tsv重联元数据复核，保留未知项、仅排除显式幻象；全片5候选（1严格、4小移），全部列出，零计分阵亡另核。不是5个已证明bug。

| 游戏钟／英雄 | 活兵最近／总位移 | 判读 |
| --- | --- | --- |
| 1:07.67–1:18.67 术士（strict） | 258／0 | 有链接施法记录；窗口内未记该英雄直接DAMAGE，链接后效与英雄/小鬼归属不能只凭施法次数判定。 |
| 0:37.67–0:51.67 小 Y（drift） | 137／405 | 有405位移且活兵137；未见伤害，不是整段原地，继续比较核心尾刀与辅助可作工作。 |
| 1:27.67–1:37.67 火枪（drift） | 330／589 | 中路589小移；保留正常对照，不扩大成边路问题。 |
| 2:02.67–2:14.67 小 Y（drift） | 648／413 | 413位移但没有直接输出；要查fallback具体资格，不能只按近敌认定应攻击。 |
| 2:13.67–2:28.67 术士（drift） | 134／549 | 有暗言/魔棒、442伤害和12治疗；保留有效施法反例。 |

## 全部36条资源定位任务（含至少十个边路决策窗）

本次33条ordinary-setup、3条原尾刀定位。这里只证明新职责确实触发及其位移/释放，不能把33条订单当33个独立对线问题或收益。5到点、28资源接触、2当前资源不再有进展释放、1远近战无兵线掩护释放。

| 游戏钟／英雄 | 用途／起步距离 | 释放钟／原因／剩距 | 后4秒兵伤（时间关联） |
| --- | --- | --- | --- |
| 0:30.57 DK | ordinary-setup／324 | 0:31.47／resource-contact／45 | 0 |
| 0:30.70 WK | ordinary-setup／263 | 0:31.27／resource-contact／87 | 0 |
| 0:32.97 DK | ordinary-setup／160 | 0:33.33／resource-contact／46 | 0 |
| 0:35.03 DK | ordinary-setup／270 | 0:35.97／arrived／11 | 0 |
| 0:35.50 WK | ordinary-setup／324 | 0:36.33／resource-contact／66 | 47 |
| 0:37.40 DK | ordinary-setup／147 | 0:37.70／resource-contact／74 | 262 |
| 0:39.37 WK | ordinary-setup／205 | 0:39.70／resource-contact／123 | 0 |
| 0:40.00 DK | last-hit／54 | 0:40.20／arrived／2 | 46 |
| 0:41.47 WK | ordinary-setup／195 | 0:41.77／resource-contact／122 | 0 |
| 0:41.83 DK | ordinary-setup／271 | 0:42.43／resource-contact／95 | 0 |
| 0:43.73 WK | ordinary-setup／103 | 0:43.87／resource-contact／67 | 0 |
| 0:45.70 WK | ordinary-setup／113 | 0:45.90／resource-contact／58 | 0 |
| 0:49.10 WK | last-hit／65 | 0:49.23／arrived／24 | 58 |
| 1:01.77 DK | ordinary-setup／385 | 1:02.23／resource-contact／241 | 0 |
| 1:03.70 DK | ordinary-setup／388 | 1:04.50／resource-contact／161 | 42 |
| 1:08.53 DK | ordinary-setup／310 | 1:09.17／resource-contact／124 | 0 |
| 1:10.53 WK | ordinary-setup／278 | 1:11.17／resource-contact／82 | 32 |
| 1:11.43 DK | ordinary-setup／449 | 1:12.10／resource-contact／243 | 0 |
| 1:13.90 DK | ordinary-setup／314 | 1:14.63／resource-contact／97 | 0 |
| 1:14.30 WK | ordinary-setup／364 | 1:15.10／resource-contact／116 | 48 |
| 1:16.60 DK | ordinary-setup／307 | 1:17.37／resource-contact／90 | 0 |
| 1:24.23 WK | ordinary-setup／331 | 1:24.90／resource-contact／124 | 0 |
| 1:27.77 WK | ordinary-setup／180 | 1:28.13／resource-contact／66 | 0 |
| 1:34.67 WK | ordinary-setup／396 | 1:35.93／resource-contact／66 | 0 |
| 1:36.27 DK | ordinary-setup／226 | 1:36.80／resource-contact／82 | 0 |
| 1:37.57 WK | ordinary-setup／189 | 1:38.10／arrived／23 | 0 |
| 1:38.27 DK | ordinary-setup／260 | 1:39.03／resource-contact／43 | 0 |
| 1:50.33 WK | ordinary-setup／178 | 1:50.47／resource-route-unavailable:no-resource-progress／144 | 0 |
| 1:50.63 DK | ordinary-setup／340 | 1:50.77／resource-contact／319 | 30 |
| 1:52.60 DK | last-hit／36 | 1:52.80／arrived／0 | 73 |
| 1:55.77 WK | ordinary-setup／456 | 1:55.93／resource-route-unavailable:no-resource-progress／404 | 2 |
| 2:08.10 DK | ordinary-setup／218 | 2:08.67／resource-contact／63 | 230 |
| 2:20.13 DK | ordinary-setup／284 | 2:20.70／resource-contact／109 | 0 |
| 2:22.40 DK | ordinary-setup／242 | 2:23.03／resource-contact／77 | 23 |
| 2:23.57 WK | ordinary-setup／174 | 2:23.73／resource-route-unavailable:far-melee-no-screen／143 | 0 |
| 2:24.77 DK | ordinary-setup／245 | 2:25.47／resource-contact／50 | 23 |

具体正例：WK0:35.50→0:36.33实际位移258到接触，0:37.83有47兵伤；DK0:37.40→0:37.70实际位移72到接触，0:39后喷火打四兵；DK1:52.60的原尾刀36码短步实际到点。这里只是时序关系，尚缺相同目标实体和收金联结，不算完整经济闭合。

重点未通过项：0:30–0:46和1:01–1:17，普通setup接触后仍多次重新取得新的stage，很多后4秒没有兵伤。已证“能提交并移动”，未证“站位稳定并提高收兵”；需要核交回原生后的退步/目标变化及当时真实尾刀窗口，不能加停留秒数或提高竞价掩盖。1:50.33和1:55.77目标位置变化后no-resource-progress释放、2:23.57无掩护释放作为安全反例保留。

`NATIVE-SIDE-HANDOFF / 普通setup交给唯一资源执行器 / R233 e60ec59，0:30.57起 / 33实际普通stage→多次接触或到点，收益未闭合 / 原生接回后的重复定位与收益仍待核 / R232漏接普通资格的首断点 / 实际触发，未验收 / 先完成输入控制，再同7007固定速度十分钟区分验证；不改风险/竞价试运气`。

## 归档及后续

录像`temp_build/abort-r233-9117766781.dem`，5,165,524字节，SHA256 `ad07eb1ac23d07f349221df49a3532eadad29c6cea6158cc6cc3b6af0216d7a0`；日志`temp_build/console.9117766781.r233.log`，SHA256 `f450c4caec1489dcb98b5bc0eb54ebc13d1fd7cb29a3848fb6d2d4a19bd46d60`。Java现有类导出至`temp_build/review-r233-9117766781-analysis`，没有重新编译；preflight保存实际选人、路线、全部任务/候选、输入失败与恢复证据。

确认USER/SourceTV后已恢复本轮Bot联接到工作区、移除仅本轮外部配置、恢复对手原选人哈希CB500FC…；bots_example和Dota客户端保留。八份他人代码未改、未提交、未进入候选。没有把新局配置/版本标记当有效对局。下一场先验证控制台可接受输入，直接读回负钟速度，再使用同一e60ec59候选取完整十分钟。
