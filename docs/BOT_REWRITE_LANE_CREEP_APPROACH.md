# LANE-CREEP-APPROACH：主Lane既定兵目标的接近资格与实际发令

状态：R183归档后的候选合同，尚未实战验收。按[止补丁规范](BOT_REWRITE_POLICY.md)固定最小完整职责。R183只是一场、多窗不是两场复现；尚无证据证明两个执行器互抢Move，不借此宣称已满足重写复现门槛。此次替换主Lane这一明确输入/资格边界，反证覆盖其后续降级，避免把一次修复拆成多个串联旁路。

## 证据、假设与边界

[R183](BOT_MATCH_REGRESSION_9113770423.md)、行为6cdfc75：DK36.53333 seq108、190.83334 seq1377实际选兵→hold-lastseen-veto→point=nil；SS34.67–48.67/156.67–172.67到线后同类停位。原GetLastSeenEnemiesNearLoc返回最近5秒近敌ID，包含当前可见者；后续hold-pressure按人数先拒，随后CanAdvance/普通fallback、侧移和塔前裁点各持不同几何。原seenID未录、后门预算未求，不把当时条件捏造成完整安全oracle。

可证伪假设：将主Lane接兵的可见/最近未见分类、既有候选资格及最终实发点收在一条新鲜判断链内，能在确有安全目标时获得接近→释放→普通线钱，而不靠多死或辅助占用核心机会。取消重复visible否决不等于允许走进控制、塔、蛇棒或骷髅群。第一次有效动作和收益仍需录像确认。

迁移仅**主mode_laning**明确purpose的边路接兵：`lane-last-hit/lane-setup/lane-fallback/lane-lateral/lane-reposition`。开关`TestSideLaneCreepApproach`默认false，专项配置开启。GetLaningCreepPosition新增显式purpose；无purpose、中路、号角前、非对线期、local override保持旧语义。GetLaningLastHitStep、尾刀预测/归属、Farm让路、override/Rejoin、塔resident与rangedprepare的独立微操不迁移；其旧point不能作为主Lane新接兵发令的免检证书。firing本来就是`{hitCreep}`，不是全列表换掉既定目标。

## 输入、候选与资格

- 每次查询只读当前公开输入：实际actor/目标/起点、可见兵与英雄、可见非英雄/在途投射物、公开最近目击ID、己方真实伙伴与屏障。先CanBeSeen再读敌位置/血蓝/能力；隐藏ID仅用已公开目击点，不读隐藏状态。当前可见ID从最近目击疑点中分类去重；未匹配/缺字段是unknown，不当0。
- 原rear/hold/压力后撤点及既有侧移/塔前候选是几何提案，不各自授权。保留原HP、实际资源资格/辅助尾刀归属、屏障、伙伴与距离约束；候选拒绝可尝试另一个有据候选。人数不代替完整风险预算；改点/裁点后必须审实际新point，wave只能是真实可见目标，不能以requested point冒充资源。
- 每个实发段检查原起点到中途/终点的可见、可通、高度、塔边界及最近未见风险。窗口沿用到点+0.8秒、最低1.6/最多2.5秒；需求超出不能截成完整安全证书，也不能按长距离偷偷套返线路由白名单。
- 风险含实际可见英雄、已锁定/明确逼近的可见非英雄与在途弹；不把正打己方兵的整波兵都假定无条件转火。沿用既有伤害门24%、双接触带控制15%、可选侧移控制拒绝及辅助共享资格的当前已知危险/直接cue保护。已知持续伤害缺乏预算时保守unknown/原受伤保护，不能依靠英雄API返回0宣称安全。各子门是否求值明确记录。
- 必要施法/channel/TP、实际待发尾刀/反补和前摇受保护；已释放攻击不按整CD永久禁走。candidate拒绝不意味着当前位置unsafe，不造ABS或新撤退任务。

## 唯一执行、降级与观测

结果区分step/in-range/protected/decline，保留原target、purpose、clock、origin、实际point、reason及已求值子门。GetDesire只查询，不建任务/租期、不发令。主Lane最后由一个局部接兵Move入口重新获取同point的新鲜资格；同clock血量、可见性、施法或目标变化不能借旧许可。只有最后资格成功后才清理该动作相关camp等状态，并记录实际Move；查询/选中不当已执行。

必须覆盖早/晚两个firing分支（包括已有approachStep）、ordinary setup/prepared、fallback/lateral/replan和塔前裁短/reposition的本职责实际出口。先行必要补反、独立消耗/勾兵/拉野及原保命优先级保留。拒绝前进允许后续合法工作，不能无条件return吞掉反补，也不能回灌到未经新资格审查的同任务旧Move。确实无安全点就明确decline/unknown/受保护；仅继续旧控制流不称后备已接手。

候选与实际发令日志串联purpose/target/最终point/原始point/clock及拒绝原因，实际未知不补字段。日志可采样但不能用行数作独立机会分母。不得新增并行执行器或按敌名称选策略。

## 先反证、再实战放权

正式测试不依赖Git历史；另留一次真实旧入口红例。至少覆盖：visible也在LastSeen但低风险可接；同几何高伤/双控仍拒；未见最近敌/未知路段拒；非英雄和已知持续效果不能被hero0抹掉；真实待发攻击/必要施法保护与释放后可移动；已有step/裁点后复审；同clock输入变化；拒绝后安全补反、单次Move、不造查询任务；feature-off/无purpose/旧正常核心与辅助归属。

用干净候选Lua5.1全套`check:offline`、语法和diff，不构建；行为及回归与文档分开提交并推送。对照R183资产−2963/经验−1471、上路源钱确定亏/下路未知，另保留R180上路领先但下路亏的正常参照。首局10分钟至少10带钟窗口、全部计分死及完整actions停位复核；主操作端亲自守截止、取共同10分钟帧后立即手动断开，客户端保留。至少两场可比局、合计三次合格机会、2/3实际起效且无同类结构/明显安全回归才可考虑关闭；双路普通源收入及15分钟稳定门槛独立，不用更多伤害/击杀替代。
