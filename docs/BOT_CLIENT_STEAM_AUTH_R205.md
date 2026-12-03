# R205开局阻塞：匿名服务器的代理通道

2026-12-03 UTC+8。本页归并`CLIENT-STEAM-SESSION`，不是新对局。R205-A/B/C均有独立中止报告，缺比赛ID、选人、PRE_GAME、游戏钟与完成录像，排除全部有效局/胜负/经济/稳定性样本。最新Bot行为`ff13d1111b7fd5f5174015fb4f94d40ed4877be1`已推送且隔离检查通过，尚未实战。

## 当前已确认的断点

- Steam客户端日志`connection_log.txt`：05:16:02成功建立香港CM WebSocket连接，05:16:03用户会话LogOnResponse OK；Dota客户端05:19:59也取得用户steamid证书OK。
- **匿名比赛服务器有另一份`connection_log_27015.txt`。** C尝试05:30–05:35仍是`[A:1:0:0]`，目录`GetCMListForConnect/?cellid=33&qoslevel=2`失败、无NetFilter CMs，WebSocket节点探测全部失败，ConnectFailed c8、终端地址0.0.0.0:0，直到05:36:03手动中止；IPv6 HTTP探测同时记录系统代理127.0.0.1:7890。不能拿已登录的用户会话证明这条匿名会话已登录。
- 正常R204的同份匿名日志：04:18:11有真实Tokyo CM地址与ConnectionCompleted，04:18:12取得匿名服务器身份并LogOnResponse OK。失败发生在Bot选人、对线决策之前，不能当成新Bot性能回退。
- 只读确认7890当前由FlClashCore监听，Windows系统代理开启、无PAC；`api.steampowered.com`和Steam CM域名当前不在代理绕过范围。端口有监听不代表其对这些目标能完成TLS。
- **同URL、同次诊断只改变curl的请求路径：** `https://api.steampowered.com/ISteamDirectory/GetCMListForConnect/v1/?cellid=33&qoslevel=2`直连HTTP200、10344字节、合法JSON含54节点，约0.88秒；显式经127.0.0.1:7890则约0.13秒TLS握手失败、无HTTP响应。请求无账号凭据，没更改系统网络。仅在这两次公开查询中使用curl离线撤销检查best-effort，继续验证证书链，未改任何全局TLS配置。

