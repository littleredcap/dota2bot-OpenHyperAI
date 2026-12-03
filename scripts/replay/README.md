# 离线录像视野取证

`ReplayVisibility.java`只读取已有录像，不由Bot加载，不构建或修改Bot。使用工作区已有Clarity5.0.1及其兼容类导出指定时间窗的阵营NPC视野位图；新输出目录必须不存在，不能覆盖历史证据。

PowerShell示例（JDK已在PATH；替换比赛路径及截取秒数）：

```powershell
$replayTools = Join-Path (Get-Location) 'temp_build/tools/replay'
$binaryJars = Get-ChildItem -LiteralPath $replayTools -Filter '*.jar' |
    Where-Object Name -NotLike '*-sources.jar' | Select-Object -ExpandProperty FullName
$parserClassPath = (Join-Path $replayTools 'classes') + ';' + ($binaryJars -join ';')
$visibilityClasses = Join-Path $replayTools 'visibility-classes'
$emptySources = Join-Path $replayTools 'visibility-empty-src'
$null = New-Item -ItemType Directory -Path $visibilityClasses,$emptySources -Force
javac -encoding UTF-8 -sourcepath $emptySources -cp $parserClassPath -d $visibilityClasses scripts/replay/ReplayVisibility.java
java -Xmx1200m -cp ($visibilityClasses + ';' + $parserClassPath) ReplayVisibility temp_build/abort-r221-9116811121.dem temp_build/r221-visibility-new 480 501
```

显式排除sources.jar，避免javac隐式重编依赖；输出类与旧解析器类分开。`complete.json`必须成功写出且实际号角仅一次，才可消费`visibility.tsv`。不能把工具失败或缺字段填成不可见。

TSV使用引擎解析出的实体index定位256个uint64块：块号`index/64`，位号`index%64`。已与[原作者实现](https://raw.githubusercontent.com/whanyu1212/gem-dota/main/src/gem/extractors/visibility.py)及游戏网络字段核对。按完整hero handle选中真实本体；实体index会复用，不能脱离同帧handle／序列长期关联。缺失块是unknown。只在完整包后的tick观察，名义3tick过滤，R221实际相邻样本6tick约0.2秒；不将采样边界说成精确事件时刻。

Bot策略只能使用当时公开视野和公开最近目击，不能读取此文件或赛后全图状态。

## 停位候选

使用仓库单一入口：

```powershell
python -B -X utf8 scripts/audit-match-idle.py temp_build/review-r221-9116811121-analysis --output temp_build/r221-idle-live-new.json
python -B -X utf8 tests/test_match_idle_audit.py
```

完整`actions.tsv`决定动作是否存在，`events.tsv`仅补充类型、幻象和持续时间等细节。扩展事件缺失时保留原始动作并标归属／细节未知。资源及近敌距离只计正血量单位；仍是赛后候选，不证明Bot可见、目标可补、安全可达或应该强攻。输出另存，保留旧结果供更正追溯。不要再复制旧temp审计器作为新局入口。

停位审计的显示名表目前覆盖本专项五英雄镜像。其它真实英雄会明确报不支持，不能把未识别阵容输出成零停位；换阵容先扩展名称表及回归。视野辅助类本身按所有英雄实体导出。
