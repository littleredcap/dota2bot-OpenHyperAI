# NATIVE-RESOURCE-QUALIFICATION：紧迫资源接近与续行

## 已证断点及边界

R237/9118880658，行为22b1a8c，6:53.33：原生Lane Move，当前picker识别urgent approach；原生退离资格通过，资源距离309.6→499.5，最终GetLaningResourceStep返回hero-not-ready，无后继命令。R235–237已多次出现接触/交回后的收益遗漏，但没有完整输入证明每次都安全可收；不把采样数当合格机会分母。

静态调用链：核心GetLaningLastHitTarget在nearWindow下可以返回approach/urgent及`defer-to-core-route`；Native Resource.Plan却把接近与已持有last-hit阶段续行交给旧GetLaningResourceStep→GetLaningLastHitStep。旧规则在近期英雄伤2秒/兵伤1.5秒、HP65%、敌人在至少650码等条件下直接拒绝。普通setup及shot使用QualifyLaneCreepApproach完整风险/路径模型，资源职责没有统一资格。旧规则的存在与实际拒绝已证，历史帧改走完整模型是否应许可仍须生产反例和实战验证。

按[重复故障政策](BOT_REWRITE_POLICY.md)冻结该职责的阈值补丁。收归最小范围是**原生边路核心紧迫普通兵源接近与原点续行**，不是全局放宽旧函数、重写所有塔兵或切回全Lua补刀。a4d5519的慢移方向修复独立保留，不能当作本资格迁移已完成。

## 实施契约（已离线迁移，实战待验）

1. 仅既有NativeSideLaneTaskHandoff核心、原对线阶段、原picker同一可见近场普通资源接近，迫近尾刀保留原优先级；移动中的原生任务仍只让紧迫资源接管。无目标/保护/保留尾刀/未知输入正常无出价。禁止对手特判和迷雾外读取。
2. 规划只产出点、目标与完整资格；真正发令仍由原Roam执行器一次提交。使用现有QualifyLaneCreepApproach，不能以旧的“近来没受伤”代替未来伤害/控制/退出预算，也不能只删掉旧否决后直接发令。
3. 获取候选只针对picker原目标，不用GetLaneCreepApproach的其它远行或pressure-rear点冒充可收窗口。点要能推进到接触、可见可行、完整时窗内可兑现；无法证明则拒绝并记录原因。
4. 已接收任务只按原目标、原字面点和原期限复核；不得每帧改点或续租。到接触交给已存在新鲜shot/原生保护，不打断已经开始的普攻、施法、队列、TP或更高优先任务。
5. 未迁移的塔下特殊收兵、screen和旧模式保持原路；同一已迁移职责停止使用旧启发式二次否决，不能双路择宽或双发令。
6. 先建真实picker/完整模型/实际消费者反例：轻微近来受伤但未来完整风险可承受；相反的控制/致死、未知效果/路径、过时/变化目标、较新动作、已在前摇、静止和向资源走。确认新风险模型没有经贸易时间等回调递归进入原picker；不能用哑模型忽略这条调用链。

## 验证与状态

`63a1fb10c8d0442a44c185cd58afa53db4ef8ba9`已提交推送、945文件精确冻结；未实战。原native_side_resource获取与普通last-hit/native-away-last-hit续行复用完整模型：picker已有字面点就直接复核，没有点才以单一原target生成；再核kind/target/point/当刻clock、真实接触射程及非pressure-rear。拒绝不再尝试旧启发式；现有模型开关关闭才成对回原路。塔下特殊资源、screen及其它模式未迁移。

两轮反证与复审：真实旧picker/旧短步/完整2D模型复现近期轻伤的hero-not-ready拒绝，旧版红、新版通过；已接收点只在原点复核，禁止生成替代点。危险、可见控制读条、未知风险/路径、不可行路径、低血、隐藏、未知效果、队列/前摇、缺点、过期决定、换目标、pressure-rear、未到接触均拒绝，近战和远程核心同路。80专项、隔离126 Lua入口/448语法/2JS、diff与保护文件校验通过，无构建；现有496关键刀消费者断言也通过。复审确认完整adapter/generator没有补刀picker/交易时间的直接递归边，实际调用深度回归为1；Action_MoveDirectly只出现于旧续行订单的方法比较，不发令。日志lastHitStepModel只记录同次已评估模型，不重复预测或补读隐藏状态。

当前职责再次静态审查未再形成新的可离线复现遗漏，不把这句话外推为全Bot无问题。下一局用冻结候选10分钟验证，先确认lastHitStepModel=complete和原生退离的真实机会，核候选→选中→命令→位移→释放→兵源收益及安全代价。R237本局上/下源仍不领先，稳定15分钟批次0；不能把赛后离线修复算成本局收益。
