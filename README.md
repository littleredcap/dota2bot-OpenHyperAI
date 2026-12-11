# OpenHyperAI：天地星参考基线

本分支 `codex/tdx-baseline-7.42` 使用天地星工坊1627071163的76份Lua运行文件，其中53份为英雄脚本。OHA原分支和Git历史保留；不加载OHA的旧对线controller、资源预约或恢复交接。

- 原始逐字节导入：`cfdb7818edfae55e7b6ac185b949a91848788ea3`。
- 当前Bot代码提交：`03e0e562b5c394acfef0cb9ff2ad5583fa3c14e2`；后续文档提交不改变Bot版本。
- 普通Q与短退公开观察交接已重写，810行为／114语法及严格来源重放通过，尚无新实战；继续补控制观察输入。[修复与弹道复核](docs/BOT_LANE_EXIT_CONTACT_MEMORY_20261211.md)。
- 第三方脚本来源与许可状态：[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
- 来源和全部原始/活动文件校验和：[reference-source.json](reference-source.json)。原作者文件头署名保留。
- 在原始兼容处理及默认神杖/魔晶暂缓政策之上，已完成[T01–T15版本兼容修复](docs/BOT_TDX_COMPATIBILITY_FIXES_20261207.md)。
- 已完成[F01–F07五英雄修复](docs/BOT_TDX_FIVE_HERO_FIXES_20261207.md)，包括术士机会仲裁和跳链起点；小Y未适配魔晶加入默认购买暂缓。
- 已核验[其余48名英雄并修复确认问题](docs/BOT_TDX_ROSTER48_AUDIT_20261207.md)，覆盖75套不同方案的前15级加点。
- 已完成来源、依赖、91份语法、148项行为及265个角色构筑检查；已完成[固定五英雄首局10分钟验证](docs/BOT_MATCH_REGRESSION_9125440052.md)，全队资产差−1,203；其余48名尚未实战，不代表53份英雄脚本已完整适配7.42。

设置 `LUA`、`LUAC` 为Lua5.1解释器与语法检查器后运行 `npm run check:offline`；完整Git历史下可运行 `npm run check:baseline-origin`核对原始提交。此分支为纯Lua，不运行TypeScript构建；旧TypeScript和旧tests仅是OHA祖先资料，不是本分支验证结果。

详见[基线说明](docs/BOT_TDX_BASELINE_7_42.md)和[53份脚本核验矩阵](docs/BOT_TDX_HERO_REVIEW_7_42.md)。新的真实对局仍按既有归档规范记录，保持当前固定对手与配置、10分钟取数/断开、4倍速、有边框四分之一窗口、普通观战和保留客户端。

英雄覆盖按专用脚本统计：原OHA为127名英雄及1份熊灵脚本；当前天地星包为53名英雄的专用脚本。OHA额外74名英雄及熊灵脚本尚未迁入本基线。这不表示天地星只能选择53名英雄。
