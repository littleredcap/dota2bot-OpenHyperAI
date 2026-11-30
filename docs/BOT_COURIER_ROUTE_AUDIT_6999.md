# 6999：普通信使航线的只读取证

起点是 [R138 三次同走廊损失](BOT_COURIER_ROUTE_9112496645.md) 与 [R142](BOT_MATCH_REGRESSION_9112522869.md) 11:58.67（返航后仍失去货物，约 648,−4741）。先量化第一次错判是放行、路线/接收人后来改变，还是第一个可见敌人出现时已经太晚。不同对手和不同位置沿用同一套规则，不固定拉黑一个坐标，不假设返航能取消已经飞行的弹道。

R144 代码 9d94c585367e6e0b80f0ee226741e0280c85359b，在 4dc0ad5 的基础上补充发令/在途的整条计划直线上的可见及已目击联系人（不是实际导航路线）。默认关闭的 TraceCourierRoute 不插入新的飞行条件，不改变优先级、动作、道具或航线。实战记录开关回执；按同一英雄的行程序号配对普通取仓和已载货派送的调用、实际信使坐标和主人坐标、货物/仓库价值、游戏可见/最近目击的威胁、返航指令与下一次实际状态。普通派送与有特殊补给任务的行程不可混为一谈；没有发令收据的转移不能归给普通入口。记录所有验收窗口内的成功交付作为负控制，死亡时用真实录像另核对归属和时间。

该只读功能适合随另一项短局复测采样，不影响候选行为配置。至少收集一项可重现的出发偏差或飞行中偏差，然后再做单独的可逆接管（安全交接点或延期而不是“更快返航”）。追踪成功交付和到达时间，若损失下降是因为所有信使都不发，也不算进步。

## R144: separate accepted orders, returns, and recipient transfers

Match `9112550363` has 149 accepted ordinary dispatches and 120 trips with an accepted return. Of those, 84 returned within five seconds. A replay inventory join, rather than disappearance of the cargo value, confirmed at least 15 batches / 25 items in the recipients' inventory or backpack. Direct proof was a matching handle leaving an allied courier and reaching its owning hero within 1.1 seconds and 520 units. Charge merges and unobserved transitions are not proof of failure.

For 12 of the 27 accepted `exposed-return` samples, the log listed no hero contact, courier HP was full, and nearby replay lane creeps or towers did not explain the command; neutral/summoned contacts, a difference in the predicted short leg, or a target check may remain. A geometry-only shadow of delaying rapid-repeat trips caught only four of the 149 sends in R144 and would tentatively delay an R145 trip that did not immediately return. Do not add a global retry cooldown or relax the existing retreat gate without causal evidence.

Diagnostic-only commit `c4d6fcfdaa062c2d1e8ac8708e389faf55598561` emits `courier-return-cause` on accepted returns with the existing audit switch. Reasons distinguish short-leg contact, prior damage, actual tower/creep target, tower proximity without a target, unescorted creep, recipient dead/TP and delivery-route rejection. Existing order decisions are preserved. Use it in an independent audit once the ongoing frozen mid-tower comparison permits, and keep prior behavior as the control. Next behavior gate: help get a shipment to the right inventory earlier, measured by confirmed transfers, wait time, and courier deaths; reducing return orders alone does not qualify.
