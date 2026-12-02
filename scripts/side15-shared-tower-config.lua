local config = require('bots.Customize.general')
config.Enable = true
config.Localization = 'zh'
config.Allow_Repeated_Heroes = true
config.TraceRallySideWave = true
config.Allow_Trash_Talk = false
config.Allow_AI_GPT_Response = false
config.Radiant_Heros = {
    'npc_dota_hero_skeleton_king',
    'npc_dota_hero_sniper',
    'npc_dota_hero_dragon_knight',
    'npc_dota_hero_warlock',
    'npc_dota_hero_shadow_shaman',
}
print('[OHA mirror] side-lane shared-tower trial configuration loaded')
config.TraceLanePull = true
config.TestWarlockEarlyMek = false
config.TracePostFightCoverage = true
config.TraceLaneDecisions = true
config.TraceSideTrialClock = true
config.SideTrialMinutes = 10 -- set to 15 only for the frozen stability batch
config.TraceEngineDispatch = true
config.TraceSideLaneExit = true
config.TraceLaneCreepExecution = true
config.TraceSideTowerReposition = true
-- R168/R171 found qualified idle alternatives; pilot the existing single owner.
config.TestSideTowerReposition = true
config.TraceLaneNextShadow = true
config.TraceLaneShotTiming = true
config.TraceCourierRoute = true
config.TestSideCourierRetryWindow = true
config.TestSideLaneTowerRadius = true
config.TestUnifiedSideTowerBid = true
config.TestSideRecoveryTransit = true
config.TestDefenseTPHandoff = true
config.TraceSideRecoveryHandoff = true
config.TestSelectedSideYield = true
config.TestSideEarlySupportStance = true
config.TestSideSupportAdvance = true
config.TestSideLaneCreepApproach = true
config.TestSideLaneOngoingEffects = true
config.TestSideLaneResourceStages = true
config.TestCourierInflightSafety = true
config.TestVisibleWatcherYield = true
config.TestObservedTowerApproach = true
config.TestNativeRangedChaseScreen = true
config.TestWatcherLateralEgress = true
config.TestWatcherInboundEgress = true
config.TestOwnedNativeMidReconnect = true
return config
