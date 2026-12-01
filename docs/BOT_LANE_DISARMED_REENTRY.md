# 边路返线移动与缴械：首门修复

`RESPAWN-REENTRY`，候选16132db。R176术士满状态泉区约25秒只有现象；R178 6:38.87–7:00.03同帧明确actionBlocked=false、Disarmed=true、FountainInvulnerability=true、其余控制/施法状态false、HP890/890、MP519/519、TP冷却0、q0，随后裸IsDisarmed门在安全返线planner之前返回。独立物品TP7:00.83仍能启动，该门不负责也不阻止TP。

单入口明确准入错误，允许一次最小修复：把已有GetSideLaneReturnPoint→Trace→Move整块提取TrySideLaneReturn，保持原读取顺序、队列/coveredRecovery/override及安全planner资格。普通路径在原位置调用；缴械先尝试同一合法移动后立即返回，绝不走攻击或技能分支。没有第二套路径、TP或英雄白名单。失败明确记录covered-recovery/local-controller/pending-shot/no-return-planner/no-safe-return。

回归加载真实完整Think和真实CanNotUseAction；R178状态+注入合法safePoint在旧版失败，新版发出唯一Move。该注入只隔离执行门，不宣称重建历史未调用planner的返回值。真实side_lane_reentry安全反例、普通原顺序、已有防守/恢复/队列/施法/控制及无安全点均覆盖。干净Lua5.1全套、390文件语法及diff通过，未构建。

下一有效局：观察满状态复活/恢复的缴械机会→真实planner结果→Move→实际离泉→首个有效兵线动作及离线代价；未出现不算通过，没有安全点合法拒绝不算挂机。至少两可比局三合格机会、2/3实效且无相同冲突/安全回归才关闭，源收入与核心状态独立验。SUPPORT-ADVANCE另审，不以此修复包办入场死亡；回退到5d782a2的原返线执行门。

R179实际代码冻结为533b691（含16132db行为与独立辅助入场纯观测），干净391文件全套通过。配置仍A131B65D…，原未开赛的16132db临时加载已恢复后替换；不把准备候选当成打过一局。客户端重启后临时F10=disconnect（原未绑定、已读回）用于人工结束，单局后恢复，另记输入覆盖而非Bot策略。

R179结果：600秒内18条泉区entry均未缴械，新修复合格机会0，不计通过。超时段WK666.87–716.23及SS798.87–850.27有`disarmed no-safe-return`，只能证明已尝试同一helper且planner未给点；不能归为裸IsDisarmed门复发，缺完整状态及planner否决首门仍待核。客户端保留、F10原空绑定已恢复。下一局继续原资格，不为凑样本强制回家/微操。

R180/9113611424/69056f3：SS210.667满790/790、459/459，actionBlocked=false、disarmed=true、fountain invulnerability=true；实际safePoint(4010.083496,-6376.060547)→同一Move，211.667位置已离出生点；212.333普通回线TP→215.333落地，224.067首个波兵/敌DK电击及普攻。一合格机会有实际离泉和回波实效，但后续用了独立正常TP，未证明节省多少时间/金钱；只有一局一机会，不满足两局三机会门槛。WK495.80为channel/actionBlocked=true、disarmed=false，正常未抢TP，不误算第二例。
