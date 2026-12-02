# 信使在途安全：初次整程资格与实际短段复核

R186/9113865972/f0e87f8：SN86.5真实发货，88.0在距己泉约599的(-6657,−5738)被delivery-route召回，recipient(-221,109)；local可见英雄/LastSeen均空，完整routeFoes新出现敌SN5。原在途门重新审约8695全程，随后多次同类召回；大药80.0首stash引用至512.166实际应用至少432.17秒，鞋280.0首stash至512.5主包232.5秒。完整subreason曾被吞，不能臆称哪个返回已直接打印；近英雄空不代表所有类风险为空。

此前有限线段/路线与重试修复已实际加载，多局仍无及时交付，按止补丁规范冻结改850/加重试等待。最小职责为**已实际DELIVERING时，由同一既有owner按实际短段风险决定是否继续/召回**，不是取消安全或另建配送者。

## 固定合同

- `TestCourierInflightSafety`默认关闭，专项开启；关闭成对恢复f0e87f8原在途判断，不改初次stash/carry派发的完整safeCargoLeg与原重试门。不是忽略尚未派发整程风险。
- 新范围只在引擎已报DELIVERING。使用原0.9秒真实extrapolated实际短段，同一次观察复用可见/最近目击接触与现有近期courier-loss走廊；来源、actor/contact/reach仅透传原已求结果，不由Trace再算一次。不因远端收货人附近未来敌位变化，在基地立即反复召回。
- 保留原实际被锁定/塔兵攻击检测、受威胁回召、收货人死亡/TP、原回召CD及burst/现有特殊任务保护；不要加入英雄/对手例外。原近基地保护范围以现有逻辑为准，不能据“local heroes空”删除其它真实危险。unknown/不可得实际短段不当safe；过去损失仍按实际短段核，不偷偷删团队记忆。
- actual短段安全只准许既有已派发命令继续，不证明整程安全或已经交付。执行仍是原ActionImmediate_Courier，拒绝/真实回召/位移/到主包或间隔内即用分别记录。getters查询不造新任务、不新增第二份TRANSFER/RETURN执行器。
- `ohaLaneSupply`紧急流程的已载且DELIVERING分支也必须复用同一次review的路由子门，否则deliveryTime会第二次用远端fullleg召回。只迁该在途路由部分，特殊deadline、库存、recipient-exposed和tower资格保留，初次/其它state仍全路；原ETA估计不因短段许可被冒称整程已安全。
- 可见敌先CanBeSeen，最近目击仅公开位置，未见caster/敌HPMP等不读。安全量/窗口保持原实现来源，不改风险半径来求通过。

## 反例、回退与实际验收

旧真实在途消费者先复现“仅远端SN命中fullleg、actual短段可观察无接触而基地附近被召回”；新同输入继续原已发命令、不重发TRANSFER。反例：实际短段可见/LastSeen接触、近期loss、targeted、收货人死亡/TP或短段缺失仍按原owner返回；initial fullleg仍拒；其它state与开关关闭原序保持；透明错误原因不增加查询/读隐藏状态。最近英雄空不当全类safe替身。

完整干净Lua5.1全套/语法/diff，不构建，行为及回归和文档分开提交推送，冻结后10分钟观察。独立trip看派发→持续进展→真实送达/瞬用→下波资源及信使损失，不按打印或Action返回成功验收。至少两可比局三合格trip、2/3真实有效交付且无同结构/明显新信使损失；两路经济门槛独立。窄回退关闭本开关，基线f0e87f8/92DBC154…，不重置其它agent改动。

R187候选0988797312c48a502867ae5455b30bd5f8a8994e已推送：真实旧在途消费者红例、新101检查及四项相邻信使回归通过，独立审查无阻断；最终干净Lua5.1全套409语法/diff、431文件冻结一致，不构建。Review只存当轮观测引用，urgent验证同bot/courier/state/clock/实际对象，不接受伪造或旧review；初次planning无review仍全路，实际已载却漏review拒绝。未取得本候选实战交付，不关闭职责。