以上支持把后续修复集中到匿名服务器目录/连接的代理通道；**尚未经代理例外后的实际服务器登录验证，原因不能写成已完全闭合或开局已修复。** [Valve服务器API](https://partner.steamgames.com/doc/api/ISteamGameServer)的BLoggedOn与服务器登录回调也独立于用户会话。不会依据2023旧用户重装Steam的建议重装本机或替换DLL。

## 本体文件校验与客户端恢复

先备份76个对手文件、客户端关键文件哈希及当前console完整副本；root Bot联接、bots_example、外部临时配置缺席已核。通过原生Steam库属性启动文件完整性校验，06:31:38起，已观察2→24→57→95%，最终**全部8580文件验证成功**。对照前后steam.inf、steam_api64.dll、dota2.exe和速度cfg均无变化，76个对手文件也未变；build仍6999/Source11286306。不是发现并修复了损坏组件；不运行项目构建。

校验期间正常关闭客户端，完成后已用Steam库“开始游戏”重开：Dota窗口44962028，Steam窗口113118114；06:38:49客户端logged on=1、06:38:54 GC Welcome及用户证书OK。1600×900有边框大厅可见，系统显示未改。没有开始D尝试，也没有新匿名服务器认证回执。

## 待授权的具体操作

只在Windows系统代理绕过列表**追加**`api.steampowered.com`和`*.steamserver.net`；保留代理开启状态、服务器127.0.0.1:7890、所有已有例外、节点及其它规则。变更只针对这些Steam域名，使使用系统代理的程序访问它们时直连，不声称仅对Dota进程生效。原值和拟合并值已在本地备份，尚未应用。该范围超出用户此前“Dota客户端的一切操作”授权，已单独请求确认；没有以等待时间代替同意。

授权后以原生设置界面追加并读回，重新验证两个目标确实绕过系统代理；必要时从Steam重开Dota使匿名组件读取新配置。复测必须见到**新的匿名服务器身份/LogOn OK、本局ID、十Bot与分路、负钟4/true**，才算恢复可比对局。仍失败就保留新的目录/连接日志，不用相同启动反复刷样本。

下一候选`temp_build/r205-preflight/stage-next-D.json`只做了准备：行为ff13d11、冻结`r205-ff13d11`，311 Bot清单`9225EF6C0D93E72AFC89123B3561E9CF1E57E31EBFEF2BE024CC4FC0E168F16C`，配置`84F6A6519643F18F9A85DD1CFF0279593F3B28718D3DF167D764CEE035F0FB92`，500非文档内容与干净检查一致。**实际stage.json仍是已恢复的6d0452d/C**；准备D时先保存A/B/C原件，再将新配置/清单与阶段元数据成套更新，重新登记本客户端的日志偏移，不复用C的旧offset。无活动watcher或比赛。

`CLIENT-STEAM-SESSION / 本地主机匿名Steam会话须完成认证及建局 / R205-A/B/C、6d0452d；当前ff13d11未开 / 用户会话正常→匿名目录/CM连接失败→公开目录直连成功但代理TLS失败 / 首断点已缩到匿名网络通道，代理例外后的恢复实证缺 / 同一开赛阻塞跨连续三个goal turn；本轮完成了文件校验和对照诊断 / 等待系统代理例外授权，实战未恢复 / 授权后只改两条Steam域名例外，保留原设置，核新匿名身份/真实开局再进入10分钟验证。`

## 本地证据

2026-12-03 09:41续接状态：客户端当前没有运行，Steam从09:07起正在下载Dota本体约3.309GB更新，原生界面已见67%且content_log持续约11.7–11.9Mbps；不是新比赛或下载0字节。已安装SteamBuild27041011、目标27101949，实际完成后的引擎build/patch仍须重新读取，不以旧6999填新局。Windows代理例外仍未授权、未应用；用户询问“开局认证”不构成系统代理授权。这里的认证是本地服务器连接Steam后台的自动会话流程，不是人为追加的开赛审批，不需要用户提供账号或验证码。

最新已推送代码7e86df2只给既有勾兵加有界发令取证，策略仍ff13d11，尚未实战。新成套草案`stage-next-D-observed.json`状态为`pending-client-update-not-staged`，311 Bot清单`751B13C84C9809D5FA97456A632811F757899C67B81454CC4CE8D4544D3BC83E`、配置`B71CB83D09EF92C229816B5FC06174A637C2776E4E667AC6E1518E86E6F87FB1`；旧ff13d11草案已标superseded。实际stage.json仍为已恢复的C/6d0452d，未开始D；更新完成后按实际新文件重核，禁止直接激活带旧build的草案。

`temp_build/r205-preflight/client-verify-recovery/`保存before.json、76文件原始备份、validation-result/progress、console-before-relaunch（2087814字节，SHA256`680b7870cfe3642bdc35954107b16b4dbba825c061999ec37ac78805e204f9cd`）、gameserver-connection-C、cm-list-direct/proxy及headers、路径比较JSON、代理原值/合并方案和重开登录回执。代理原值仅本地保存，不提交网络配置或账号材料。C独立slice、BY_USER及完整R204原始录像/日志均保留。

12:59:28 再试时，沿用原有代理设置，Steam 已安装新客户端 7004。日志确认本地主机服务器取得 Steam 身份与证书，随后 [R205 实战](BOT_MATCH_REGRESSION_9115396374.md)完成十分钟取样。更新与本次 Steam 重开均发生在成功之前，单次恢复无法分辨各自作用。
