# 原资源目标的原生精度执行

R202/9114845783/3fb898d，前150秒执行细诊断有51条在受理后变idle、原点位移≤2且离实际目标仍>30码：WK18、DK33，目标跨度94.225–149.268。重复调用不算51次独立机会，不外推全10分钟执行率。DK0:55.07 Move/action2/q1/queued0=2，0:55.13原资源authority仍同一条却idle/q0；0:54.60–1:11.60实录固定原点满血。原始`native-move-distance-audit.json`和全部actions保留。没有据此排除其它Lua环境或路径原因。

一手[dotaservice开发笔记](https://github.com/TimZaman/dotaservice/blob/master/NOTES.md)记录过旧API小距离目的地量化；[ModDota原生声明](https://docs.moddota.com/lua_bots/)区分bot-pathfind的MoveToLocation和MoveDirectly。旧笔记不是6999保证，不能把150或250写成战术常量，也不能把目标延长到敌人身后来凑原生步长。职业对线前的精细走位依赖这一层兑现。

## 最小职责及反例

- `TestSideLanePreciseResourceMove`默认false，先仅在前10分钟主Lane、边路近战核心的原setup/fallback实际point试验。原目标、分段几何、2.5秒资格、危险/战争迷雾、cast/TP/撤退和资源所有权均保留。中路、辅助、真实last-hit/firing、其它模式和长路不迁移。
- 既有Issue先重新核过同一actual point与真实可见creep，才考虑精度方法。用自身原生bounding radius构造中心和左右边界的有限直线走廊采样，间隔≤自身radius；最多30个点（明确API预算，不是敌距离门）。任一点不可见/不可通/高度不同、getter不可用/异常、未知半径或超出采样预算，保留原MoveToLocation。不能用两个端点可通冒充已核整段，也不声称离散采样形式化证明动态碰撞永不出现。
- 仅走廊也通过时由原Lane唯一Submit选择MoveDirectly，发向原先已核的同一个native point，不延长、不跟随单位、不新增导航owner。实际方法、走廊理由/样本数进入原order日志。同点direct正在进行时先对原点 fresh资格，再沿用原receipt到原到期时刻，不因查询或重复命令续票。
- 风险或目标变化仍重新否决，并能取消自己尚在运行的direct；其他施法、TP、排队或新owner保持保护，不能用旧receipt停掉新的同类动作。原生direct也可能失败；失败只记录实际未兑现，不把重复发令或正补变化当路径已修。

先以真实J适配→原Issue→真实LaneMoveOwner做配对回归；边界fixture仅模拟R202的受理后无位移信号，不能自称重现引擎。覆盖原点不变/实际method/同点期限不续、危险取消、其它owner、走廊中间及侧边阻挡/未知、开关off、长路/辅助/中路/last-hit保留原路。

首局分母是原资格和走廊都合格的独立近资源接近，按目标/连续工作窗合并重复查询；看实际方法→位移/进射程→下一波首效和5秒伤害，保留受压拒绝及高血兵等待。与R202同配置对照。原生精度假设未证实前不写已修；按原两场三机会/2/3实效及更严阶段门槛关闭，关闭本开关回退。

R203/f542328[实测](BOT_MATCH_REGRESSION_9114902382.md)：原生类型3及25.586码小步到原XY、199.205码段的真实前进已见。前150秒153注册中50有同receipt进展、23见≤1码；其它被替换/缺观察，不作成功率。完整10分钟302条direct order不算302次独立机会。经济NW−4125、源差−4001仍失败；同setup旧段未到即换新前段或pressure-rear，WK首波109令/71换向。精度已有局部位移，未通过资源工作验收，保持默认关闭，不能推广或声称根因全修。下一项是原实际段的完成/释放，与原生API身份分别留证。
