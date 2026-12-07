return function()
 local s={now=125,actions={},statuses={},locations={},unsafe=false}
 local function vec(x,y,z)
  return setmetatable({x=x,y=y or 0,z=z or 0,[1]=x,[2]=y or 0},
   {__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end,__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end,
    __mul=function(a,b)return vec(a.x*b,a.y*b,a.z*b)end})
 end
 local function dist(a,b)local x,y=a:GetLocation(),b:GetLocation();return math.sqrt((x.x-y.x)^2+(x.y-y.y)^2)end
 local function unit(x,y)
  local u={x=x or 0,y=y or 0,hp=700,maxhp=700,action=2,level=4}
  function u:GetLocation()return vec(self.x,self.y)end
  function u:IsNull()return false end;function u:IsAlive()return not self.dead end;function u:CanBeSeen()return true end
  function u:IsHero()return true end;function u:IsIllusion()return false end;function u:IsBot()return true end
  function u:IsInvulnerable()return false end;function u:GetUnitName()return'npc_dota_hero_sniper'end
  function u:GetAssignedLane()return 2 end;function u:GetHealth()return self.hp end;function u:GetMaxHealth()return self.maxhp end
  function u:GetMana()return 300 end;function u:GetMaxMana()return 300 end;function u:GetLevel()return self.level end
  function u:GetActiveMode()return 1 end;function u:GetActiveModeDesire()return .446 end
  function u:DistanceFromFountain()return 6000 end;function u:HasModifier()return false end
  function u:WasRecentlyDamagedByAnyHero()return false end;function u:GetNearbyHeroes()return{}end;function u:GetNearbyCreeps()return{}end
  function u:GetCurrentActionType()return self.action end;function u:GetAttackTarget()return self.target end
  function u:GetCurrentMovementSpeed()return 300 end;function u:GetAttackRange()return 550 end
  function u:GetPrimaryAttribute()return 2 end
  function u:IsRooted()return self.rooted==true end
  function u:IsChanneling()return self.channel==true end;function u:IsCastingAbility()return self.cast==true end
  function u:IsUsingAbility()return self.using==true end;function u:NumQueuedActions()return self.queued or 0 end
  function u:FindItemSlot()return -1 end;function u:GetItemSlotType()return -1 end
  function u:Action_PickUpRune(id)s.actions[#s.actions+1]={'pickup',id};self.action=3 end
  function u:Action_MoveToLocation(loc)s.actions[#s.actions+1]={'move',loc};self.action=2 end
  function u:Action_AttackUnit(t)s.actions[#s.actions+1]={'attack',t}end
  function u:Action_ClearActions()s.actions[#s.actions+1]={'clear'}end
  function u:ActionImmediate_Chat()error('selection emitted chat')end
  return u
 end
 s.unit=unit;s.bot=unit(100,0);s.allies={s.bot}
 s.locations={[0]=vec(0,0),[1]=vec(4000,0),[2]=vec(0,-3000),[3]=vec(0,800)}
 s.statuses={[0]=0,[1]=2,[2]=2,[3]=2}
 local root=os.getenv('COMPAT_BOTS')or'bots'
 local role={GetRuneActionTime=function()return 15 end,CanBeSafeLaneCarry=function()return false end}
 local j={ShouldDisengageLane=function()return s.unsafe end}
 local e=setmetatable({GetBot=function()return s.bot end,GetScriptDirectory=function()return root end,
  GetTeam=function()return 2 end,GetOpposingTeam=function()return 3 end,GetTeamPlayers=function()return{0}end,
  GetTeamMember=function(i)return s.allies[i]end,IsPlayerBot=function()return true end,
  DotaTime=function()return s.now end,GameTime=function()return s.now+90 end,
  GetGameState=function()return 2 end,GetGameMode=function()return 1 end,
  GetAncient=function(team)return unit(team==2 and -7000 or 7000,team==2 and -7000 or 7000)end,
  GetRuneSpawnLocation=function(id)assert(s.locations[id],'invalid rune ID');return s.locations[id]end,
  GetRuneStatus=function(id)return s.statuses[id]end,GetDroppedItemList=function()return{}end,
  GetUnitToLocationDistance=function(u,v)local a=u:GetLocation();return math.sqrt((a.x-v.x)^2+(a.y-v.y)^2)end,
  GetUnitToUnitDistance=dist,Vector=vec,RandomVector=function()return vec(0,0)end,
  RemapValClamped=function(x,a,b,c,d)local t=math.max(0,math.min(1,(x-a)/(b-a)));return c+(d-c)*t end,
  print=function()end,TEAM_RADIANT=2,TEAM_DIRE=3,LANE_MID=2,LANE_TOP=1,LANE_BOT=3,
  RUNE_POWERUP_1=0,RUNE_POWERUP_2=1,RUNE_BOUNTY_1=2,RUNE_BOUNTY_2=3,
  RUNE_STATUS_UNKNOWN=0,RUNE_STATUS_AVAILABLE=1,RUNE_STATUS_MISSING=2,
  BOT_MODE_NONE=0,BOT_MODE_LANING=1,BOT_MODE_RETREAT=4,
  BOT_MODE_DESIRE_NONE=0,BOT_MODE_DESIRE_MODERATE=.5,BOT_MODE_DESIRE_HIGH=.75,
  BOT_ACTION_TYPE_IDLE=0,BOT_ACTION_TYPE_ATTACK=1,BOT_ACTION_TYPE_MOVE_TO=2,BOT_ACTION_TYPE_PICK_UP_RUNE=3,
  GAME_STATE_PRE_GAME=1,GAME_STATE_GAME_IN_PROGRESS=2,GAMEMODE_1V1MID=21,GAMEMODE_MO=23,
  DAMAGE_TYPE_ALL=0,ATTRIBUTE_AGILITY=1,ATTRIBUTE_INTELLECT=2,ITEM_SLOT_TYPE_MAIN=0}, {__index=_G})
 e._G=e;e.require=function(path)
  if path==root..'/FunLib/aba_role'then return role elseif path==root..'/FunLib/aba_chat'then return{}
  elseif path==root..'/FunLib/jmz_func'then return j end;error(path)
 end
 setfenv(assert(loadfile(root..'/mode_rune_generic.lua')),e)();s.env=e;s.rune={GetDesire=e.GetDesire,Think=e.Think,OnStart=e.OnStart,OnEnd=e.OnEnd}
 return s
end
