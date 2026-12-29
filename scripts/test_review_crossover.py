"""Offline identity and accounting checks for the six exploratory trials."""
import unittest

import review_crossover as x


def fixture(index, xy_team, xy_carry, tdx_carry):
    pr, units, lanes, teams = {}, {}, {}, {"2": [], "3": []}
    entry = dict(state="ready", unassigned=True, errors=[], loaded=[], picks={}, scripts={})
    for team, lobby in (("2", "radiant"), ("3", "dire")):
        xy = team == xy_team
        entry["scripts"][lobby] = ["1" if xy else "1627071163"]
        safe, off = ("bottom", "top") if team == "2" else ("top", "bottom")
        for j, (hero, lane) in enumerate(((37, off), (xy_carry if xy else tdx_carry, safe),
                                           (49, off), (27, safe), (35, "mid"))):
            n = j if team == "2" else 5+j
            pid, handle, slot = n*2, str(n+100), str(n)
            pr[f"m_vecPlayerData.{n:04d}.m_iPlayerTeam"] = team
            prefix = f"m_vecPlayerTeamData.{n:04d}."
            pr[prefix+"m_nSelectedHeroID"] = str(hero)
            pr[prefix+"m_hSelectedHero"] = handle
            pr[prefix+"m_iDeaths"] = "0"
            units[handle] = ["", team, x.NAMES[hero][0], handle] + [""]*7 + [str(pid)]
            entry["picks"][slot] = x.actor_name(hero)
            if xy:
                entry["loaded"].append(["code", team, slot, x.actor_name(hero)])
            lanes[slot] = lane
            teams[team].insert(0, dict(m_nPlayerID=pid, **{"m_i"+k: n+1 for k in x.STATS}))
    return index, entry, lanes, pr, units, teams, "code"


class Crossover(unittest.TestCase):
    def test_switches_and_reversed_ledger(self):
        for index, (a, b) in enumerate(((42, 8), (8, 42), (8, 8))):
            for team, sign in (("2", -1), ("3", 1)):
                args = fixture(1 + 2*index + int(team == "3"), team, a, b)
                actors = x.identities(*args)
                self.assertEqual([actors[k+".carry"]["hero"] for k in x.SIDES], [a, b])
                data = x.snapshot(actors, args[5])
                zero = {k: dict.fromkeys(x.STATS, 0) for k in data}
                d = x.exchange(zero, data)["xyMinusTdx"]
                self.assertEqual(d["carry"]["CreepKillGold"], sign*5)
                self.assertEqual(d["pair"]["NeutralKillGold"], sign*10)
                self.assertIsNone(x.exchange(data, data)["carryLaneGoldShare"]["xy"])

    def test_mismatch(self):
        for change in ("scripts", "lane", "raw", "pick", "version"):
            args = fixture(2, "3", 42, 8)
            if change == "scripts":
                args[1]["scripts"]["dire"] = ["1627071163"]
            elif change == "lane":
                args[2]["6"] = "bottom"
            elif change == "raw":
                args[5]["2"][0]["m_nPlayerID"] = 2
            elif change == "pick":
                args[1]["picks"]["1"] = x.actor_name(42)
            else:
                args[1]["loaded"][0][0] = "wrong"
            with self.assertRaises(ValueError):
                x.identities(*args)

    def test_summon_and_rebirth(self):
        args = fixture(2, "3", 42, 8)
        actors = x.identities(*args)
        names = {(a["team"], a["name"]): a["lane"] for a in actors.values()}
        hit = ["0"]*27
        hit[:9] = ["30", "DAMAGE", "", "3", "2", "npc_dota_shadow_shaman_ward_1",
                   x.actor_name(49), "", "123"]
        hit[14], hit[17], hit[23] = "false", x.actor_name(27), "true"
        period = x.harass.collect([hit], 0, names)["periods"][0]
        self.assertEqual(period["team_totals"], {"2": 0, "3": 123})
        self.assertEqual(period["by_hero"][0]["owned_unit_damage"], 123)
        proc, wk, jug = hit[:], hit[:], hit[:]
        proc[1], proc[7] = "ABILITY_TRIGGER", "skeleton_king_reincarnation"
        wk[1], wk[4], wk[6] = "DEATH", "3", x.actor_name(42)
        jug[1], jug[6] = "DEATH", x.actor_name(8)
        args[3]["m_vecPlayerTeamData.0001.m_iDeaths"] = "1"
        hp = {"106": [(60, 0), (90, 0), (120, 500)], "101": [(60, 0), (90, 0), (120, 500)]}
        result = x.lives(actors, [proc, wk, jug], hp, args[3], 0, 300)
        self.assertEqual([d["actor"] for d in result["deaths"]], ["tdx.carry"])
        self.assertEqual([d["actor"] for d in result["reincarnations"]], ["xy.carry"])
        after = jug[:]
        after[0] = "130"
        edge = x.lives(actors, [proc, wk, jug, after], hp, args[3], 0, 100)
        self.assertTrue(edge["reincarnations"][0]["postEndpointConfirmation"])
        self.assertEqual(edge["deaths"], result["deaths"])
        with self.assertRaises(ValueError):
            x.lives(actors, [wk, jug], hp, args[3], 0, 300)

    def test_stash_is_not_equipped(self):
        actors = x.identities(*fixture(6, "3", 8, 8))
        rows = [[str(t), "3", "Juggernaut", "106", "12", str(slot), "9", "item_bfury"]
                for t, slot in ((30, 9), (60, 8), (90, 3))]
        item = x.items(actors, rows, 0, 90)["xy.carry"]["item_bfury"]
        self.assertEqual((item["firstSeen"]["seconds"], item["mainSlots"]["seconds"]), (1, 3))


if __name__ == "__main__":
    unittest.main()
