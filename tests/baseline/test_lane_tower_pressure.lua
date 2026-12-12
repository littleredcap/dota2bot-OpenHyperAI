-- R358 515.733: visible WK + SS, Warlock 837/940, attack range 600.
-- Synthetic spell inputs reconstruct the two public plans and 310 total,
-- not a claim about an individual enemy's private cooldown or damage split.
local fixture=dofile('tests/baseline/fixture.lua')
local ability=dofile('tests/baseline/patch742_fixture.lua')('warlock').ability
local passed,errors=0,{}
local function test(name,fn)
    local ok,msg=pcall(fn)
    if ok then passed=passed+1 else errors[#errors+1]=name..': '..tostring(msg) end
end
local function scene()
    local s=fixture()
    s.clock,s.game=515.733,671.133
    s.env.LANE_TOP,s.env.LANE_MID,s.env.LANE_BOT=1,2,3
    s.env.ACTIVITY_ATTACK,s.env.ACTIVITY_ATTACK2=1503,1504
    s.env.BOT_MODE_TEAM_ROAM,s.env.BOT_MODE_EVASIVE_MANEUVERS=16,17
    s.env.BOT_ACTION_TYPE_ATTACK,s.env.DAMAGE_TYPE_MAGICAL=4,2
    local b=s.bot
    b.v.name='npc_dota_hero_warlock';b.v.pid=4;b.v.range=600;b.v.lane=1
    b.v.hp,b.v.maxhp,b.v.fountain,b.v.activity=837,940,11441,1502
    local creep=s.unit{team=2,pid=-1,x=620,name='npc_dota_creep_goodguys_melee'}
    local tower=s.unit{team=3,x=749,building=true,tower=true,range=700,interval=1,
        attackTarget=creep,hp=573,maxhp=1800,damage=72,name='npc_dota_badguys_tower1_top'}
    s.t,s.c=tower,creep;s.friendly={creep}
    function b:GetNearbyTowers(radius,enemy)
        return enemy and tower.v.x<=radius and {tower} or {}
    end
    function b:GetNearbyBarracks()return {}end
    function b:GetNearbyHeroes(radius,enemy)
        local t={}
        for _,unit in ipairs(enemy and s.enemies or {})do
            if unit:CanBeSeen() and unit.v.x<=radius then t[#t+1]=unit end
        end
        return t
    end
    s.env.GetAncient=function()return s.unit{team=3,x=7000,building=true}end
    -- No competing creep selection. Tower candidate, risk, retained bid,
    -- final writer, active swing and engine actions use production code.
    s.x.SupportFindTarget=function()return nil,0 end
    s.x.CarryFindTarget=function()return nil,0 end
    local function enemy(pid,name,x,range,spell,cost,damage,reach)
        local u=s.unit{team=3,pid=pid,x=x,range=range,hero=true,move=300,point=.3,
            name='npc_dota_hero_'..name,mana=cost,damage=35,interval=1.5}
        local a=ability(spell)
        a.special={damage=damage,AbilityDamage=damage,AbilityManaCost=cost,AbilityCastRange=reach,
            AbilityCastPoint=.3,projectile_speed=range==150 and 1000 or 0}
        function a:GetCooldownTimeRemaining()error('private cooldown')end
        function u:GetMana()return self.v.mana end
        function u:GetAbilityInSlot(slot)if slot==0 then return a end end
        return u
    end
    s.wk=enemy(7,'skeleton_king',940,150,'skeleton_king_hellfire_blast',125,155,600)
    s.ss=enemy(8,'shadow_shaman',950,400,'shadow_shaman_ether_shock',120,120,700)
    function s:contest()self.enemies={self.wk,self.ss}end
    function s:pick()
        assert(self.roam.GetDesire()>0 and b:GetTarget()==tower,'safe tower not selected')
    end
    function s:submit()
        self.roam.Think()
        local last=self.actions[#self.actions]
        assert(last and last[1]=='attack' and last[2]==tower,'no safe tower hit')
    end
    function s:noOrders()
        for _,a in ipairs(self.actions)do assert(a[1]=='target','unexpected '..a[1])end
    end
    return s
end
test('R358 Warlock with two visible spell plans declines the initial walk',function()
    local s=scene();s:contest()
    local desire=s.roam.GetDesire()
    local r=s.bot.publicLaneThreat.risk
    assert(not r.sideLaneRetreatRouting and not r.disengage and #r.heroPlans==2)
    assert(r.damage==310,tostring(r.damage))
    assert(desire==0 and s.bot:GetTarget()==nil);s:noOrders()
end)
test('retained tower preparation is reconsidered before the deadline',function()
    local s=scene();s:pick();s:contest();s.clock=516.233;s.t.v.x=791
    assert(s.roam.GetDesire()==0 and s.bot:GetTarget()==nil);s:noOrders()
end)
test('new pressure between selection and Think vetoes the final command',function()
    local s=scene();s:pick();s:contest();s.clock=516.033
    s.roam.Think();s:noOrders();assert(s.bot:GetTarget()==nil)
end)
test('an ally covering the tower with only one visible damaging plan can push',function()
    local s=scene();s.enemies={s.ss};s:pick();s:submit()
end)
test('insufficient mana leaves attack-only plans out of the spell count',function()
    local s=scene();s:contest();s.ss.v.mana=0
    s:pick();s:submit()
end)
test('in-range chip behind tanking creeps stays available',function()
    local s=scene();s:contest();s.t.v.x=590;s:pick();s:submit()
end)
test('a ranged hero that can hit from outside tower range can still approach',function()
    local s=scene();s:contest();s.bot.v.range=730;s:pick();s:submit()
end)
test('high HP cannot excuse attacking a tower already focusing us beside an enemy',function()
    local s=scene();s.enemies={s.ss};s.t.v.x=580;s.t.v.attackTarget=s.bot
    assert(s.roam.GetDesire()==0);s:noOrders()
end)
test('a launched tower shot stays relevant after the tower retargets',function()
    local s=scene();s.t.v.x=580;s:pick();s.enemies={s.ss};s.clock=517.233
    s.bot.v.projectiles={{is_attack=true,caster=s.t}};s.roam.Think()
    assert(s.bot.publicLaneThreat.risk.projectileDamage==72)
    assert(s.bot:GetTarget()==nil);s:noOrders()
end)
test('a creep projectile is not a tower shot',function()
    local s=scene();s.enemies={s.ss};s.t.v.x=580
    s.bot.v.projectiles={{is_attack=true,caster=s.unit{team=3,damage=15,pid=-1}}}
    s:pick();s:submit()
end)
test('active swing is never restarted or cancelled under new pressure',function()
    local s=scene();s:pick();s:contest();s.clock=516.233
    s.bot.v.attackTarget=s.t;s.bot.v.activity=1503;s.bot.v.cycle=.1
    s.roam.GetDesire();s.roam.Think();s:noOrders()
    assert(s.bot:GetTarget()==s.t and s.bot:GetAttackTarget()==s.t)
    s.clock=516.5;s.bot.v.activity=1502;s.bot.v.attackTarget=nil
    assert(s.roam.GetDesire()==0 and s.bot:GetTarget()==nil)
end)
test('a different committed creep swing cannot be overwritten with tower pressure',function()
    local s=scene();s:pick();s.bot.v.activity=1503;s.bot.v.cycle=.1
    s.bot.v.attackTarget=s.c;s.roam.Think();s:noOrders()
end)
test('an unseen defender is not evidence of crossfire',function()
    local s=scene();s:contest();s.wk.v.hidden=true
    s.wk.GetMana=function()error('fog mana')end;s.wk.GetAbilityInSlot=function()error('fog spells')end
    s:pick();s:submit()
end)
test('bottom is covered too, mid and post-lane towers retain normal policy',function()
    local s=scene();s:contest();s.bot.v.lane=3;assert(s.roam.GetDesire()==0)
    s=scene();s:contest();s.bot.v.lane=2;s:pick();s:submit()
    s=scene();s:contest();s.clock=600;s:pick();s:submit()
end)
test('enemy heroes, creeps and non-tower buildings retain their own checks',function()
    local s=scene();s:contest();s.j.ShouldDisengageLane(s.bot)
    for _,u in ipairs({s.wk,s.unit{team=3,pid=-1},s.unit{team=3,building=true}})do
        assert(s.x.CanBeAttacked(u))
    end
end)
assert(#errors==0,table.concat(errors,'\n'))
print(string.format('Tower pressure: %d passed, 0 failed',passed))
