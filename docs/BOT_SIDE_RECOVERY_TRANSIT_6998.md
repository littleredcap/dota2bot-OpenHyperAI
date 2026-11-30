# 关键撤退交接候选（build 6998）

R127 的 [调用与录像对照](BOT_MATCH_REGRESSION_9112312519.md) 证明，4:25.13 骷髅王在原生退避、238/900 血、正在向泉方向移动，4:25.73 切回对线，随即反向；4:26–4:29 仍有 1.0 退避出价却多次实际接线。退避出价不能证明引擎已经选中；脚本撤退发令也并不都失败（4:05.97 朝塔、7:34.30 术士退塔均有真实进展）。

**候选只保护已经在执行的移动，不强制回泉。** 一条共用手递规则：4–10 分钟、边路、真实敌方英雄伤害后曾进入濒危，实际在退避模式移动，并连续测到距泉缩短。下一次对线竞价或者 Think 若仍见 Bot 正走向同一方向、可见可通行开向，且没有已有安全塔/补给，则短暂不抢原生移动；及时取消（原地、掉头、跳变、治疗恢复、可安全留塔、读条、停滞）。不添加移动或清空队列，不修改其他模式的分数。单次记忆最多 2 秒，只有新的实走证据可刷新，事件最多 30 秒，未观察到移动不给任何续期。试验默认关闭，第一波与信使候选继续关闭。

验收：R128 先看 `side-recovery-defer-lane` 或 `side-recovery-keep-order`，再核验 0.5–2.5 秒实际进路线、是否折返、是否在合理位置完成恢复，以及回线时间和丢波。在照常击退的反例也查副作用。场上仅见日志而没有受保护的实际移动不计收益；引擎清空当前动作时，这一版不会伪造移动，也不能说已修复。若没有实效，回到同一缺口分析是否需要受约束的续撤发令，不先降低生存保护。按原 25 分钟配置，不凭首盘晋级。

## Round 136: preserve a current observable retreat, not a new reset

Round 134 had 155 seconds of top pair separation in 5–10 minutes; Warlock was dead/unobserved for 36 of those seconds and often low with no consumable. At 6:23.23 he had 91/890 HP and was walking toward base; by 6:35.63 he was still 152/890 and moving back toward lane before another retreat. The nearby courier delivery was repeatedly unavailable and later deaths make this a high-cost consequence. This is a handoff failure, not a reason to send half-health heroes to fountain. At R128 the lane-only transit toggle observed movement but did not prove preserved ownership.

Round 136 freezes c0a8e483fc3d7053792c9f160516a5c6394e8bb8, retains the side tower guard, and enables TestSideRecoveryTransit. A bounded confirmed trip at 30% HP or less may preserve the retreat bid at 0.86 (no new movement order) only while retreat still owns action with real homeward movement and no usable local healing. Stationary heroes, active spells/teleports, viable local healing, recovered HP, reversals and unrelated emergency tasks should not be altered. Require mode-local enable receipts. Compare whether a sampled preserved bid yields actual uninterrupted safe travel, recovered HP or shorter resource absence rather than new idle, damage or death. If no qualifying case, mark untested. Gold, XP and support proximity remain team metrics and are not presumed improvement.

## Round 137: finish the existing trip across the phase boundary

At R136 9:59.37 Wraith King was 191/980 and 4,431 units from fountain, actively walking away and receiving the 0.86 priority. At 10:00.03 he switched to lane and then moved back ~2,500 units before the next interruption. Observation and consumption had a hard 10:00 cliff. The existing 30-second travel budget and renewable progress lease should own the already started trip, not the global clock.

Round 137 freezes 95c49ca99aeb9fffe44055da6d92d9093a9650d0. No new recovery trip can start at or after 10:00; an already active one may continue only with observed forward progress, original total limit, actual movement and safe-heal/reversal exclusions. Check the 9:45–10:15 candidate window and follow the actual HP, distance, next active mode and recovery result, not just a raised bid. If that transition does not occur this round, mark the boundary untested and keep it default off.
