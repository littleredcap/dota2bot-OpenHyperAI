# R205-A启动中止：Steam会话未连接

2026-12-03 UTC+8，05:00:25已登记版本并点击开赛。客户端进入Dota加载标志，本地服务器05:00:46有Signon FULL，但没有分配新比赛ID、没有选人/游戏钟，也没有完整SourceTV录像。05:00:51起多次`OnSteamServerConnectFailure(result=3, StillRetrying=1)`，05:01:16/05:01:46证书请求reason5005明确未登录Steam；Steam界面菜单同时为“进入离线模式”，只能确认客户端选的是在线模式，不能据此证明Dota会话已联网。

05:03:54服务日志确认人工F11的BY_USER并停止本地服务器；原生发键回执05:03:57.957另存。未开启有游戏钟的比赛，4倍速尚无本局负钟读回。此项是不完整启动测试，不计胜负、经济、稳定批次，也不把缺少录像/钟写成0死或0问题。没有可供逐波复核的对线窗口，不能虚构10个问题。下一尝试前先恢复Steam/Dota会话。

冻结行为`6d0452da57bfad7d372cc8475cfbdcd0a0c23242`，文档`8b64d7c`不是实战版本；311 Bot清单`55763025339F92E4D7930D6A6DD21671EC61ED2B437C971E1015800DB7D60877`，配置`DF000454B8B7D5906F7455C0930E84327BCE299651D729CE701AFB880F5CCBA7`，对手76清单`2B9536A2F806942DAE2023D2A02683FF0ABBE2352958220A25F4C17D398CFD37`。隔离429 Lua语法/113 Lua入口/2 JS与Ward92检查已通过，不构建；他人修改排除。build6999/Source11286306、1600×900有边框、独立广播非教练、十Bot双困难配置在开赛前已核，实际十英雄未产生，不报配置已实战验证。

已保存`temp_build/r205-preflight/attempt-A.json`、`start-journal.attempt-A.json`、完整`attempt-A-console-slice.log`（从登记偏移起，含hash）、过滤阅读副本`loading-after-start.txt`及BY_USER证据`attempt-A-abort.txt`。前一有效局9114970293的独立已归档日志没有覆盖。临时冻结联接、外部配置和选择器已恢复，bots_example保留。后续同候选重试必须另存启动记录，不覆盖本条、不冒充已开第二场有效局。

故障编号 `CLIENT-STEAM-SESSION` / 开赛须有实际本局ID/负钟和十Bot回执 / R205-A、05:00–05:03、6d0452d / 点击开赛→本地Signon→GC重试→人工中止 / 首断点为Dota Steam会话未连接，未确认其外部网络根因 / 尚无本轮跨goal-turn重复阻塞 / 不完整待重试 / 通过Steam恢复Dota客户端，确认本局证据后才计有效样本。
