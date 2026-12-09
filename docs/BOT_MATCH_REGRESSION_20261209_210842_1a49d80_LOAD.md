# R312开局尝试B：Steam游戏服务认证失败，无比赛ID

2026-12-09 21:08:42.023，行为1a49d809d1dd3b9643bba231cc609b0932da5472，文档224c7cc，7016/source11322021。从Steam重新启动Dota后同版建房，仍未生成比赛ID/游戏时钟/实际Bot版本，未宣称4倍生效，不计有效局、胜负或经济数据。无可复盘游戏窗口，不编造10项。

这次从客户端所在环境直接读取console.log取得明确证据：SteamGameServer_Init成功后本地主机登录失败；游戏协调器未建立前发送7450；随后Could not establish connection to Steam servers，认证请求5005/Failed to connect to Steam/We're not logged into Steam。Steam客户端自身连接日志仍为Logged On，不能说用户账号已登出；失败的是游戏服务/协调器连接。没有Bot已实际加载/执行的证据，不归因新Lua施法修复。常规命令读取的客户端日志视图与直接读取的实时文件不同，后续运行态文件优先直接读取，并回存工作区留证。

已通过Steam停止本次未入局Dota，恢复原bots联接和对手选人；没有更换账户。Steam侧随后启动的新Dota进程13:14:43UTC已收到多条GC响应。13:15:43直接读取实际steam.inf仍7016/source11322021、76个对手文件哈希无差异、bots联接已恢复，客户端为有边框四分之一窗口。先归档本次，再同一代码重试，真正开局后须新ID/实际Bot版本/倍率和602秒结束。
