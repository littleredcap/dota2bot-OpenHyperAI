# R166：10 分钟边路救援验证（9113032799）

行为 `e90b2db5d9d051fc7d9880f24a0249a85653ea01`，7.42 / build 6999 / Source 11286306；本地主机、十 Bot、双困难、普通观战，沿用镜像配置，天辉上龙骑术士、下骷髅王小 Y、中火枪。开兵前设置 4×，实际帧速造成游戏钟比理想 4× 慢。5/10 样本齐；19:46:02 手动断开，录像末事件 10:28.07，不能当成严格按时断开。保留客户端，已还原原始联接、工坊和临时配置；不计 15 分钟稳定性/完整胜负。

- 录像 SHA256 `154CAF2E3B69A81F47A15BC5BB20358F7988AEE47A871755BCDAF6817B2CBD56`，日志 SHA256 `1D5DAC7910704CCA549DBF42604DC027C6423835C34B8021EB3B1914F6A6AA60`。309 个冻结文件清单 `32A5D9F8D9E63A32246DCF11B8C35B23F60C7CCFA1CB5D8DC68F4C5320BCC2E0`，配置 `292CC8D96439E34FC38D478A4DF6E2743016A7DAC5E5A43227632E796EA66C08`，工坊原始清单 `054DDEC22DD85B8695B088A7A1B0D5ECD46C6F82C32DCECF21E43EBBD3C2D23B`。录像事件减 186.50002 秒，控制台已是游戏钟。

| 计分 | 净资产天辉:夜魇 | 经验差 | 正补 | 反补 | 击杀 |
|---|---:|---:|---:|---:|---:|
| 5:00.67 | 7,737:7,862（−125） | +15 | 57:62 | 23:26 | 0:0 |
| 10:00.67 | 11,961:13,623（−1,662） | +490 | 113:145 | 47:65 | 0:0 |

0–5 普通兵线钱上路 917:879（+38）、下路 969:507（+462）；5–10 上路 602:1,479（−877）、下路 721:1,349（−628）。按金币结算地点和受益方，不含野钱，召唤物归属见分项。10 分钟龙骑净资产 2,437:3,253、经验 2,636:2,522、正补 22:41；骷髅王 2,375:2,711、2,463:2,582、22:24。相对 R165 总钱差缩小 1,293，双方无人计分阵亡，但 5–10 分钟边路仍亏 1,505 普通线钱，不能归因于死亡、也不能把差值改善归给本次救援。

## 十余个窗口

- 上 0:45.50 远程兵：龙骑和术士距射程约差 281/112，最后采样 69 血、被反补；优先查是否有安全靠线机会。
- 下 0:48.80 远程兵：两人差约 501/190，末次采样 33，敌方反补；是晚到的样本，不是已出手后估伤失败。
- 上 2:13.03 远程兵：差约 388/317、38 血，敌方反补；不要假定两人无任务或路线安全。
- 下 2:23.30 远程兵：差约 460/251、40 血，敌方反补；优先核查谁负责接波。
- 下 2:49.03–2:49.27 远程兵：骷髅王锤命中实伤 56 并击杀，技能尾刀正对照。
- 下 4:25.37 旗兵：辅助已在几何范围内，核心差约 552，末样本 85，己方非英雄收掉；核查辅助实际伤害、是否选中同一个实体，不把几何当成可斩杀。
- 上 4:19.67 远程兵：两人差约 467/333，69 血被反补。与旗兵样本区别是都未到位。
- 上 5:33.60 远程兵：两人差约 1,825/1,475，43 血被非英雄收。先查兵波与两者当前任务，而不是尾刀公式。
- 下 5:46.47 旗兵：两人差约 854/254，62 血被非英雄收。需对齐撤退/交接。
- 下 **6:16.63–6:17.13 救援**：敌龙骑先对我方骷髅王打出龙尾 44 并上晕；小 Y 6:17.07 下达 `peel-cast`，6:17.13 妖术成功给敌龙骑。确认了反制出手与命中，但控制已先落地，此例可能仍是旧路径。不是新增「未被普攻即响应施法前摇」分支的验证，也不能宣称它阻止了一次阵亡。
- 上 6:51.67 攻城车：术士在几何范围约 105 以内，龙骑差 444，车以末样本 48 被反补。下一轮查从炮车可见到死亡之间的发令，不能只看射程。
- 下 7:50.00 远程兵：骷髅王差约 879，小 Y 远离边路，43 血被反补；辅助的去向和核心接波需要对齐。
- 下 9:24.77 远程兵：核心差约 1,409，小 Y 差约 125，59 血被反补；核心未到、辅助尚未命中，区分分工与安全边界。

无计分阵亡。严格停位 8 段：骷髅王 0:14–0:24 无近兵；小 Y 1:05–1:18 有近兵几何窗口、未观察到伤害；术士 1:05–1:18 与 2:01–2:14 均有实际链接输出，不记空等；术士 4:07–4:18 有几何窗口但无普攻；龙骑 6:04–6:15 受 113 伤、得到 185 治疗，需区分承伤和补位；8:37–8:51 骷髅王与 8:38–8:48 小 Y 双人重叠停位，满血但无近兵，首查兵线衔接。另有 15 个慢挪候选，无短停。精确塔收益、补给及全部慢挪的逐波细分仍待补，不能把未核实写成零。

下一轮先查 5–10 分钟无阵亡仍掉线的分工，以及 8:37 双人同停时双方实际兵波位置。严格收局要提前聚焦控制台；本次比 R165 的 11:17 明显缩短但仍晚 28 秒。没有确认新机会触发前，不能靠连续跑局代替证据。

### R166 follow-up: bottom lane 8:37–8:51

- At 8:37.23 the straight fallback estimated 299 damage out of 1,040 HP with two visible contacts and control at arrival. The lateral alternative also estimated visible control at the crossing (172 damage, one contact). At 8:39.23 and 8:41.23 the lateral crossing estimated 228 damage and two contacts. These are model estimates, not damage suffered. Do not remove the core's safety veto to make it move.
- From 8:39.30 until 8:43.43, Radiant Shaman's sampled flagbearer remained 609 units away with range 400 and a projected impact delay of 1.32 s. Estimated HP/hit damage was 215/75, 180/75, then 30/75. Thus the 'needs-step' label spans both a prediction that was not yet lethal and one that was; it does not explain why the latter did not produce a step. At 8:43.53 and 8:43.63 the replay records two Dire flagbearers denied around the map; the names alone do not establish which log row belongs to which lane.
- Add a last-hit step reason to the existing throttled high-value creep sample, and record it from the active lane picker, not from a mode bid. The added field distinguishes lack of a credible shot, route/creep-screen rejection, and a candidate step. It does not claim the order was issued or completed. No behavior thresholds have changed. In the next 10-minute screen, compare the reason against the issued order, attack release/impact, and actual income or lost HP on both lanes before changing risk policy.
