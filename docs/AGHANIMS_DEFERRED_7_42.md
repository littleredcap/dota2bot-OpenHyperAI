# Dota 2 7.42 — Deferred Aghanim's Scepter / Shard Purchases

Decision: **2026-11-20**. This project intentionally stops **default** purchases of Aghanim upgrades whose new/reworked benefit under the current 7.42 rules requires further hero-specific review or missing cast/target logic (including unresolved older-version mismatches). Restore them only after mature community build guidance, verified ability behavior, and a separate consideration of economic opportunity cost.

This is a **buy-list policy**, not a blanket denial of in-game buffs, Roshan drops, custom hero overrides, or special PvN/AllShadow item presets. Do not replace missing upgrades with speculative items; keep the rest of each position's existing item order.

## Scepter defer list

For every hero below, remove both `item_ultimate_scepter` and `item_ultimate_scepter_2` from **all** default role builds. The latter (Blessing) uses Scepter as a recipe ingredient and would otherwise bypass the deferral.

| Hero script | 7.42 structural reason |
|---|---|
| `abaddon` | Borrowed Time no longer upgraded; Mist Coil now receives AoE/attacks from Scepter |
| `abyssal_underlord` | 7.41f reworked Scepter bonuses; 7.42 Fiend's Gate generates Pit of Malice only at the destination |
| `beastmaster` | New Summon Ancient Thunderhide ability; summon and creep-AI usage pending |
| `death_prophet` | Scepter moved from Exorcism to Spirit Siphon |
| `juggernaut` | Swiftslash removed; Scepter now upgrades Blade Fury |
| `life_stealer` | Scepter Infest targeting/reflection restrictions changed |
| `lone_druid` | New Spirit Bear Summon Lone Druid castable; includes special bear item builds |
| `leshrac` | Scepter-granted Nihilism was reworked into a no-target disarm and dispel; existing usage lacks validation |
| `meepo` | Dig now granted with Scepter instead of Shard |
| `morphling` | Morph Scepter echo/replicant mechanic reworked |
| `pugna` | Oblivion Savant Scepter grants charges and permits recasts |
| `sand_king` | Scepter bonus moved from Epicenter to Burrowstrike |
| `weaver` | Ally Time Lapse moved into separate Scepter-granted castable; its script has a preliminary handler but no runtime validation |

## Shard defer list

Remove `item_aghanims_shard` from default builds for:

| Hero script | 7.42 structural reason |
|---|---|
| `abaddon` | Shard was moved from Mist Coil to Aphotic Shield in 7.39; existing Mist Coil kill estimates still assumed the obsolete on-hit bonus |
| `dazzle` | New Through the Realm Nothl Projection sub-ability |
| `death_prophet` | Shard moved to Crypt Swarm with two charges and a new slow |
| `disruptor` | Shard now upgrades Kinetic Field's knockback behavior |
| `meepo` | New pickup and Fling mechanic on Divided We Stand |
| `monkey_king` | Shard changes the Tree Dance / Primal Spring jump's landing-point semantics |
| `undying` | Previously deferred Zombie Bite; remains absent from default builds |

The other five newly listed Shard heroes were changed during the initial policy pass; Abaddon was added after detecting a legacy pre-7.39 Mist Coil damage assumption. Undying was already excluded in `hero_undying.lua` and remains unchanged. Heroes not listed here may still buy their existing Scepter, Blessing, and Shard entries; this is not a blanket ban.

## Implemented changes and safeguards

- Removed **22 direct Scepter**, **41 Blessing** and **21 Shard** entries across **17 unique hero files** (84 active entries across these passes). The separate prior Undying Shard removal is not counted here.
- Role aliases, such as Juggernaut's shared build, inherit the updated purchase list. Lone Druid's separate `pos_1_w_bear` list was also updated.
- `bots/item_purchase_generic.lua` builds its purchase queue from the hero's `sBuyList`, so removing the upgrades from those default lists prevents the normal queue from buying them.
- Added `scripts/check-deferred-aghanims.js`, exposed as `npm run check:deferred-aghanims`. `npm run build` runs this check before TypeScript-to-Lua generation. The check covers the specified default role build sections and will fail if a deferred purchase is reintroduced.
- Custom `Customize/hero/*` overrides, optional game modes, manual purchases, scripted bonuses, and Aghanim rewards are outside this default-build guard. These may still grant upgrades.

## Restoration criteria

1. Reliable community guidance has converged on the hero upgrade's purpose, relative purchase timing, and common alternative items.
2. For newly granted **active** abilities: verify handle names, behavior flags, cast types, target legality, charge/mana/cooldown interactions, and actual Bot API use. For reworked existing abilities: verify that the bot's priorities still make sense.
3. Validate with game logs and multiple representative matches. Distinguish technical cast success from in-game value.
4. Restore purchases **by hero and position**, not all at once. Remove that hero from the corresponding deferred guard list, update the buy-list(s), and re-run `npm run check:deferred-aghanims` and `npm run build`.
5. Record the reason, patch version, and observed benefit before restoring either the Scepter or its Blessing.

## References

- Valve 7.42: https://www.dota2.com/patches/7.42
- Game item recipes: https://github.com/dotabuff/d2vpkr/blob/master/dota/scripts/npc/items.txt
- Previous ability audit: [ABILITY_COMPATIBILITY_7_42.md](ABILITY_COMPATIBILITY_7_42.md)
- Previous item audit: [ITEM_COMPATIBILITY_7_42.md](ITEM_COMPATIBILITY_7_42.md)

**Not a runtime certification:** GitHub readback confirms the selected purchase entries are removed. Bot gameplay and economic outcomes were not tested in this policy pass.

## 天地星独立基线追加（2026-12-07）

F07：小Y三个默认构筑移除魔晶购买。当前魔晶提供`shadow_shaman_urnaconda`主动技能，现有脚本无使用入口且原生技能回调关闭；按未适配升级暂缓政策处理。覆盖五个角色构筑别名，不实现新魔晶逻辑。原始导入阶段的暂缓记录保留，新增删除由`compatibility_followups.json`单独重放。

48英雄核验追加：明确暂缓Lina、TA、Tiny、Viper未接入新主动的神杖/祝福，以及BH、CM、Drow、Zeus未接入新主动的魔晶。大多在原版已注释或未列默认购买；本次实际删除的是Zeus三个默认魔晶列表，未凭空修改其它出装。原始导入暂缓处理保持冻结，新增政策由后续增量与五角色构筑回归约束。
