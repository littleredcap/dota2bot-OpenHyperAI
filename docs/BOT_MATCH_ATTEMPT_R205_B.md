# R205-B启动中止：客户端登录恢复，本地服务器仍未认证

2026-12-03 UTC+8，原A尝试已归档后，通过Steam库“开始游戏”重启Dota，05:06:44`CClientSteamContext init ok, logged on = 1`、05:06:49收到GC Welcome。1600×900有边框、显示分辨率未改。重建同一私人本地主机镜像房，真人在独立广播、十个比赛席和教练席空；重新临时挂载同一冻结候选，05:09:15点击开赛。

本地05:09:16`SteamGameServer_Init() OK, logging on to Steam`，随后网络库断言`m_hSteamPipe == 0`、AuthStatus仍invalid/Waiting；05:09:19明确无法连接Steam，证书reason5005。05:09:22服务器请求7450发生在GC连接建立之前；之后5005重复。客户端登录成功与本地服务器认证分属不同回执，不能互相替代。R204正常启动04:18:12会收到服务器steamid、Requesting cert和OK，本次未见。断言与连接失败同时存在，但未证明断言是根因；不能把它写成Bot脚本故障或网络具体配置错误。

无新比赛ID、选人、PRE_GAME/游戏钟或完整录像，05:12:27人工F11的BY_USER已确认（原生接口回执05:12:29.590）。两次启动均不计有效对局、胜负、经济或稳定样本，不虚构死亡/对线窗口。不是已经打完第205局。下一恢复步骤是检查Steam会话/本地服务器认证，不重复无差别重启Dota或修改Bot阈值。

行为仍`6d0452da57bfad7d372cc8475cfbdcd0a0c23242`，Bot311清单`55763025339F92E4D7930D6A6DD21671EC61ED2B437C971E1015800DB7D60877`、配置`DF000454B8B7D5906F7455C0930E84327BCE299651D729CE701AFB880F5CCBA7`、对手76清单`2B9536A2F806942DAE2023D2A02683FF0ABBE2352958220A25F4C17D398CFD37`。build6999/Source11286306，隔离429 Lua语法/113 Lua入口/2 JS及Ward92通过，不构建。他人修改排除。

`temp_build/r205-preflight/attempt-B.json`保存原日志`console.log`的登记偏移144452；独立完整slice189643 bytes，SHA256 `1a961cd6300b62f6b81340ad4d19df6a3d2fc854347e579929fd1a950ba3f3ae`，另存`start-journal.attempt-B.json`和`attempt-B-connection-read.txt`。A记录完整保留。临时联接/外部配置/选择器已恢复，bots_example保留；有效R204录像和归档日志未覆盖。

故障编号 `CLIENT-STEAM-SESSION` / 开赛须取得本地服务器认证与本局ID/负钟 / R205-B、05:09–05:12、6d0452d / 客户端Welcome→服务器Init→认证失败→人工中止 / 断点在服务器会话，无Bot决策样本 / 本goal-turn内第二次启动失败，不冒充跨三turn阻塞 / 未完成实战、继续恢复 / 下一项Steam会话恢复及明确AuthStatus OK后重试。

## 中止后的恢复记录

已正常退出Dota，再用Steam菜单正常退出Steam；经`sky.launch_app`启动Steam、Steam库“开始游戏”启动Dota。Steam创意工坊任务持续0%、网络/磁盘均0，已仅暂停这一条Dota工坊任务，未改全局更新策略；暂停后再次核76个对手文件哈希全部未变。`content_log`表明是Workshop Reconfiguring/Running Update，不把它说成客户端build已经升级；steam.inf仍6999/11286306。暂停更新是否与服务器认证故障有关未知。

05:19:55新客户端logged on=1、05:19:59收到GC Welcome，原1600×900有边框大厅可见。当前Dota窗口83431022、Steam113118114，客户端保留；**尚未开C尝试或验证新的本地主机服务器认证**，不声称实战已恢复。`steam-restart-recovery.json`记录过程。stage状态restored，A/B journal与slice完整保存，旧watcher均已结束，无后台对局/计时器。下一轮从此大厅和同一冻结候选继续，不重复旧离线总审。
