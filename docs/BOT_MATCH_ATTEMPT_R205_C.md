# R205-C启动中止：完整重启Steam后服务器认证仍失败

2026-12-03 UTC+8。A/B均先归档，B后正常退出Steam及Dota，经Steam重新启动客户端；05:19:55客户端logged on=1、05:19:59收到GC Welcome。本次重新建本地主机私人镜像房，独立广播非教练、比赛与教练席无真人。1600×900有边框，未改显示分辨率。只暂停了持续0%的Dota创意工坊更新任务，未改全局更新策略；311个冻结Bot文件和76个对手文件逐一复核未变，build仍6999/Source11286306。

登记启动UTC为2026-12-02T21:29:58.729454+00:00，当前console.log偏移456029。05:30:07服务器开始SteamGameServer_Init、05:30:08返回OK但仅到logging on；随后m_hSteamPipe==0断言，AuthStatus invalid/Waiting；05:30:09证书reason5005、Dependency unavailable。之后每30秒继续报未登录Steam。客户端Welcome不能代替本地服务器认证成功；正常R204有服务器steamid和AuthStatus OK，本次没有。断言与认证失败并存，尚未证明具体因果，也没有证据将其归为Bot逻辑故障。

05:30:08出现冻结Bot配置标记，但这是GameInit载入回执；客户端只到STATE_INIT，没有选人、PRE_GAME、实际游戏钟或新比赛ID，SourceTV仅启动监听且未完成录像。没有有效对线、伤亡或经济样本，不能编造10个窗口。05:36:03人工F11，当前偏移后的四条BY_USER已确认。C与A/B一样是启动不完整记录，不计有效局、胜负或稳定批次。第205局仍未实战。

候选行为`6d0452da57bfad7d372cc8475cfbdcd0a0c23242`；Bot311清单`55763025339F92E4D7930D6A6DD21671EC61ED2B437C971E1015800DB7D60877`，配置`DF000454B8B7D5906F7455C0930E84327BCE299651D729CE701AFB880F5CCBA7`，对手76清单`2B9536A2F806942DAE2023D2A02683FF0ABBE2352958220A25F4C17D398CFD37`。此前隔离429 Lua语法、113 Lua入口、2 JS及Ward92检查通过；本次无代码变更，不重复构建或把离线通过当实战收益。他人两份修改未加载或提交。

证据在`temp_build/r205-preflight/attempt-C.json`、`start-journal.attempt-C.json`、`attempt-C-console-slice.log`、`attempt-C-connection-read.txt`；完整独立slice343893字节、SHA256 `62feb86cf3aa607cfecf23a5404122818a487de300e96ae9b84390fd471df6ab`。A/B原始证据均保留；有效R204录像与独立日志未覆盖。临时联接已恢复到工作区bots、外部临时general.lua已移除、对手选择器恢复，bots_example保留；旧watcher已停止，Dota客户端保持打开。

故障`CLIENT-STEAM-SESSION`仍在开赛前的服务器认证门。A/B发生在前一goal turn，本次C为连续第二个goal turn；不是三次启动就满足三个goal turn阻塞门槛。没有新恢复依据前不盲目重建第四个房间。继续只读核查服务器认证与网络状态，并推进R204勾兵后实际兵线/补刀收益及公开战术资料核对。内置与连接器网页检索均报传输连接失败，未获得新官方故障说明或同补丁职业录像，不能冒充已查证。
