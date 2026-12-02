# LANE-CREEP-EXECUTION：实际订单之后的只读证据合同

R187行为0988797首WK31.2资源stage确有发令/进展，34.667–46.667却固定；40.833–45.467近点反复真实Move后action2/q1→下一query action1/q0。R185另有DK62–68近点不动但最后收刀的正常边界；本局WL68.015/DK92.832实际移动、WK150.623/DK152.742不动，不能再猜统一100/128容差。当前无法唯一排除其它Lua入口清除/覆盖、引擎动作完成或碰撞。新候选只补缺失观察，不调整资格/危险/距离/动作政策，不将一局诊断记验收。

## 唯一权威和只读范围

- 原IssueQualifiedLaneCreepMove仍唯一负责这一资格链的Move与真实ohaLaneCreepApproachLastOrder。新诊断副本不得被任何策略读取，不影响旧票期限、当前任务、目标、优先级、取消/交接或已有日志节流；不创建第二执行器，不清令、不重试、不续票。
- TraceLaneCreepExecution默认false、专项true，同时要求既有TraceEngineDispatch和TraceSideLaneExit；仅游戏钟[0,150)且实际本职责Move已发生后的原有有界receipt窗口。装载时关闭则callback函数identity保留；装载后动态关闭只保证零新增API，0新增时钟/actor/API查询；无实际票不扫描场景。
- 现有实际Move之前记录上一诊断票状态，Move之后登记actor-local单调订单ID、真实receipt已有且finite的issuedAt/expires/purpose/target字符串（不能用now+2.5补期限）、origin/actualnativepoint及requested（含Z若已有）。诊断副本在原权威票被清除/替换后仍保留到原固定expires，记录authority=same/nil/replaced，不写回原票。不观察隐藏目标状态、不查询新风险、不改变原point或伪造成功。
- 在最终Lane GetDesire/Think/OnEnd，以及AbilityUsageThink/ItemUsageThink回调entry/exit沿同ID记录当前mode/action/q、q>0时可安全尝试GetQueuedActionType(0)、自身XY/距actualpoint、原权威receipt是否同一对象、施法/channel/TP/root/stun状态。GetDesire只查询，观察不建可执行票；engineMid/engineSideCore原Think=nil保持nil。
- 所有返回值（含中间/尾nil）原样保留，原回调只调用一次，原异常原样传播。只对诊断getter/emit做隔离，观测缺API/error写unknown或跳过，不能吞原决策异常。generic的global和X导出必须引用同一wrapper，禁止双包/双调用。
- 每次原callback调用分配只读callSeq；entry快照必须随发生变化的exit一起输出或成对留存，不用前一个callback的样本冒充本次entry。原异常可保留entry而无exit，不能为了配对重抛改变错误。
- entry/exit须核闭包bot引用；RefreshBotHandle只由原回调执行，exit若actor引用已换只记录actor-replaced/unknown，不将新bot状态挂旧票。
- 同ID的mode/action/q/authority或受保护状态变化立即记录，普通位移最多每0.5秒采样；不用XY变化让每帧全量打印。明确entry→exit变化只能定位在该回调内，两个callback之间变化不能硬归引擎。覆盖前后的原point、cleared/source若未知保留unknown，不靠缺日志声称唯一原因。

本轮冻结的有限边界：到期副本仍留在诊断缓存，所以已安装wrapper的后续调用会多读一次DotaTime以拒绝过期或150秒后的采样，不读实体状态、不打印、不延长期限；默认关闭及无诊断副本仍零新增API。日志header仅两位游戏秒，精确关联用同actor订单ID和本次callSeq，不能补写五位小数的回调时钟。它没有覆盖所有其它模式/原生生产者，两个观察回调之间的变化仍未知。这些只读限制不当作策略已修或完整性能验收。

## 反证、检验与下一局

真实Issue消费者反证：旧回调一次/原Move一次/原返回/原发令point和顺序不变、查询不登记诊断票、无权威票也无取消、必要施法与旧拒绝不发新Move。纯观测验证off identity/零查询，0–150边界、固定deadline不续、同tick不同订单ID、不改权威/旧票表、nil返回/异常、getter缺失/失败和日志失败不影响原回调。

干净候选Lua5.1全套check:offline、语法和diff，不构建；排除他人hero_warlock.lua和参数测试。代码/回归/专项配置单独推送，合同/预登记另提交；记录准确候选SHA和全部哈希，行为策略仍基于0988797，新增只是观察。下一10分钟局先核4x/cheats实际值，取5/10共同样本后root手动结束、保留客户端。至少10带钟双路窗、全部死亡和完整actions停位归档推送，才允许再改行为或开下一局。

本次区分假设：若同ID在某个Lua callback entry仍Move/q>0而exit已idle/point改变，优先查该callback里原有动作；若所有已覆盖callback entry之间消失，仍需补未覆盖生产者或客户端API验证，不直接认证引擎故障。若有真实持续Move而位置不变，查局部导航/目标点与单位碰撞，不从point可通推出实际可执行。实际首失败点证明后，才按止补丁规范重写最小完整执行交接职责；不拿观测提交数作已修数，不放宽风险求好运。

## R188实际观察，尚无执行故障验收

[9113913683](BOT_MATCH_REGRESSION_9113913683.md)完整代码6a009c3、策略仍0988797。因控制读回失败约221秒提前QUIT/重启，无5/10截点，不计稳定或胜负；不能把这一早流视为完整复现R187长停位。

1890真实打印，288actual registered均可唯一关联原订单，674本次entry/exit全配对；145条q>0读到queue0实际2/6/4，getterErrors全'-'，原期限未变化。三组回调内Move→Idle均可与原有control/recent-unseen取消互证。260组只改变authority而不改action/q，SS清票后仍到点并实效，WK近终点约8.5后idle且收35，均反证“清票或idle就是取消失败”。跨callback的WK58秒缺口保持未知；并未覆盖其它模式和全部原生生产者，不以缺日志宣称引擎故障。

只读接口和配对有真实观察，不等于导航、收益或局内控制已验收。下一局必须先可靠核4x/cheats与截止操作，再按明确区分假设复核；不以当前证据新增Move API或阈值补丁。
