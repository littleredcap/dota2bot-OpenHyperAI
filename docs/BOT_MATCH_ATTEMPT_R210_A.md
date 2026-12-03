# 第 210 次测试 A 次启动｜Steam 本地主机未登录

2026-12-03，客户端 7004／SourceRevision 11300839。沿用 R209 已保存的正确房间配置，私人本地主机、独立观战，冻结行为 `3c8830ee9edddbb9340ac8c4093b320fd0ba192d`。

20:25:33 初始化已打印 Round 210 和完整行为 SHA，但本地主机连续 `OnSteamServerConnectFailure(result=3, StillRetrying=1)`、证书请求失败 `5005`、`We're not logged into Steam`。尚未获得比赛 ID、十人选人、PRE_GAME 或游戏钟。20:29:31 经原生控制台 USER 断开并完成游戏规则卸载。

启动日志 `temp_build/r210-3c8830e-preflight/startup-a.log`，SHA-256 `1edb7e4ed0e0d85156c3cd07d76b8c1dd94cb394cd3c95721b4a3738d8b312ac`。没有本次独立完成的 SourceTV 回执，无可计分录像，不计诊断完成量、胜负或稳定样本。原始宿主日志继续写在上一局后缀，保存的切片从 Round 210 初始化开始，不能当成上一局新增比赛。

文件恢复回执为 `startup-a-restore.json`。为恢复持续登录失败的本地主机，于 20:31:02 正常退出 Dota，再通过 Steam 的 Dota 启动入口重新打开，已获得新窗口。房间脚本配置沿用，下次继续同候选假设。此次重启用于连接故障恢复。
