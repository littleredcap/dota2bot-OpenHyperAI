"""Only declared adaptations to the imported workshop source."""
import re
import hashlib
import json
from pathlib import Path
IMPORT_DEFERRED_SCEPTERS={'abaddon','abyssal_underlord','beastmaster','death_prophet','juggernaut',
 'life_stealer','lone_druid','leshrac','meepo','morphling','pugna','sand_king','weaver'}
IMPORT_DEFERRED_SHARDS={'abaddon','dazzle','death_prophet','disruptor','meepo','monkey_king','undying'}
DEFERRED_SCEPTERS=IMPORT_DEFERRED_SCEPTERS|{'lina','templar_assassin','tiny','viper'}
DEFERRED_SHARDS=IMPORT_DEFERRED_SHARDS|{'bounty_hunter','crystal_maiden','drow_ranger','zuus'}|{'shadow_shaman'}

def adapt(relative,raw):
    changes=[]
    if relative in('FunLib/jmz_func.lua','BotLib/hero_tiny.lua'):
        returned=b'J'if relative=='FunLib/jmz_func.lua'else b'X'
        marker=b'\r\nreturn '+returned+b'\r\n'
        if marker not in raw:marker=b'\nreturn '+returned+b'\n'
        end=raw.rindex(marker)+len(marker)
        tail=raw[end:].lstrip()
        while tail.startswith(b'--')and not tail.startswith(b'--[['):
            tail=tail.partition(b'\n')[2].lstrip()
        assert tail.startswith(b'--[['),'only a nonexecuting comment appendix may follow the module return'
        raw=raw[:end]
        changes.append(dict(kind='remove-nonexecuting-nested-api-comment'))
    if relative.startswith('BotLib/hero_'):
        hero=relative.removeprefix('BotLib/hero_').removesuffix('.lua')
        blocked=[]
        if hero in IMPORT_DEFERRED_SCEPTERS:blocked+=['item_ultimate_scepter','item_ultimate_scepter_2']
        if hero in IMPORT_DEFERRED_SHARDS:blocked+=['item_aghanims_shard']
        if blocked:
            text=raw.decode('utf-8-sig');start=text.index('local tOutFitList')
            end=text.index("X['sBuyList']")
            body=text[start:end]
            for item in blocked:
                pattern=r'(?m)^[ \t]*[\"\']'+re.escape(item)+r'[\"\'][ \t]*,?[ \t]*(?:--[^\r\n]*)?\r?\n'
                body,count=re.subn(pattern,'',body)
                if count:changes.append(dict(kind='deferred-default-purchase',item=item,count=count))
            raw=(text[:start]+body+text[end:]).encode('utf8')
    for filename,kind in [('compatibility_742a.json','7.42a-compatibility'),
                          ('compatibility_followups.json','hero-followup-compatibility'),
                          ('compatibility_lane_safety.json','r296-lane-survival'),
                          ('compatibility_sniper_lane.json','oha-mid-sniper-transfer'),
                          ('compatibility_r297_safety.json','r297-public-threat-admission'),
                          ('compatibility_rune_lifecycle.json','r299-rune-lifecycle'),
                          ('compatibility_lane_poke.json','r300-lane-poke'),
                          ('compatibility_rune_approach.json','r302-rune-approach'),
                          ('compatibility_word_effects.json','r304-observed-word-effects'),
                          ('compatibility_tp_lifecycle.json','r306-tp-lifecycle'),
                          ('compatibility_support_items.json','r307-support-item-owner'),
                          ('compatibility_recovery.json','r308-recovery-eligibility'),
                          ('compatibility_lane_return.json','r309-recovery-and-lane-return'),
                          ('compatibility_summon_fields.json','r310-public-summoned-field'),
                          ('compatibility_lane_combat.json','r311-single-spell-owner-and-followup'),
                          ('compatibility_interrupt_deadline.json','r313-teleport-interrupt-deadline'),
                          ('compatibility_attack_commit.json','r314-selected-attack-commit'),
                          ('compatibility_tango_trees.json','r315-edible-tree-selection'),
                          ('compatibility_tp_observation_continuity.json','r313-tp-admission-observation-continuity'),
                          ('compatibility_lane_poke_observation.json','r313-lane-acceptance-and-cast-observation'),
                          ('compatibility_purchase_receipts.json','purchase-result-commit'),
                          ('compatibility_lane_trade_exit.json','early-lane-retreat-handoff'),
                          ('compatibility_tp_aimed_cast.json','tp-observed-aimed-cast-timing'),
                          ('compatibility_poke_last_hit_deadline.json','lane-poke-last-hit-deadline'),
                          ('compatibility_tp_finite_life_start.json','tp-terminal-state-start'),
                          ('compatibility_lane_retreat_completion.json','lane-retreat-completion'),
                          ('compatibility_wk_retreat_spell.json','wk-retreat-spell'),
                          ('compatibility_lane_exit_reentry.json','lane-exit-reentry'),
                          ('compatibility_lane_retreat_route.json','lane-retreat-route'),
                          ('compatibility_lane_retreat_admission.json','lane-retreat-admission'),
                          ('compatibility_lane_channel.json','lane-shackles-admission'),
                          ('compatibility_tp_summon_continuity.json','tp-summon-admission-continuity'),
                          ('compatibility_retreat_handoff.json','lane-retreat-handoff'),
                          ('compatibility_lane_camp_retreat.json','lane-camp-retreat'),
                          ('compatibility_lane_poke_attack_admission.json','lane-poke-attack-admission'),
                          ('compatibility_visible_interrupt_timing.json','public-control-hit-deadline'),
                          ('compatibility_interrupt_release_receipts.json','public-interrupt-release-receipts'),
                          ('compatibility_opening_q_commit.json','opening-q-commit'),
                          ('compatibility_lane_exit_contact_memory.json','lane-exit-contact-memory'),
                          ('compatibility_control_input_diagnostics.json','control-input-diagnostics'),
                          ('compatibility_control_public_cooldown.json','control-public-cooldown'),
                          ('compatibility_retreat_destination.json','retreat-destination'),
                          ('compatibility_lane_regen_refill.json','lane-regen-refill'),
                          ('compatibility_refill_geometry_followup.json','refill-geometry-followup'),
                          ('compatibility_lane_retreat_goals.json','lane-retreat-goal-lifecycle'),
                          ('compatibility_visible_caster_plan.json','visible-caster-combo-budget'),
                          ('compatibility_lane_supply_courier.json','lane-supply-return-collection'),
                          ('compatibility_tp_sniper_ministun.json','tp-assassinate-base-interrupt'),
                          ('compatibility_linked_recovery_priority.json','linked-fragile-recovery-priority'),
                          ('compatibility_lane_contact_identity.json','lane-contact-source-identity'),
                          ('compatibility_public_source_identity.json','public-source-identity'),
                          ('compatibility_shared_tango_handoff.json','shared-tango-handoff'),
                          ('compatibility_rune_episode_phases.json','rune-episode-phases'),
                          ('compatibility_lane_withdrawal_recovery.json','lane-withdrawal-recovery'),
                          ('compatibility_lane_approach.json','lane-approach'),
                          ('compatibility_lane_tower_impact.json','lane-tower-impact'),
                          ('compatibility_lane_control_timing.json','lane-control-timing'),
                          ('compatibility_lane_recovery_window.json','lane-recovery-window'),
                          ('compatibility_rune_progress.json','rune-progress'),
                          ('compatibility_lane_exposure.json','lane-exposure'),
                          ('compatibility_lane_pursuit_exit.json','lane-pursuit-exit'),
                          ('compatibility_lane_control_exposure.json','lane-control-exposure'),
                          ('compatibility_lane_field_handoff.json','lane-field-handoff'),
                          ('compatibility_lane_return_checks.json','lane-return-checks'),
                          ('compatibility_pending_tango.json','pending-tango'),
                          ('compatibility_covered_tower.json','covered-tower'),
                          ('compatibility_control_exits.json','control-exits'),
                          ('compatibility_lane_handoff.json','lane-handoff'),
                          ('compatibility_approach_risk.json','approach-risk'),
                          ('compatibility_tp_sources.json','tp-sources'),
                          ('compatibility_deny_cover.json','deny-cover'),
                          ('compatibility_bounty_crit.json','bounty-crit'),
                          ('compatibility_lane_shots.json','lane-shots'),
                          ('compatibility_lane_pair_action.json','lane-pair-action'),
                          ('compatibility_lane_escape_flag.json','lane-escape-flag'),
                          ('compatibility_lane_channel_pair.json','lane-channel-pair'),
                          ('compatibility_lane_readiness.json','lane-readiness'),
                          ('compatibility_lane_escape_target.json','lane-escape-target'),
                          ('compatibility_lane_control_swing.json','lane-control-swing'),
                          ('compatibility_lane_idle_ranged.json','lane-idle-ranged'),
                          ('compatibility_lane_channel_state.json','lane-channel-state'),
                          ('compatibility_lane_word_observation.json','lane-word-observation'),
                          ('compatibility_visible_linear_fire.json','visible-linear-fire'),
                          ('compatibility_lane_cast_interrupt.json','lane-cast-interrupt'),
                          ('compatibility_attack_contact.json','attack-contact'),
                          ('compatibility_rune_route_deadline.json','rune-route-deadline'),
                          ('compatibility_rune_observation.json','rune-observation-contract'),
                          ('compatibility_side_emergency_route.json','side-emergency-route'),
                          ('compatibility_rune_path_connectors.json','rune-path-connectors'),
                          ('compatibility_rune_native_item_handoff.json','rune-native-item-handoff'),
                          ('compatibility_courier_observation.json','courier-observation-precedence'),
                          ('compatibility_lane_resource_approach.json','lane-resource-control-approach'),
                          ('compatibility_rune_actor_ownership.json','rune-actor-ownership'),
                          ('compatibility_home_bounty_coverage.json','home-bounty-coverage'),
                          ('compatibility_home_bounty_core_cover.json','home-bounty-core-cover'),
                          ('compatibility_focused_minion_catalogue.json','focused-minion-catalogue'),
                          ('compatibility_own_channel_duration.json','own-channel-duration'),
                          ('compatibility_visible_attack_buffs.json','visible-guaranteed-attack-buff'),
                          ('compatibility_withdrawal_item_claim.json','withdrawal-item-action-claim'),
                          ('compatibility_tower_pursuit_exit.json','tower-pursuit-survival-exit'),
                          ('compatibility_magical_attack_component.json','visible-magical-attack-component'),
                          ('compatibility_self_peel_motion.json','self-peel-motion-feasibility'),
                          ('compatibility_side_lane_safety.json','side-lane-safety-owner'),
                          ('compatibility_home_bounty_core_work.json','home-bounty-current-core-work'),
                          ('compatibility_tango_query_bounds.json','tango-query-distance-bound'),
                          ('compatibility_tango_tower_walk.json','tango-tower-walk-window'),
                          ('compatibility_rune_probe_heal.json','rune-probe-self-heal'),
                          ('compatibility_lane_blast_schedule.json','lane-blast-schedule'),
                          ('compatibility_deny_melee_race.json','deny-melee-race'),
                          ('compatibility_rune_home_approach_heal.json','rune-home-approach-heal'),
                          ('compatibility_tower_attack_recovery.json','tower-attack-recovery'),
                          ('compatibility_lane_shock_deny.json','lane-shock-deny'),
                          ('compatibility_lane_deny_flight.json','lane-deny-flight'),
                          ('compatibility_self_peel_closure.json','self-peel-closure'),
                          ('compatibility_moving_deny_budget.json','moving-deny-budget'),
                          ('compatibility_shock_end_coverage.json','shock-end-coverage'),
                          ('compatibility_rune_trip_ownership.json','rune-trip-ownership'),
                          ('compatibility_salve_cover_leg.json','salve-cover-leg'),
                          ('compatibility_probe_arrival_window.json','probe-arrival-window'),
                          ('compatibility_lane_blast_withdrawal.json','lane-blast-withdrawal'),
                          ('compatibility_salve_recent_contact.json','salve-recent-contact'),
                          ('compatibility_homeward_cover_progress.json','homeward-cover-progress'),
                          ('compatibility_empty_attack_crossfire.json','empty-attack-crossfire'),
                          ('compatibility_mid_field_clearance.json','mid-field-clearance'),
                          ('compatibility_hex_tower_exposure.json','hex-tower-exposure'),
                          ('compatibility_isolated_ranged_intercept.json','isolated-ranged-intercept'),
                          ('compatibility_linked_recovery_expiry.json','linked-recovery-expiry'),
                          ('compatibility_salve_exposure_admission.json','salve-exposure-admission'),
                          ('compatibility_melee_follow_exposure.json','melee-follow-exposure'),
                          ('compatibility_covered_tower_release.json','covered-tower-release'),
                          ('compatibility_retreat_shock.json','retreat-shock'),
                          ('compatibility_remote_lane_pursuit.json','remote-lane-pursuit'),
                          ('compatibility_surrounded_retreat.json','surrounded-retreat'),
                          ('compatibility_isolated_tower_entry.json','isolated-tower-entry'),
                          ('compatibility_ranged_crossfire.json','ranged-crossfire'),
                          ('compatibility_lost_pursuit.json','lost-pursuit'),
                          ('compatibility_mid_field_deny.json','mid-field-deny'),
                          ('compatibility_fog_walk.json','fog-walk'),
                          ('compatibility_tower_clearance.json','tower-clearance'),
                          ('compatibility_idle_wave.json','idle-wave'),
                          ('compatibility_tail_step.json','tail-step'),
                          ('compatibility_pursuit_reach.json','pursuit-reach'),
                          ('compatibility_repeat_attack.json','repeat-attack'),
                          ('compatibility_tower_leg_release.json','tower-leg-release'),
                          ('compatibility_shaman_exit_cast.json','shaman-exit-cast'),
                          ('compatibility_summon_crossfire.json','summon-crossfire'),
                          ('compatibility_closing_walk.json','closing-walk'),
                          ('compatibility_tower_reentry_handoff.json','tower-reentry-handoff'),
                          ('compatibility_mid_field_exposure.json','mid-field-exposure'),
                          ('compatibility_lost_control_intercept.json','lost-control-intercept'),
                          ('compatibility_mid_field_continuation.json','mid-field-continuation'),
                          ('compatibility_shared_tower_reentry.json','shared-tower-reentry'),
                          ('compatibility_isolated_siege.json','isolated-siege'),
                          ('compatibility_summon_withdrawal.json','summon-withdrawal'),
                          ('compatibility_submitted_withdrawal.json','submitted-withdrawal'),
                          ('compatibility_confined_move.json','confined-move'),
                          ('compatibility_confined_exit.json','confined-exit'),
                          ('compatibility_tower_trade.json','tower-trade'),
                          ('compatibility_team_heal.json','team-heal'),
                          ('compatibility_tower_exit.json','tower-exit'),
                          ('compatibility_siege_cover.json','siege-cover'),
                          ('compatibility_visible_overmatch.json','visible-overmatch'),
                          ('compatibility_defense_arrival.json','defense-arrival'),
                          ('compatibility_contact_handoff.json','contact-handoff')]:
        patch_file=Path(__file__).with_name(filename)
        payload=json.loads(patch_file.read_text(encoding='utf8'))
        assert payload['format']==1
        dependency=payload.get('publicData')
        if dependency is not None:
            data_path=(Path(__file__).resolve().parents[1]/dependency['path']).resolve()
            assert data_path.is_relative_to(Path(__file__).resolve().parents[1]),'public data path escaped repository'
            assert hashlib.sha256(data_path.read_bytes()).hexdigest()==dependency['sha256'],('public data dependency',filename)
        patch=payload['files'].get(relative)
        if patch:
            assert hashlib.sha256(raw).hexdigest()==patch['baseSha256'],('compatibility preimage',relative)
            lines=raw.decode('utf8').splitlines(keepends=True)
            previous=len(lines)+1
            for op in reversed(patch['operations']):
                start=op['startLine'];end=start+len(op['before'])
                assert 0<=start<=end<=len(lines) and end<=previous,('overlapping compatibility delta',relative)
                assert lines[start:end]==op['before'],('compatibility context',relative)
                lines[start:end]=op['after'];previous=start
            raw=''.join(lines).encode('utf8')
            assert hashlib.sha256(raw).hexdigest()==patch['resultSha256'],('compatibility result',relative)
            changes.append(dict(kind=kind,issues=patch['issues'],patchSha256=hashlib.sha256(patch_file.read_bytes()).hexdigest()))
    return raw,changes
